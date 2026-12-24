"""Compare Task-B keypoint readouts under one split.

The hypothesis (issue #127): the production head's hard 8-cell
windowed soft-argmax is the bottleneck on real faces, not the
TinyFpn backbone. The harness trains four heads on identical data:

- ``windowed`` — the production 2-D heatmap + 8-cell window;
- ``global`` — the same readout with a full-frame window (control);
- ``simcc`` — 1-D coordinate classification (``RimCoordinateNet``);
- ``regression`` — direct coordinate regression (``RimRegressionNet``).

Data paths are arguments; nothing dataset-specific lives here. With
no real pool, the harness trains/validates on synthetic scenes so the
comparison is runnable anywhere. With real pools, training is
real-only (mixing real and synthetic batches through the shared
BatchNorm statistics was measured to hurt both domains), and
synthetic scenes are an additional validation column.

Usage (from training/):
  uv run python -m experiments.readout_comparison --epochs 2
  uv run python -m experiments.readout_comparison \
      --zone-coco /path/to/zone-coco \
      --bbox-coco v6=/path/to/v6-coco \
      --bbox-coco target=/path/to/target-coco \
      --epochs 10 --device mps --workers 4
"""

from __future__ import annotations

import argparse
import gc
import json
import random
from collections import Counter, defaultdict
from pathlib import Path

import numpy as np
import torch
from torch.utils.data import ConcatDataset, DataLoader, Dataset, Subset

from common.trainer import Trainer
from data.bbox_seed import BboxSeedRim
from data.external import _source_name, collate_rim
from data.synthetic import RimSynthetic
from data.zone_seed import ZoneSeedRim
from rim_estimator.coordinate_head import (
    CoordinateLoss,
    RegressionLoss,
    RimCoordinateNet,
    RimRegressionNet,
)
from rim_estimator.loss import RimLoss
from rim_estimator.model import RimKeypointNet

REPO = Path(__file__).resolve().parents[2]
DEFAULT_OUT = REPO / "debug_out" / "readout-comparison"


class WithProvenance(Dataset):
    def __init__(self, base: Dataset, provenance: str):
        self.base = base
        self.provenance = provenance

    def __len__(self) -> int:
        return len(self.base)

    def __getitem__(self, index: int):
        item = self.base[index]
        return item[0], item[1], self.provenance


def source_name(path: str | Path) -> str:
    return _source_name(Path(path).name)


def assign_splits(source_strata: dict[str, str], seed: int) -> dict[str, str]:
    by_stratum: dict[str, list[str]] = defaultdict(list)
    for source, stratum in source_strata.items():
        by_stratum[stratum].append(source)
    result: dict[str, str] = {}
    rng = random.Random(seed)
    for stratum in sorted(by_stratum):
        sources = sorted(by_stratum[stratum])
        rng.shuffle(sources)
        n = len(sources)
        if n < 3:
            n_val = n_test = 0
        elif n < 10:
            n_val = n_test = 1
        else:
            n_val = max(1, round(n * 0.10))
            n_test = max(1, round(n * 0.10))
        while n - n_val - n_test < 1:
            if n_test >= n_val and n_test > 0:
                n_test -= 1
            elif n_val > 0:
                n_val -= 1
            else:
                break
        for i, source in enumerate(sources):
            if i < n_val:
                result[source] = "val"
            elif i < n_val + n_test:
                result[source] = "test"
            else:
                result[source] = "train"
    return result


def indices_for(records, source_of, split_of, split, excluded, dedup):
    indices = []
    seen = set()
    for i, record in enumerate(records):
        source = source_of(record)
        if source in excluded or split_of.get(source) != split:
            continue
        if dedup and source in seen:
            continue
        seen.add(source)
        indices.append(i)
    return indices


