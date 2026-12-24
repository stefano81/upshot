"""Distil the AnyUp teacher into the mobile ArrowHeatmapNet student.

The AnyUp pipeline is a strong research teacher but not a mobile engine
(353 MB / ~305 GFLOPs as a full LiteRT graph). This experiment asks
whether its behaviour transfers into the existing 399k-parameter
TinyFpn student, which exports to ~1.6 MB.

Two students share the same synthetic split, seed and epoch budget:

- ``gt`` — the current architecture trained on ground truth only;
- ``distilled`` — the same architecture trained on ground truth plus
  the AnyUp teacher's heatmap and offset outputs.

The teacher is used offline only; the student is exported through the
existing LiteRT path and evaluated through the production decode.

Usage (from training/):
  uv run python -m experiments.task_a_distillation --epochs 60
"""

from __future__ import annotations

import argparse
import gc
import json
from pathlib import Path

import torch
import torch.nn.functional as F
from torch.utils.data import DataLoader, Dataset

from arrow_engine.export import export_checkpoint
from arrow_engine.model import ArrowHeatmapNet
from common.trainer import Trainer
from data.external import collate_arrow
from data.synthetic import ArrowScaleSynthetic
from experiments.task_a_comparison import (
    DEFAULT_OUT,
    FeatureDataset,
    FoundationHeatmapNet,
    MaterializedDataset,
    collect_predictions,
    choose_threshold,
    loader_for,
    metrics_at_threshold,
    scale_aware_arrow_loss,
    set_seed,
)

REPO = Path(__file__).resolve().parents[2]
DEFAULT_TEACHER_FEATURES = (
    REPO
    / "debug_out"
    / "task-a-sota-medium"
    / "features"
    / "synthetic-scale-256-64-64"
    / "dino-anyup"
    / "train"
)
DEFAULT_TEACHER_CHECKPOINT = (
    REPO
    / "debug_out"
    / "task-a-sota-medium"
    / "dino-anyup"
    / "seed-20261224"
    / "best.pt"
)
DEFAULT_DISTILL_OUT = REPO / "debug_out" / "task-a-distillation"


class DistillDataset(Dataset):
    """Base examples plus the teacher's soft heatmap/offset targets."""

    def __init__(
        self,
        base: Dataset,
        teacher_heat: torch.Tensor,
        teacher_offset: torch.Tensor,
    ):
        if not (len(base) == len(teacher_heat) == len(teacher_offset)):
            raise ValueError("base/teacher target length mismatch")
        self.base = base
        self.teacher_heat = teacher_heat
        self.teacher_offset = teacher_offset

    def __len__(self) -> int:
        return len(self.base)

    def __getitem__(self, index: int):
        image, centers, provenance = self.base[index]
        return (
            image,
            centers,
            provenance,
            self.teacher_heat[index],
            self.teacher_offset[index],
        )


def collate_distill(batch):
    images, centers, provenances = collate_arrow(
        [(item[0], item[1], item[2]) for item in batch]
    )
    teacher_heat = torch.stack([item[3] for item in batch])
    teacher_offset = torch.stack([item[4] for item in batch])
    return images, centers, provenances, teacher_heat, teacher_offset


def build_teacher_targets(
    teacher: torch.nn.Module,
    base: Dataset,
    feature_dir: Path,
    device: torch.device,
) -> tuple[torch.Tensor, torch.Tensor]:
    features = FeatureDataset(base, feature_dir, list(range(len(base))))
    loader = DataLoader(
        features,
        batch_size=16,
        shuffle=False,
        collate_fn=collate_arrow,
    )
    heats = []
    offsets = []
    teacher.eval()
    with torch.no_grad():
        for batch_features, _, _ in loader:
            heat, offset = teacher(batch_features.to(device))
            heats.extend(heat.cpu())
            offsets.extend(offset.cpu())
    return torch.stack(heats), torch.stack(offsets)


def load_teacher(
    checkpoint: Path,
    feature_dir: Path,
    base: Dataset,
    device: torch.device,
) -> tuple[torch.Tensor, torch.Tensor]:
    model = FoundationHeatmapNet()
    state = torch.load(checkpoint, map_location="cpu", weights_only=True)
    model.load_state_dict(state["model"] if "model" in state else state)
    model = model.to(device)
    return build_teacher_targets(model, base, feature_dir, device)


