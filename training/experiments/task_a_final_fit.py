"""Fit the final Task A candidate on every reviewed real base.

After the source-split experiments selected the recipe, this produces
one candidate from all clean base-audit annotations. It uses the same
balanced synthetic replay, dihedral augmentation, learning rate and
median best epoch (53) as the selected replay runs, then exports the
LiteRT artifact and the face-dependent operating policy.

There is no held-out real split here: the resulting artifact is a
release *candidate*, not a validated improvement. Fresh
source-disjoint photos remain the acceptance gate.

Usage (from training/):
  uv run python -m experiments.task_a_final_fit
"""

from __future__ import annotations

import argparse
import json
import shutil
from pathlib import Path

import torch
from torch.utils.data import ConcatDataset

from arrow_engine.export import export_checkpoint
from common.trainer import Trainer
from data.annotated_dataset import (
    AnnotatedRectifiedDataset,
    DihedralArrowDataset,
)
from data.synthetic import ArrowScaleSynthetic
from experiments.task_a_comparison import (
    MaterializedDataset,
    loader_for,
    scale_aware_arrow_loss,
    set_seed,
)
from experiments.task_a_real_finetune import DEFAULT_CHECKPOINT, load_model

REPO = Path(__file__).resolve().parents[2]
DEFAULT_BASES = REPO / "debug_out" / "annotation" / "bases"
DEFAULT_OUT = REPO / "debug_out" / "task-a-final"


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--bases", type=Path, default=DEFAULT_BASES)
    parser.add_argument("--checkpoint", type=Path, default=DEFAULT_CHECKPOINT)
    parser.add_argument("--out", type=Path, default=DEFAULT_OUT)
    parser.add_argument("--epochs", type=int, default=53)
    parser.add_argument("--replay-length", type=int, default=64)
    parser.add_argument("--batch", type=int, default=4)
    parser.add_argument("--lr", type=float, default=3e-5)
    parser.add_argument("--seed", type=int, default=20261229)
    parser.add_argument("--workers", type=int, default=0)
    parser.add_argument(
        "--device",
        default="mps" if torch.backends.mps.is_available() else "cpu",
    )
    args = parser.parse_args()
    args.out.mkdir(parents=True, exist_ok=True)
    set_seed(args.seed)
    device = torch.device(args.device)

    real = AnnotatedRectifiedDataset(args.bases / "manifest.json")
    replay = MaterializedDataset(
        ArrowScaleSynthetic(length=args.replay_length, seed=0),
        "synthetic-train",
    )
    train = DihedralArrowDataset(real, seed=args.seed)
    repeats = max(1, round(len(replay) / len(train)))
    loader = loader_for(
        ConcatDataset([train] * repeats + [replay]),
        args.batch,
        args.workers,
        shuffle=True,
    )
    holes = sum(len(real[index][1]) for index in range(len(real)))
    print(
        f"final fit: {len(real)} real images / {holes} holes, "
        f"{len(replay)} synthetic replay images, {args.epochs} epochs"
    )

    model = load_model(args.checkpoint, device)

    def loss_step(current, batch):
        images, centers, provenances = batch
        images = images.to(device)
        centers = centers.to(device)
        heat, offset = current(images)
        return scale_aware_arrow_loss(
            heat, offset, centers, images.shape[-1], provenances
        )

    trainer = Trainer(
        model,
        loss_step,
        lr=args.lr,
        epochs=args.epochs,
        device=args.device,
        checkpoint_dir=args.out,
    )
    history = trainer.fit(loader)
    shutil.copyfile(args.out / "last.pt", args.out / "model.pt")

    sidecar = export_checkpoint(
        args.out / "model.pt",
        args.out / "student.litert",
        size=512,
        num_inputs=8,
        peak_threshold=0.25,
    )
    policy = {
        "full_size": 0.25,
        "spot_20cm": 0.25,
        "rule": "diameterCm == 20 && zoneCount == 5",
    }
    (args.out / "policy.json").write_text(
        json.dumps(policy, indent=2) + "\n"
    )
    (args.out / "training.json").write_text(
        json.dumps(
            {
                "config": {
                    key: str(value) if isinstance(value, Path) else value
                    for key, value in vars(args).items()
                },
                "real_images": len(real),
                "real_holes": holes,
                "replay_images": len(replay),
                "replay_repeats": repeats,
                "history": history,
                "artifact_validation": sidecar["validation"],
            },
            indent=2,
            default=str,
        )
        + "\n"
    )
    print(
        f"artifact: {args.out / 'student.litert'} "
        f"({(args.out / 'student.litert').stat().st_size:,} bytes), "
        f"round-trip passed={sidecar['validation']['passed']}"
    )


if __name__ == "__main__":
    main()