def build_real(args):
    """Returns per-split ConcatDatasets and provenance lists."""
    pools = []
    if args.zone_coco:
        pools.append(
            ("zones", ZoneSeedRim(args.zone_coco), lambda r: source_name(r.path))
        )
    for spec in args.bbox_coco:
        name, _, path = spec.partition("=")
        if not path:
            raise ValueError(f"--bbox-coco expects NAME=PATH, got {spec!r}")
        pools.append(
            (name, BboxSeedRim(path, dedup=False), lambda r: r.stem)
        )
    if not pools:
        return None

    # Priority: zone first, then bbox pools in CLI order. A source that
    # appears in several pools contributes its richest label only.
    source_strata: dict[str, str] = {}
    pool_sources = []
    for provenance, dataset, source_of in pools:
        sources = {source_of(record) for record in dataset.records}
        pool_sources.append(sources)
        for source in sources:
            source_strata.setdefault(source, provenance)
    split_of = assign_splits(source_strata, args.seed)

    datasets: dict[str, Dataset] = {}
    provenances: dict[str, list[str]] = {}
    for split in ("train", "val", "test"):
        parts = []
        provs: list[str] = []
        higher_priority: set[str] = set()
        for (provenance, dataset, source_of), sources in zip(pools, pool_sources):
            indices = indices_for(
                dataset.records,
                source_of,
                split_of,
                split,
                excluded=higher_priority,
                dedup=split != "train",
            )
            if indices:
                parts.append(
                    WithProvenance(Subset(dataset, indices), provenance)
                )
                provs.extend([provenance] * len(indices))
            higher_priority |= sources
        datasets[split] = ConcatDataset(parts)
        provenances[split] = provs
    return datasets, provenances


def make_model(name: str, size: int):
    if name == "windowed":
        return RimKeypointNet(window_cells=8)
    if name == "global":
        return RimKeypointNet(window_cells=256)
    if name == "simcc":
        return RimCoordinateNet(bins=size)
    if name == "regression":
        return RimRegressionNet()
    raise ValueError(f"unknown head {name!r}")


def predict(model, name: str, images: torch.Tensor) -> torch.Tensor:
    if name in ("windowed", "global"):
        keypoints, _, _ = model(images)
        return keypoints
    if name == "simcc":
        keypoints, _, _ = model(images)
        return keypoints
    return model(images)


def make_loss(name: str, size: int):
    if name in ("windowed", "global"):
        return RimLoss(channel_weights=[2.0, 1.0, 1.0, 1.0])
    if name == "simcc":
        return CoordinateLoss(bins=size)
    return RegressionLoss()


def loss_step(model, name: str, loss_fn, batch, device):
    images, target, _ = batch
    images = images.to(device)
    target = target.to(device)
    if name in ("windowed", "global"):
        keypoints, confidence, probs = model(images)
        return loss_fn(keypoints, confidence, probs, target)
    if name == "simcc":
        _, x_logits, y_logits = model(images)
        return loss_fn(x_logits, y_logits, target)
    return loss_fn(model(images), target)


@torch.no_grad()
def errors_by_provenance(model, name, loader, device, size):
    model.eval()
    by_provenance: dict[str, list[float]] = defaultdict(list)
    for images, target, provs in loader:
        images = images.to(device)
        target = target.to(device)
        pred = predict(model, name, images)
        per_image = torch.linalg.vector_norm(
            (pred - target) * (size - 1), dim=-1
        ).mean(dim=1)
        for provenance, error in zip(provs, per_image.cpu().tolist()):
            by_provenance[provenance].append(error)
    return summarize(by_provenance)


def summarize(by_provenance):
    out = {}
    for provenance, values in by_provenance.items():
        ordered = sorted(values)
        out[provenance] = {
            "n": len(values),
            "mean_px": float(np.mean(values)),
            "median_px": float(np.median(values)),
            "p90_px": ordered[min(int(len(values) * 0.9), len(values) - 1)],
            "within_10px": sum(v <= 10 for v in values) / len(values),
        }
    return out


def overall_mean(metrics) -> float:
    total = sum(entry["n"] for entry in metrics.values())
    if total == 0:
        return float("inf")
    return sum(
        entry["n"] * entry["mean_px"] for entry in metrics.values()
    ) / total


def loader_for(dataset, batch, workers, shuffle):
    return DataLoader(
        dataset,
        batch_size=batch,
        shuffle=shuffle,
        num_workers=workers,
        persistent_workers=workers > 0,
        collate_fn=collate_rim,
    )