def distillation_loss(
    student,
    batch,
    device,
    *,
    teacher_weight: float,
    teacher_offset_weight: float,
    teacher_focus: float,
):
    images, centers, provenances, teacher_heat, teacher_offset = batch
    images = images.to(device)
    centers = centers.to(device)
    teacher_heat = teacher_heat.to(device)
    teacher_offset = teacher_offset.to(device)
    heat, offset = student(images)

    gt_loss, _ = scale_aware_arrow_loss(
        heat, offset, centers, 512, provenances
    )
    heat_target = teacher_heat.clamp(0.0, 1.0)
    weight = 1.0 + teacher_focus * heat_target
    heat_loss = F.binary_cross_entropy(
        heat.clamp(1e-6, 1.0 - 1e-6),
        heat_target,
        reduction="none",
    )
    heat_loss = (heat_loss * weight).mean()

    offset_weight = heat_target
    offset_diff = (offset - teacher_offset).abs().mean(
        dim=1, keepdim=True
    )
    offset_loss = (offset_diff * offset_weight).sum() / (
        offset_weight.sum() + 1e-6
    )
    total = (
        gt_loss
        + teacher_weight * heat_loss
        + teacher_offset_weight * offset_loss
    )
    return total, {
        "gt": gt_loss.item(),
        "teacher_heat": heat_loss.item(),
        "teacher_offset": offset_loss.item(),
    }


def gt_loss(student, batch, device):
    images, centers, provenances = batch
    images = images.to(device)
    centers = centers.to(device)
    heat, offset = student(images)
    return scale_aware_arrow_loss(heat, offset, centers, 512, provenances)


