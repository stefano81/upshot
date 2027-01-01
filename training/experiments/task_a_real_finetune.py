"""Fine-tune Task A on reviewed real holes (#172).

The base-audit pack contains already-rectified real faces with direct
hole-center annotations. This experiment keeps the separate annotated
3-spot pack as an external test and compares the shipped student with
real-photo fine-tunes under one source-grouped split:

- ``head`` — only the two prediction heads adapt;
- ``full-frozen-bn`` — all weights adapt, normalization statistics stay
  at their synthetic-pretrained values;
- ``full`` — ordinary end-to-end fine-tuning;
- ``replay-full`` / ``replay-frozen-bn`` — the real images balanced
  against a synthetic replay pool, with checkpoint selection requiring
  both real and synthetic validation F1 to hold.

Every arm starts from the shipped checkpoint and sees the real training
images with dihedral augmentation. Metrics apply the app hybrid's 5 mm
duplicate-suppression radius before scoring. The external pack is
reported both at fixed thresholds and with leave-one-photo-out
threshold selection; the synthetic control measures forgetting.

Usage (from training/):
  uv run python -m experiments.task_a_real_finetune --epochs 80
  uv run python -m experiments.task_a_real_finetune --epochs 60 \
      --arms replay-full --replay-length 64 --lr 0.00003
"""

from __future__ import annotations

import argparse
import json
import random
import re
import warnings
from argparse import Namespace
from pathlib import Path

import torch
from torch.utils.data import ConcatDataset, DataLoader

from arrow_engine.model import ArrowHeatmapNet
from common.trainer import Trainer
from data.annotated_dataset import (
    AnnotatedRectifiedDataset,
    AnnotatedSpotDataset,
    DihedralArrowDataset,
)
from data.external import collate_arrow
from data.synthetic import ArrowScaleSynthetic
from experiments.task_a_comparison import (
    MaterializedDataset,
    collect_predictions,
    loader_for,
    metrics_at_threshold,
    provenance_face_mm,
    scale_aware_arrow_loss,
    set_seed,
)

REPO = Path(__file__).resolve().parents[2]
DEFAULT_BASES = REPO / "debug_out" / "annotation" / "bases"
DEFAULT_EXTERNAL = REPO / "debug_out" / "annotation" / "external"
DEFAULT_CHECKPOINT = (
    REPO
    / "debug_out"
    / "task-a-distillation"
    / "distilled"
    / "seed-20261224"
    / "best.pt"
)
DEFAULT_OUT = REPO / "debug_out" / "task-a-real-finetune"


def source_group(source_id: str) -> str:
    """Collapse derived rectifications of one physical source.

    This is the fallback for manifests written before original-photo
    hashes were recorded. New manifests should be grouped with
    :func:`item_group`, which uses the photo content itself.
    """
    suffixes = (
        "-triangular",
        "-triagular",
        "-3spot",
        "-sheet",
        "-single",
        "-normal",
        "-auto",
        "-main",
        "-rim",
        "-tri",
        "-baseleft",
        "-baseright",
        "-topleft",
        "-top",
        "-bottom",
        "-left",
        "-right",
    )
    group = source_id
    changed = True
    while changed:
        changed = False
        without_spot = re.sub(r"-spot\d+$", "", group)
        if without_spot != group:
            group = without_spot
            changed = True
        for suffix in suffixes:
            if group.endswith(suffix):
                group = group[: -len(suffix)]
                changed = True
    return group


def item_group(item: dict) -> str:
    """Group by original-photo hash when the manifest carries one.

    ``source_group`` cannot know every crop suffix. The photo hash is
    exact, so it is the preferred key for splits and bootstrap resampling.
    """
    digest = item.get("photo_sha256")
    if isinstance(digest, str) and digest:
        return f"photo:{digest}"
    return f"source:{source_group(str(item['source_id']))}"


def split_sources(dataset: AnnotatedRectifiedDataset, seed: int):
    """Stratified group split; no physical source crosses partitions."""
    grouped: dict[str, dict[str, object]] = {}
    for item, _ in dataset.samples:
        group = item_group(item)
        entry = grouped.setdefault(
            group, {"sources": set(), "kinds": set()}
        )
        entry["sources"].add(item["source_id"])
        entry["kinds"].add(item.get("face_type", "single"))

    by_kind: dict[str, list[str]] = {}
    for group, entry in grouped.items():
        kinds = entry["kinds"]
        kind = next(iter(kinds)) if len(kinds) == 1 else "mixed"
        by_kind.setdefault(kind, []).append(group)

    splits = {"train": set(), "val": set(), "test": set()}
    rng = random.Random(seed)
    for kind, groups in sorted(by_kind.items()):
        groups = sorted(groups)
        rng.shuffle(groups)
        if len(groups) >= 5:
            test_count = max(1, round(0.2 * len(groups)))
            val_count = max(1, round(0.2 * len(groups)))
        elif len(groups) >= 3:
            test_count = val_count = 1
        else:
            test_count, val_count = 1, 0
        test = groups[:test_count]
        val = groups[test_count : test_count + val_count]
        train = groups[test_count + val_count :]
        for name, selected in (("train", train), ("val", val), ("test", test)):
            for group in selected:
                splits[name].update(grouped[group]["sources"])
        print(
            f"{kind}: {len(train)} train / {len(val)} val / "
            f"{len(test)} test groups"
        )
    _warn_straddling_variants(grouped, splits)
    return splits