def run_head(name, args, train, train_provs, val, val_provs, test, test_provs,
             synthetic_val, synthetic_test):
    torch.manual_seed(args.seed)
    np.random.seed(args.seed)
    random.seed(args.seed)
    device = torch.device(args.device)
    model = make_model(name, args.size).to(device)
    loss_fn = make_loss(name, args.size).to(device)
    train_loader = loader_for(train, args.batch, args.workers, shuffle=True)
    val_loader = loader_for(val, args.batch, args.workers, shuffle=False)
    test_loader = loader_for(test, args.batch, args.workers, shuffle=False)
    synth_val_loader = loader_for(
        synthetic_val, args.batch, args.workers, shuffle=False
    )
    synth_test_loader = loader_for(
        synthetic_test, args.batch, args.workers, shuffle=False
    )

    def metric(current):
        return overall_mean(
            errors_by_provenance(current, name, val_loader, device, args.size)
        )

    out = args.out / name
    trainer = Trainer(
        model,
        lambda m, batch: loss_step(m, name, loss_fn, batch, device),
        lr=args.lr,
        epochs=args.epochs,
        device=args.device,
        checkpoint_dir=out,
        val_metric=metric,
    )
    history = trainer.fit(train_loader, val_loader)
    best = out / "best.pt"
    if best.exists():
        state = torch.load(best, map_location="cpu", weights_only=True)
        model.load_state_dict(state["model"] if "model" in state else state)
    metrics = {
        "head": name,
        "params": sum(p.numel() for p in model.parameters()),
        "train_counts": dict(Counter(train_provs)),
        "val_counts": dict(Counter(val_provs)),
        "test_counts": dict(Counter(test_provs)),
        "real_val": errors_by_provenance(
            model, name, val_loader, device, args.size
        ),
        "real_test": errors_by_provenance(
            model, name, test_loader, device, args.size
        ),
        "synthetic_val": errors_by_provenance(
            model, name, synth_val_loader, device, args.size
        ),
        "synthetic_test": errors_by_provenance(
            model, name, synth_test_loader, device, args.size
        ),
    }
    (out / "metrics.json").write_text(json.dumps(metrics, indent=2) + "\n")
    (out / "history.json").write_text(
        json.dumps({"head": name, "history": history}, indent=2) + "\n"
    )
    return metrics


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--zone-coco", type=Path)
    parser.add_argument(
        "--bbox-coco",
        action="append",
        default=[],
        help="NAME=PATH; repeatable. Use dedup=False variants.",
    )
    parser.add_argument(
        "--heads", default="windowed,global,simcc,regression"
    )
    parser.add_argument("--epochs", type=int, default=10)
    parser.add_argument("--batch", type=int, default=16)
    parser.add_argument("--lr", type=float, default=1e-3)
    parser.add_argument("--size", type=int, default=512)
    parser.add_argument("--seed", type=int, default=20261224)
    parser.add_argument("--synthetic-length", type=int, default=5000)
    parser.add_argument("--workers", type=int, default=0)
    parser.add_argument("--device", default=None)
    parser.add_argument("--out", type=Path, default=DEFAULT_OUT)
    args = parser.parse_args()
    if args.device is None:
        args.device = "mps" if torch.backends.mps.is_available() else "cpu"
    args.out.mkdir(parents=True, exist_ok=True)

    real = build_real(args)
    synthetic_val = WithProvenance(
        RimSynthetic(length=500, seed=123), "synthetic"
    )
    synthetic_test = WithProvenance(
        RimSynthetic(length=500, seed=456), "synthetic"
    )
    if real is None:
        train = WithProvenance(
            RimSynthetic(length=args.synthetic_length, seed=0), "synthetic"
        )
        train_provs = ["synthetic"] * len(train)
        val = synthetic_val
        val_provs = ["synthetic"] * len(val)
        test = synthetic_test
        test_provs = ["synthetic"] * len(test)
    else:
        datasets, provenances = real
        train = datasets["train"]
        train_provs = provenances["train"]
        val = datasets["val"]
        val_provs = provenances["val"]
        test = datasets["test"]
        test_provs = provenances["test"]

    results = {}
    for name in args.heads.split(","):
        name = name.strip()
        if not name:
            continue
        print(f"\n=== {name} ===", flush=True)
        metrics = run_head(
            name,
            args,
            train,
            train_provs,
            val,
            val_provs,
            test,
            test_provs,
            synthetic_val,
            synthetic_test,
        )
        results[name] = metrics
        # Write after every head: a long multi-head run that dies on a
        # later head still leaves a usable partial comparison.
        (args.out / "comparison.json").write_text(
            json.dumps(results, indent=2) + "\n"
        )
        print(
            f"{name}: val {overall_mean(metrics['real_val']):.2f} px, "
            f"test {overall_mean(metrics['real_test']):.2f} px, "
            f"synthetic val "
            f"{overall_mean(metrics['synthetic_val']):.2f} px",
            flush=True,
        )
        # MPS caches allocations per process; release each head before
        # the next so a four-head comparison does not accumulate them.
        gc.collect()
        if torch.backends.mps.is_available():
            torch.mps.empty_cache()
    (args.out / "comparison.json").write_text(
        json.dumps(results, indent=2) + "\n"
    )


if __name__ == "__main__":
    main()