def train_student(
    mode: str,
    seed: int,
    train_base: Dataset,
    val_base: Dataset,
    test_base: Dataset,
    teacher_targets,
    args,
) -> dict:
    set_seed(seed)
    device = torch.device(args.device)
    if mode == "distilled":
        train = DistillDataset(train_base, *teacher_targets)
        train_loader = DataLoader(
            train,
            batch_size=args.batch,
            shuffle=True,
            num_workers=args.workers,
            persistent_workers=args.workers > 0,
            collate_fn=collate_distill,
        )
    else:
        train_loader = loader_for(
            train_base, args.batch, args.workers, shuffle=True
        )
    val_loader = loader_for(val_base, args.batch, args.workers, shuffle=False)
    test_loader = loader_for(
        test_base, args.batch, args.workers, shuffle=False
    )

    model = ArrowHeatmapNet().to(device)
    out = args.out / mode / f"seed-{seed}"

    def loss_step(current, batch):
        # The validation loader is label-only; distillation targets are
        # a training-time signal. Checkpoint selection uses the
        # validation metric, not this loss.
        if len(batch) == 3:
            return gt_loss(current, batch, device)
        if mode == "distilled":
            return distillation_loss(
                current,
                batch,
                device,
                teacher_weight=args.teacher_weight,
                teacher_offset_weight=args.teacher_offset_weight,
                teacher_focus=args.teacher_focus,
            )
        return gt_loss(current, batch, device)

    def val_metric(current):
        collected = collect_predictions(current, mode, val_loader, device)
        _, metrics = choose_threshold(collected, args)
        return 1.0 - metrics["f1"]

    trainer = Trainer(
        model,
        loss_step,
        lr=args.lr,
        epochs=args.epochs,
        device=args.device,
        checkpoint_dir=out,
        val_metric=val_metric,
    )
    history = trainer.fit(train_loader, val_loader)
    best = out / "best.pt"
    if best.exists():
        state = torch.load(best, map_location="cpu", weights_only=True)
        model.load_state_dict(state["model"] if "model" in state else state)

    val_collected = collect_predictions(model, mode, val_loader, device)
    threshold, val_metrics = choose_threshold(val_collected, args)
    test_collected = collect_predictions(model, mode, test_loader, device)
    test_metrics = metrics_at_threshold(test_collected, threshold, args)

    artifact = out / "student.litert"
    sidecar = export_checkpoint(
        best,
        artifact,
        size=512,
        num_inputs=8,
        peak_threshold=args.production_threshold,
    )
    result = {
        "mode": mode,
        "seed": seed,
        "epochs": args.epochs,
        "trainable_params": sum(
            p.numel() for p in model.parameters() if p.requires_grad
        ),
        "selected_threshold": threshold,
        "val": val_metrics,
        "test": test_metrics,
        "test_at_0.5": metrics_at_threshold(test_collected, 0.5, args),
        "test_at_production_threshold": metrics_at_threshold(
            test_collected, args.production_threshold, args
        ),
        "artifact_bytes": artifact.stat().st_size,
        "artifact_validation": sidecar["validation"],
    }
    out.mkdir(parents=True, exist_ok=True)
    (out / "metrics.json").write_text(json.dumps(result, indent=2) + "\n")
    (out / "history.json").write_text(
        json.dumps({"mode": mode, "history": history}, indent=2) + "\n"
    )
    return result


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--train-length", type=int, default=256)
    parser.add_argument("--val-length", type=int, default=64)
    parser.add_argument("--test-length", type=int, default=64)
    parser.add_argument("--epochs", type=int, default=60)
    parser.add_argument("--batch", type=int, default=8)
    parser.add_argument("--lr", type=float, default=1e-3)
    parser.add_argument("--seed", type=int, default=20261224)
    parser.add_argument("--workers", type=int, default=0)
    parser.add_argument("--device", default=None)
    parser.add_argument(
        "--teacher-features", type=Path, default=DEFAULT_TEACHER_FEATURES
    )
    parser.add_argument(
        "--teacher-checkpoint", type=Path, default=DEFAULT_TEACHER_CHECKPOINT
    )
    parser.add_argument("--teacher-weight", type=float, default=1.0)
    parser.add_argument("--teacher-offset-weight", type=float, default=0.1)
    parser.add_argument("--teacher-focus", type=float, default=4.0)
    parser.add_argument(
        "--production-threshold",
        type=float,
        default=0.20,
        help=(
            "app decode threshold; paired with the engine's flat-frame "
            "guard so blank/low-texture inputs stay silent"
        ),
    )
    parser.add_argument("--match-mm", type=float, default=5.0)
    parser.add_argument("--match-px", type=float, default=12.0)
    parser.add_argument("--metric-val-length", type=int, default=128)
    parser.add_argument("--out", type=Path, default=DEFAULT_DISTILL_OUT)
    args = parser.parse_args()
    if args.device is None:
        args.device = "mps" if torch.backends.mps.is_available() else "cpu"
    args.out.mkdir(parents=True, exist_ok=True)

    train = MaterializedDataset(
        ArrowScaleSynthetic(length=args.train_length, seed=0), "train"
    )
    val = MaterializedDataset(
        ArrowScaleSynthetic(length=args.val_length, seed=123), "val"
    )
    test = MaterializedDataset(
        ArrowScaleSynthetic(length=args.test_length, seed=456), "test"
    )

    teacher_cache = args.out / (
        f"teacher-{args.teacher_checkpoint.parent.name}-"
        f"{args.train_length}.pt"
    )
    if teacher_cache.exists():
        cached = torch.load(
            teacher_cache, map_location="cpu", weights_only=True
        )
        teacher_targets = (cached["heat"], cached["offset"])
    else:
        teacher_targets = load_teacher(
            args.teacher_checkpoint,
            args.teacher_features,
            train,
            torch.device(args.device),
        )
        torch.save(
            {"heat": teacher_targets[0], "offset": teacher_targets[1]},
            teacher_cache,
        )

    results = []
    for mode in ("gt", "distilled"):
        print(f"\n=== {mode} student ===", flush=True)
        result = train_student(
            mode,
            args.seed,
            train,
            val,
            test,
            teacher_targets,
            args,
        )
        results.append(result)
        print(
            f"{mode}: test F1 {result['test']['f1']:.3f} "
            f"(P {result['test']['precision']:.3f}, "
            f"R {result['test']['recall']:.3f}) "
            f"artifact {result['artifact_bytes']:,} bytes",
            flush=True,
        )
        (args.out / "comparison.json").write_text(
            json.dumps(
                {
                    "config": vars(args),
                    "results": results,
                },
                indent=2,
                default=str,
            )
            + "\n"
        )
        gc.collect()
        if torch.backends.mps.is_available():
            torch.mps.empty_cache()


if __name__ == "__main__":
    main()