def _warn_straddling_variants(grouped, splits) -> None:
    """``source_group`` only knows its suffix list. A group named like
    another plus a separator (``p3`` / ``p3-sideview``) is probably one
    physical photo under an unlisted suffix; if the two land in
    different partitions the split leaks, so say so."""
    partition = {
        source: name for name, sources in splits.items() for source in sources
    }
    where = {
        group: partition[next(iter(entry["sources"]))]
        for group, entry in grouped.items()
    }
    for short in sorted(where):
        for other in sorted(where):
            if (
                other.startswith((short + "-", short + "_"))
                and where[other] != where[short]
            ):
                warnings.warn(
                    f"source groups {short!r} ({where[short]}) and "
                    f"{other!r} ({where[other]}) may be one physical photo "
                    "split across partitions; add the suffix to "
                    "source_group",
                    stacklevel=2,
                )


def load_model(checkpoint: Path, device: torch.device) -> ArrowHeatmapNet:
    state = torch.load(checkpoint, map_location="cpu", weights_only=True)
    model = ArrowHeatmapNet()
    model.load_state_dict(state["model"] if "model" in state else state)
    return model.to(device)


THRESHOLDS = (0.05, 0.1, 0.15, 0.2, 0.25, 0.3, 0.35, 0.4, 0.45, 0.5, 0.6, 0.7)


def metric_args() -> Namespace:
    # The external pack's established comparison convention is 12 px.
    return Namespace(match_px=12.0, match_mm=5.0)


def nms_radius(provenance: str) -> float:
    """The app hybrid's 5 mm duplicate-suppression radius in pixels."""
    face_mm = {
        "real-single": 400.0,
        "real-spot": 200.0,
    }.get(provenance)
    if provenance.startswith("3spot"):
        face_mm = 200.0
    if face_mm is None:
        face_mm = provenance_face_mm(provenance)
    if face_mm is None:
        return 12.0
    return 5.0 * 511.0 / face_mm


def suppress_duplicates(predictions, radius: float):
    kept = []
    for candidate in predictions:
        if all(
            (candidate[0] - other[0]) ** 2
            + (candidate[1] - other[1]) ** 2
            > radius**2
            for other in kept
        ):
            kept.append(candidate)
    return kept


def metrics_with_nms(collected, threshold: float) -> dict:
    predictions, truths, provenances = collected
    kept = []
    for candidates, provenance in zip(predictions, provenances):
        above = [p for p in candidates if p[2] > threshold]
        kept.append(suppress_duplicates(above, nms_radius(provenance)))
    return metrics_at_threshold(
        (kept, truths, provenances), 0.0, metric_args()
    )


def subset_collected(collected, indices):
    predictions, truths, provenances = collected
    return (
        [predictions[index] for index in indices],
        [truths[index] for index in indices],
        [provenances[index] for index in indices],
    )


def threshold_from_collected(collected) -> tuple[float, dict]:
    best = None
    for threshold in THRESHOLDS:
        metrics = metrics_with_nms(collected, threshold)
        candidate = (
            metrics["f1"],
            metrics["precision"],
            metrics["recall"],
            threshold,
        )
        if best is None or candidate > best[0]:
            best = (candidate, threshold, metrics)
    return best[1], best[2]


def evaluate(model, loader, device, threshold: float) -> dict:
    collected = collect_predictions(model, "eval", loader, device)
    return metrics_with_nms(collected, threshold)


def validation_threshold(model, loader, device) -> tuple[float, dict]:
    collected = collect_predictions(model, "val", loader, device)
    return threshold_from_collected(collected)


def summarize_counts(tp: int, fp: int, fn: int) -> dict:
    precision = tp / max(tp + fp, 1)
    recall = tp / max(tp + fn, 1)
    return {
        "tp": tp,
        "fp": fp,
        "fn": fn,
        "precision": precision,
        "recall": recall,
        "f1": 2 * precision * recall / max(precision + recall, 1e-8),
    }


