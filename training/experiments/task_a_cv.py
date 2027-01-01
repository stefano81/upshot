"""Source-grouped cross-validation of the Task A real-photo recipe.

``task_a_final_fit`` trains on every reviewed base, so it leaves no
held-out photo. This harness repeats exactly that recipe (replay-full,
fixed epochs, no checkpoint selection) once per fold, each time holding
out whole physical sources, and scores every base photo exactly once
with a model that never saw it. The starting checkpoint is scored on
the same photos, so the real-photo gain is a paired difference.

Reported per stratum (all / sparse / dense / single / spot):

- micro precision, recall and F1 (hole-weighted, the earlier metric);
- macro F1 (image-weighted: a six-hole face counts as much as a
  180-hole face, closer to a live session adding a few holes);
- 95% percentile intervals from a bootstrap over source groups, and
  the same for the tuned-minus-baseline difference.

Metrics use the app hybrid's 5 mm duplicate-suppression radius and the
shipped operating policy (0.25 full-size faces, 0.35 20 cm spots for
the original recipe).

``--recipe zoom`` is the bundled artifact's recipe: random zoom
augmentation and the 1024 full-size input path. It writes to its own
subdirectory so its folds cannot be confused with the original
non-zoom CV. The 1024 score is a Python approximation of the app's
resize; arm decisions belong on the Dart 1024 harness.

Usage (from training/):
  uv run python -m experiments.task_a_cv
  uv run python -m experiments.task_a_cv --folds 5 --reuse
  uv run python -m experiments.task_a_cv --recipe zoom --folds 5
"""

from __future__ import annotations

import argparse
import json
import random
from pathlib import Path

import numpy as np
import torch
from torch.utils.data import ConcatDataset

from common.trainer import Trainer
from data.annotated_dataset import (
    AnnotatedRectifiedDataset,
    DihedralArrowDataset,
)
from data.synthetic import ArrowScaleSynthetic
from data.zoom_augment import ZoomedArrowDataset
from experiments.task_a_comparison import (
    MaterializedDataset,
    collect_predictions,
    loader_for,
    scale_aware_arrow_loss,
    set_seed,
)
from experiments.task_a_real_finetune import (
    DEFAULT_BASES,
    DEFAULT_CHECKPOINT,
    THRESHOLDS,
    _warn_straddling_variants,
    item_group,
    load_model,
    metrics_with_nms,
    subset_collected,
)

REPO = Path(__file__).resolve().parents[2]
DEFAULT_OUT = REPO / "debug_out" / "task-a-cv"

# The shipped operating policy (taska-zoom-1024.json) and the original
# operating point the baseline checkpoint was selected at.
POLICY = {"real-single": 0.25, "real-spot": 0.35}
BASELINE_THRESHOLD = 0.20
# A live end adds a few holes to a sparse face; the dense bases are old,
# heavily shot-up faces.
SPARSE_MAX = 12

ARMS = ("baseline", "tuned")
METRICS = ("precision", "recall", "f1", "macro_f1")
STRATA = {
    "all": lambda row: True,
    "sparse": lambda row: row["n_truth"] <= SPARSE_MAX,
    "dense": lambda row: row["n_truth"] > SPARSE_MAX,
    "single": lambda row: row["kind"] == "single",
    "spot": lambda row: row["kind"] == "spot",
}


def assign_folds(
    entries: list[tuple[str, str, int]], k: int, seed: int
) -> dict[str, int]:
    """Assign each source group to one of ``k`` folds.

    ``entries`` are ``(group, kind, holes)``. Groups are placed
    largest-first onto the currently lightest fold, so the few dense
    faces do not pile into one fold; kinds are placed in turn so each
    fold sees both. Ties break by the seeded shuffle.
    """
    rng = random.Random(seed)
    load = [0] * k
    groups_in = [0] * k
    fold_of: dict[str, int] = {}
    for kind in sorted({entry[1] for entry in entries}):
        members = [entry for entry in entries if entry[1] == kind]
        rng.shuffle(members)
        members.sort(key=lambda entry: -entry[2])
        for group, _, holes in members:
            fold = min(range(k), key=lambda i: (load[i], groups_in[i], i))
            fold_of[group] = fold
            load[fold] += holes
            groups_in[fold] += 1
    return fold_of