def external_threshold_cv(collected, groups) -> dict:
    """Leave-one-photo-out threshold selection on the external pack."""
    folds = []
    totals = {"tp": 0, "fp": 0, "fn": 0}
    for group in sorted(set(groups)):
        train = [i for i, value in enumerate(groups) if value != group]
        test = [i for i, value in enumerate(groups) if value == group]
        threshold, _ = threshold_from_collected(
            subset_collected(collected, train)
        )
        metrics = metrics_with_nms(subset_collected(collected, test), threshold)
        for key in totals:
            totals[key] += metrics[key]
        folds.append(
            {
                "group": group,
                "threshold": threshold,
                "metrics": compact(metrics),
            }
        )
    return {
        "folds": folds,
        "thresholds": [fold["threshold"] for fold in folds],
        "oof": summarize_counts(**totals),
    }


def train_arm(
    mode: str,
    seed: int,
    train_base: AnnotatedRectifiedDataset,
    val_loader: DataLoader,
    args,
    device: torch.device,
    *,
    replay: MaterializedDataset | None = None,
    selection_synthetic_loader: DataLoader | None = None,
) -> tuple[ArrowHeatmapNet, float, list[dict]]:
    set_seed(seed)
    model = load_model(args.checkpoint, device)
    freeze_bn = mode in ("head", "full-frozen-bn", "replay-frozen-bn")
    lr = args.head_lr if mode == "head" else args.lr
    if mode == "head":
        for parameter in model.backbone.parameters():
            parameter.requires_grad = False

    train = DihedralArrowDataset(train_base, seed=seed)
    if replay is not None:
        # Balance the two domains per epoch instead of letting the much
        # larger synthetic pool swamp the 15 real training images.
        repeats = max(1, round(len(replay) / len(train)))
        train = ConcatDataset([train] * repeats + [replay])
    train_loader = loader_for(train, args.batch, args.workers, shuffle=True)
    out = args.out / mode / f"seed-{seed}"

    def loss_step(current, batch):
        images, centers, provenances = batch
        images = images.to(device)
        centers = centers.to(device)
        heat, offset = current(images)
        return scale_aware_arrow_loss(
            heat, offset, centers, images.shape[-1], provenances
        )

    def val_metric(current):
        if selection_synthetic_loader is None:
            _, metrics = validation_threshold(current, val_loader, device)
            return 1.0 - metrics["f1"]
        real = evaluate(current, val_loader, device, 0.20)
        synthetic = evaluate(
            current, selection_synthetic_loader, device, 0.20
        )
        return 1.0 - 0.5 * (real["f1"] + synthetic["f1"])

    trainer = Trainer(
        model,
        loss_step,
        lr=lr,
        epochs=args.epochs,
        device=args.device,
        checkpoint_dir=out,
        val_metric=val_metric,
        freeze_bn=freeze_bn,
    )
    history = trainer.fit(train_loader, val_loader)
    best = out / "best.pt"
    if best.exists():
        state = torch.load(best, map_location="cpu", weights_only=True)
        model.load_state_dict(state["model"])
    threshold, _ = validation_threshold(model, val_loader, device)
    return model, threshold, history


def compact(metrics: dict) -> dict:
    keys = (
        "tp",
        "fp",
        "fn",
        "precision",
        "recall",
        "f1",
        "localization_px",
        "localization_mm",
    )
    result = {key: metrics.get(key) for key in keys}
    result["by_provenance"] = metrics.get("by_provenance", {})
    return result


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--bases", type=Path, default=DEFAULT_BASES)
    parser.add_argument("--external", type=Path, default=DEFAULT_EXTERNAL)
    parser.add_argument("--checkpoint", type=Path, default=DEFAULT_CHECKPOINT)
    parser.add_argument("--out", type=Path, default=DEFAULT_OUT)
    parser.add_argument("--epochs", type=int, default=80)
    parser.add_argument("--batch", type=int, default=4)
    parser.add_argument("--lr", type=float, default=1e-4)
    parser.add_argument("--head-lr", type=float, default=1e-3)
    parser.add_argument("--seed", type=int, default=20261229)
    parser.add_argument("--workers", type=int, default=0)
    parser.add_argument(
        "--arms",
        nargs="+",
        default=["head", "full-frozen-bn", "full"],
        choices=[
            "head",
            "full-frozen-bn",
            "full",
            "replay-frozen-bn",
            "replay-full",
        ],
    )
    parser.add_argument("--replay-length", type=int, default=64)
    parser.add_argument(
        "--evaluate-only",
        action="store_true",
        help="reuse the arm checkpoints already under --out",
    )
    parser.add_argument(
        "--device",
        default="mps" if torch.backends.mps.is_available() else "cpu",
    )
    args = parser.parse_args()
    args.out.mkdir(parents=True, exist_ok=True)
    device = torch.device(args.device)

    all_bases = AnnotatedRectifiedDataset(args.bases / "manifest.json")
    splits = split_sources(all_bases, args.seed)
    datasets = {
        name: AnnotatedRectifiedDataset(
            args.bases / "manifest.json", sources=sources
        )
        for name, sources in splits.items()
    }
    loaders = {
        name: loader_for(dataset, args.batch, args.workers, shuffle=False)
        for name, dataset in datasets.items()
    }
    for name, dataset in datasets.items():
        holes = sum(len(dataset[index][1]) for index in range(len(dataset)))
        print(f"{name}: {len(dataset)} images, {holes} holes")

    external = AnnotatedSpotDataset(args.external / "manifest.json", size=512)
    external_loader = DataLoader(
        external, batch_size=args.batch, shuffle=False, collate_fn=collate_arrow
    )
    external_groups = [sample[0]["id"] for sample in external.samples]
    synthetic_val = MaterializedDataset(
        ArrowScaleSynthetic(length=64, seed=123), "synthetic-val"
    )
    synthetic_test = MaterializedDataset(
        ArrowScaleSynthetic(length=128, seed=456), "synthetic-test"
    )
    synthetic_val_loader = loader_for(
        synthetic_val, args.batch, args.workers, shuffle=False
    )
    synthetic_test_loader = loader_for(
        synthetic_test, args.batch, args.workers, shuffle=False
    )
    replay = None
    if any(mode.startswith("replay") for mode in args.arms):
        replay = MaterializedDataset(
            ArrowScaleSynthetic(length=args.replay_length, seed=0),
            "synthetic-train",
        )

    def synthetic_metrics(model):
        threshold, _ = validation_threshold(
            model, synthetic_val_loader, device
        )
        return {
            "at_0.20": compact(
                evaluate(model, synthetic_test_loader, device, 0.20)
            ),
            "at_val_threshold": compact(
                evaluate(model, synthetic_test_loader, device, threshold)
            ),
            "threshold": threshold,
        }

    baseline = load_model(args.checkpoint, device)
    baseline_threshold, baseline_val = validation_threshold(
        baseline, loaders["val"], device
    )
    baseline_external = collect_predictions(
        baseline, "baseline", external_loader, device
    )
    results = {
        "config": {
            key: str(value) if isinstance(value, Path) else value
            for key, value in vars(args).items()
        },
        "split_sources": {
            key: sorted(value) for key, value in splits.items()
        },
        "baseline": {
            "threshold": baseline_threshold,
            "val": compact(baseline_val),
            "test": compact(
                evaluate(baseline, loaders["test"], device, baseline_threshold)
            ),
            "external_at_0.20": compact(
                metrics_with_nms(baseline_external, 0.20)
            ),
            "external_at_val_threshold": compact(
                metrics_with_nms(baseline_external, baseline_threshold)
            ),
            "external_cv": external_threshold_cv(
                baseline_external, external_groups
            ),
            "synthetic": synthetic_metrics(baseline),
        },
        "arms": [],
    }

    def save():
        (args.out / "results.json").write_text(
            json.dumps(results, indent=2, default=str) + "\n"
        )

    save()
    print(
        f"baseline: val F1 {baseline_val['f1']:.3f} "
        f"external CV F1 {results['baseline']['external_cv']['oof']['f1']:.3f} "
        f"(real-val threshold {baseline_threshold:.2f})"
    )

    for mode in args.arms:
        print(f"\n=== {mode} ===", flush=True)
        is_replay = mode.startswith("replay")
        if args.evaluate_only:
            checkpoint = args.out / mode / f"seed-{args.seed}" / "best.pt"
            model = load_model(checkpoint, device)
            threshold, _ = validation_threshold(
                model, loaders["val"], device
            )
            history = []
        else:
            model, threshold, history = train_arm(
                mode,
                args.seed,
                datasets["train"],
                loaders["val"],
                args,
                device,
                replay=replay if is_replay else None,
                selection_synthetic_loader=(
                    synthetic_val_loader if is_replay else None
                ),
            )
        external_collected = collect_predictions(
            model, mode, external_loader, device
        )
        row = {
            "mode": mode,
            "threshold": threshold,
            "val": compact(evaluate(model, loaders["val"], device, threshold)),
            "test": compact(
                evaluate(model, loaders["test"], device, threshold)
            ),
            "external_at_0.20": compact(
                metrics_with_nms(external_collected, 0.20)
            ),
            "external_at_val_threshold": compact(
                metrics_with_nms(external_collected, threshold)
            ),
            "external_cv": external_threshold_cv(
                external_collected, external_groups
            ),
            "synthetic": synthetic_metrics(model),
            "history": history,
        }
        results["arms"].append(row)
        save()
        print(
            f"{mode}: base test F1 {row['test']['f1']:.3f}  "
            f"external CV F1 {row['external_cv']['oof']['f1']:.3f}  "
            f"synthetic F1 {row['synthetic']['at_0.20']['f1']:.3f}"
        )

    print(f"\nresults: {args.out / 'results.json'}")


if __name__ == "__main__":
    main()