def image_counts(prediction, truth, provenance: str, threshold: float):
    """TP/FP/FN for one image under the app's duplicate suppression."""
    metrics = metrics_with_nms(([prediction], [truth], [provenance]), threshold)
    return {key: metrics[key] for key in ("tp", "fp", "fn")}


def _per_image_f1(counts: dict) -> float | None:
    denominator = 2 * counts["tp"] + counts["fp"] + counts["fn"]
    return 2 * counts["tp"] / denominator if denominator else None


def _group_matrix(rows: list[dict], arm: str):
    """Per-group sums: tp, fp, fn, per-image F1 total, per-image F1 count."""
    sums: dict[str, np.ndarray] = {}
    for row in rows:
        counts = row[arm]
        entry = sums.setdefault(row["group"], np.zeros(5))
        entry[0] += counts["tp"]
        entry[1] += counts["fp"]
        entry[2] += counts["fn"]
        f1 = _per_image_f1(counts)
        if f1 is not None:
            entry[3] += f1
            entry[4] += 1
    groups = sorted(sums)
    return groups, np.array([sums[group] for group in groups])


def _stats(sums: np.ndarray) -> dict[str, np.ndarray]:
    """Metrics from ``(..., 5)`` sums, vectorized over leading axes."""
    tp, fp, fn, f1_total, f1_count = (sums[..., i] for i in range(5))
    precision = tp / np.maximum(tp + fp, 1)
    recall = tp / np.maximum(tp + fn, 1)
    return {
        "precision": precision,
        "recall": recall,
        "f1": 2 * tp / np.maximum(2 * tp + fp + fn, 1),
        "macro_f1": f1_total / np.maximum(f1_count, 1),
    }


def summarize_stratum(rows: list[dict], n_boot: int, seed: int) -> dict:
    """Point estimates and group-bootstrap 95% intervals for one stratum."""
    matrices = {}
    for arm in ARMS:
        groups, matrices[arm] = _group_matrix(rows, arm)
    n_groups = len(groups)
    rng = np.random.default_rng(seed)
    draws = rng.integers(0, n_groups, size=(n_boot, n_groups))
    counts = np.stack([np.bincount(draw, minlength=n_groups) for draw in draws])
    point = {arm: _stats(matrices[arm].sum(axis=0)) for arm in ARMS}
    boot = {arm: _stats(counts @ matrices[arm]) for arm in ARMS}

    def interval(samples: np.ndarray) -> list[float]:
        return [float(np.percentile(samples, 2.5)), float(np.percentile(samples, 97.5))]

    result = {
        "n_images": len(rows),
        "n_groups": n_groups,
        "n_truth": int(sum(row["n_truth"] for row in rows)),
    }
    for arm in ARMS:
        result[arm] = {
            metric: {
                "value": float(point[arm][metric]),
                "ci95": interval(boot[arm][metric]),
            }
            for metric in METRICS
        }
    result["delta"] = {
        metric: {
            "value": float(point["tuned"][metric] - point["baseline"][metric]),
            "ci95": interval(boot["tuned"][metric] - boot["baseline"][metric]),
        }
        for metric in METRICS
    }
    return result


def build_rows(oof: dict[str, list], policy: dict[str, float]) -> list[dict]:
    """Per-image rows from the out-of-fold ``(meta, prediction, truth)``."""
    rows = []
    for (meta, prediction, truth), (_, base_prediction, _) in zip(
        oof["tuned"], oof["baseline"], strict=True
    ):
        provenance = meta["provenance"]
        valid = (truth[:, 0] >= 0) & (truth[:, 1] >= 0)
        rows.append(
            {
                "id": meta["id"],
                "group": meta["group"],
                "kind": provenance.removeprefix("real-"),
                "n_truth": int(valid.sum()),
                "tuned": image_counts(
                    prediction, truth, provenance, policy[provenance]
                ),
                "baseline": image_counts(
                    base_prediction, truth, provenance, BASELINE_THRESHOLD
                ),
            }
        )
    return rows


def threshold_sweep(oof: dict[str, list]) -> dict:
    """Micro F1 versus a single global threshold, per arm and face kind."""
    sweep = {}
    for arm in ARMS:
        collected = (
            [item[1] for item in oof[arm]],
            [item[2] for item in oof[arm]],
            [item[0]["provenance"] for item in oof[arm]],
        )
        kinds = {
            kind: [
                i
                for i, item in enumerate(oof[arm])
                if item[0]["provenance"] == f"real-{kind}"
            ]
            for kind in ("single", "spot")
        }
        sweep[arm] = {
            f"{threshold:.2f}": {
                "all": metrics_with_nms(collected, threshold)["f1"],
                **{
                    kind: metrics_with_nms(
                        subset_collected(collected, indices), threshold
                    )["f1"]
                    for kind, indices in kinds.items()
                    if indices
                },
            }
            for threshold in THRESHOLDS
        }
    return sweep


def _collect_by_id(model, dataset, args, device, input_size=None):
    loader = loader_for(dataset, args.batch, 0, shuffle=False)
    predictions, truths, provenances = collect_predictions(
        model, "cv", loader, device, input_size=input_size
    )
    return [
        (
            {
                "id": item["id"],
                "group": item_group(item),
                "provenance": provenance,
            },
            prediction,
            truth,
        )
        for (item, _), prediction, truth, provenance in zip(
            dataset.samples, predictions, truths, provenances, strict=True
        )
    ]


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--bases", type=Path, default=DEFAULT_BASES)
    parser.add_argument("--checkpoint", type=Path, default=DEFAULT_CHECKPOINT)
    parser.add_argument("--out", type=Path, default=DEFAULT_OUT)
    parser.add_argument("--folds", type=int, default=5)
    parser.add_argument("--epochs", type=int, default=53)
    parser.add_argument("--replay-length", type=int, default=64)
    parser.add_argument("--batch", type=int, default=4)
    parser.add_argument("--lr", type=float, default=3e-5)
    parser.add_argument("--seed", type=int, default=20261229)
    parser.add_argument("--bootstrap", type=int, default=2000)
    parser.add_argument(
        "--recipe",
        choices=("final", "zoom"),
        default="final",
        help="final = the original non-zoom recipe; zoom = the bundled "
        "zoom-augmented recipe scored at 1024",
    )
    parser.add_argument(
        "--score-input-size",
        type=int,
        default=None,
        help="artifact input side for scoring (default: 1024 for zoom, "
        "512 for final)",
    )
    parser.add_argument("--max-zoom", type=float, default=2.5)
    parser.add_argument("--zoom-share", type=float, default=0.7)
    parser.add_argument(
        "--reuse",
        action="store_true",
        help="load fold-N/last.pt where it already exists instead of retraining",
    )
    parser.add_argument(
        "--device",
        default="mps" if torch.backends.mps.is_available() else "cpu",
    )
    args = parser.parse_args()
    if args.score_input_size is None:
        args.score_input_size = 1024 if args.recipe == "zoom" else 512
    args.out.mkdir(parents=True, exist_ok=True)
    device = torch.device(args.device)
    manifest = args.bases / "manifest.json"

    full = AnnotatedRectifiedDataset(manifest)
    grouped: dict[str, dict] = {}
    for item, holes in full.samples:
        entry = grouped.setdefault(
            item_group(item),
            {"sources": set(), "kinds": set(), "holes": 0},
        )
        entry["sources"].add(item["source_id"])
        entry["kinds"].add(item.get("face_type", "single"))
        entry["holes"] += len(holes)
    fold_of = assign_folds(
        [
            (
                group,
                next(iter(entry["kinds"])) if len(entry["kinds"]) == 1 else "mixed",
                entry["holes"],
            )
            for group, entry in grouped.items()
        ],
        args.folds,
        args.seed,
    )
    splits = {f"fold-{i}": set() for i in range(args.folds)}
    for group, entry in grouped.items():
        splits[f"fold-{fold_of[group]}"].update(entry["sources"])
    _warn_straddling_variants(
        grouped, {name: sources for name, sources in splits.items()}
    )

    replay = MaterializedDataset(
        ArrowScaleSynthetic(length=args.replay_length, seed=0),
        "synthetic-train",
    )
    # The final fit's real:synthetic balance, taken from the full pack so
    # a smaller training fold does not change the recipe.
    repeats = max(1, round(len(replay) / len(full)))

    baseline_model = load_model(args.checkpoint, device)
    baseline = {
        entry[0]["id"]: entry
        for entry in _collect_by_id(
            baseline_model,
            full,
            args,
            device,
            input_size=args.score_input_size,
        )
    }

    oof: dict[str, list] = {"tuned": [], "baseline": []}
    for fold in range(args.folds):
        held_out = splits[f"fold-{fold}"]
        train_sources = set().union(
            *(s for name, s in splits.items() if name != f"fold-{fold}")
        )
        test = AnnotatedRectifiedDataset(manifest, sources=held_out)
        fold_dir = (
            args.out / f"fold-{fold}"
            if args.recipe == "final"
            else args.out / args.recipe / f"fold-{fold}"
        )
        checkpoint = fold_dir / "last.pt"
        print(
            f"\n=== fold {fold}: {len(test)} held-out images "
            f"({sum(len(h) for _, h in test.samples)} holes) ===",
            flush=True,
        )
        if args.reuse and checkpoint.exists():
            model = load_model(checkpoint, device)
        else:
            set_seed(args.seed + fold)
            train_base = AnnotatedRectifiedDataset(
                manifest, sources=train_sources
            )
            if args.recipe == "zoom":
                train_base = ZoomedArrowDataset(
                    train_base,
                    max_zoom=args.max_zoom,
                    share=args.zoom_share,
                    seed=args.seed + fold,
                )
            train = DihedralArrowDataset(
                train_base,
                seed=args.seed + fold,
            )
            loader = loader_for(
                ConcatDataset([train] * repeats + [replay]),
                args.batch,
                0,
                shuffle=True,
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

            Trainer(
                model,
                loss_step,
                lr=args.lr,
                epochs=args.epochs,
                device=args.device,
                checkpoint_dir=fold_dir,
            ).fit(loader)
        for entry in _collect_by_id(
            model, test, args, device, input_size=args.score_input_size
        ):
            oof["tuned"].append(entry)
            oof["baseline"].append(baseline[entry[0]["id"]])

    policy = dict(POLICY)
    if args.recipe == "zoom":
        policy["real-spot"] = 0.25
    rows = build_rows(oof, policy)
    results = {
        "config": {
            key: str(value) if isinstance(value, Path) else value
            for key, value in vars(args).items()
        },
        "policy": policy,
        "baseline_threshold": BASELINE_THRESHOLD,
        "sparse_max_holes": SPARSE_MAX,
        "folds": {name: sorted(sources) for name, sources in splits.items()},
        "strata": {},
        "threshold_sweep": threshold_sweep(oof),
        "images": rows,
    }
    for name, keep in STRATA.items():
        subset = [row for row in rows if keep(row)]
        if subset:
            results["strata"][name] = summarize_stratum(
                subset, args.bootstrap, args.seed
            )
    results_dir = (
        args.out if args.recipe == "final" else args.out / args.recipe
    )
    (results_dir / "results.json").write_text(
        json.dumps(results, indent=2, default=str) + "\n"
    )

    print(
        f"\n{'stratum':8} {'imgs':>4} {'grp':>3} {'holes':>5}  "
        f"{'baseline F1':>18}  {'tuned F1':>18}  {'delta F1':>20}  "
        f"{'tuned macro':>18}"
    )
    for name, stratum in results["strata"].items():

        def cell(block):
            low, high = block["ci95"]
            return f"{block['value']:.3f} [{low:.3f},{high:.3f}]"

        print(
            f"{name:8} {stratum['n_images']:4d} {stratum['n_groups']:3d} "
            f"{stratum['n_truth']:5d}  "
            f"{cell(stratum['baseline']['f1']):>18}  "
            f"{cell(stratum['tuned']['f1']):>18}  "
            f"{cell(stratum['delta']['f1']):>20}  "
            f"{cell(stratum['tuned']['macro_f1']):>18}"
        )
    print(f"\nresults: {results_dir / 'results.json'}")


if __name__ == "__main__":
    main()
