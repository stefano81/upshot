"""Does knowing how many arrows were shot (and where the old ones are) help?

Production runs a history-blind detector at a fixed 0.25 threshold and
only afterwards dims candidates that match already-counted holes. This
simulation asks what a count-aware readout could add on the reviewed
real pack, without any retraining.

For every complete face (source-disjoint from all training bases) the
labelled holes are split at random into ``known`` (already scored in
earlier ends) and ``new`` (the end being photographed, N = 3 or 6). The
final model is run once; its candidates are suppressed at 5 mm, and the
candidates matching a known hole (12 px, one-to-one, highest confidence
first) are removed. Two readouts of the rest are compared on how many of
the N new holes they recover:

* threshold: keep candidates above 0.25 (what the app does now);
* top-N: keep the N most confident candidates, using the shot count
  (also reported for 2N and 3N, which show the recall available if the
  user is shown a few extra candidates to confirm).

Caveats. Known holes are assumed to be perfectly known, which is the
best case for the subtraction. Holes that were visible but not labelled
act as false positives for both readouts. Each face contributes the
same N, so faces with few labelled holes are skipped when they cannot
supply N new holes plus at least one known hole.

Usage (from training/):
  uv run python -m experiments.task_a_known_hole_topn
"""

from __future__ import annotations

import argparse
import json
from pathlib import Path

import numpy as np
import torch

from data.annotated_dataset import AnnotatedRectifiedDataset
from experiments.task_a_comparison import decode_peaks
from experiments.task_a_real_finetune import (
    item_group,
    load_model,
    nms_radius,
    suppress_duplicates,
)
from tools.photo_disjoint import assert_disjoint

REPO = Path(__file__).resolve().parents[2]
DEBUG = REPO / "debug_out"
DEFAULT_BASES = DEBUG / "annotation" / "bases"
DEFAULT_PACK = DEBUG / "annotation" / "eval-a4-photo-disjoint" / "manifest.json"
DEFAULT_MODEL = DEBUG / "task-a-final" / "model.pt"
DEFAULT_OUT = DEBUG / "task-a-known-hole-topn"
THRESHOLD = 0.25
FLOOR = 0.05
MATCH_PX = 12.0
INCOMPLETE_ID = "eval-013"


def greedy_match(
    candidates: list[tuple[float, float, float]], holes: np.ndarray
) -> dict[int, int]:
    """Candidate index -> hole index, one-to-one, highest confidence first."""
    taken: dict[int, int] = {}
    used: set[int] = set()
    order = sorted(range(len(candidates)), key=lambda i: -candidates[i][2])
    for i in order:
        cx, cy, _ = candidates[i]
        best, best_d = None, MATCH_PX
        for j, (hx, hy) in enumerate(holes):
            if j in used:
                continue
            d = float(np.hypot(cx - hx, cy - hy))
            if d <= best_d:
                best, best_d = j, d
        if best is not None:
            taken[i] = best
            used.add(best)
    return taken


def subtract_known(candidates, known: np.ndarray):
    """Drop, for each known hole, the closest candidate within 12 px."""
    removed: set[int] = set()
    for hx, hy in known:
        best, best_d = None, MATCH_PX
        for i, (cx, cy, _) in enumerate(candidates):
            if i in removed:
                continue
            d = float(np.hypot(cx - hx, cy - hy))
            if d <= best_d:
                best, best_d = i, d
        if best is not None:
            removed.add(best)
    return [c for i, c in enumerate(candidates) if i not in removed]


def hits(chosen, new: np.ndarray) -> int:
    return len(greedy_match(chosen, new))


def bootstrap_mean_difference(
    a: np.ndarray, b: np.ndarray, groups: list[str], n_boot: int, seed: int
) -> dict:
    """Paired mean difference over rows, resampling whole source groups."""
    names = sorted(set(groups))
    index = {g: i for i, g in enumerate(names)}
    sums = np.zeros((len(names), 2))
    counts = np.zeros(len(names))
    for x, y, g in zip(a, b, groups, strict=True):
        sums[index[g]] += (x, y)
        counts[index[g]] += 1
    rng = np.random.default_rng(seed)
    draws = rng.integers(0, len(names), size=(n_boot, len(names)))
    w = np.stack([np.bincount(d, minlength=len(names)) for d in draws])
    boot = (w @ sums) / np.maximum(w @ counts, 1)[:, None]
    delta = boot[:, 0] - boot[:, 1]
    point = (sums[:, 0].sum() - sums[:, 1].sum()) / counts.sum()
    low, high = np.percentile(delta, [2.5, 97.5])
    return {"delta": float(point), "ci95": [float(low), float(high)]}


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--pack", type=Path, default=DEFAULT_PACK)
    parser.add_argument("--bases", type=Path, default=DEFAULT_BASES)
    parser.add_argument(
        "--allow-shared-photos",
        action="store_true",
        help="score on a pack that shares original photos with the bases",
    )
    parser.add_argument("--model", type=Path, default=DEFAULT_MODEL)
    parser.add_argument("--out", type=Path, default=DEFAULT_OUT)
    parser.add_argument("--splits", type=int, default=20, help="random splits per face")
    parser.add_argument("--bootstrap", type=int, default=5000)
    parser.add_argument("--seed", type=int, default=20261230)
    args = parser.parse_args()
    if not args.allow_shared_photos:
        assert_disjoint(args.bases / "manifest.json", args.pack)
    torch.set_num_threads(4)
    args.out.mkdir(parents=True, exist_ok=True)

    model = load_model(args.model, torch.device("cpu")).eval()
    dataset = AnnotatedRectifiedDataset(args.pack, status="ok", inside_face=False)

    faces = []
    for index, (item, _) in enumerate(dataset.samples):
        if item["id"] == INCOMPLETE_ID:
            continue
        image, centers, provenance = dataset[index]
        with torch.no_grad():
            heat, offset = model(image[None])
        raw = decode_peaks(heat[0, 0], offset[0], FLOOR)
        candidates = suppress_duplicates(raw, nms_radius(provenance))
        faces.append(
            {
                "id": item["id"],
                "group": item_group(item),
                "holes": np.asarray(centers, dtype=float).reshape(-1, 2),
                "candidates": candidates,
            }
        )
        print(f"{item['id']}: {len(centers)} holes, {len(candidates)} candidates")

    rng = np.random.default_rng(args.seed)
    results = {"config": {"threshold": THRESHOLD, "match_px": MATCH_PX}, "n": {}}
    for n_new in (3, 6):
        rows = []
        for face in faces:
            holes = face["holes"]
            if len(holes) < n_new + 1:
                continue
            for _ in range(args.splits):
                pick = rng.permutation(len(holes))
                new, known = holes[pick[:n_new]], holes[pick[n_new:]]
                rest = subtract_known(face["candidates"], known)
                above = [c for c in rest if c[2] > THRESHOLD]
                ranked = sorted(rest, key=lambda c: -c[2])
                rows.append(
                    {
                        "group": face["group"],
                        "thr_hits": hits(above, new),
                        "thr_kept": len(above),
                        "top_hits": hits(ranked[:n_new], new),
                        "top2_hits": hits(ranked[: 2 * n_new], new),
                        "top3_hits": hits(ranked[: 3 * n_new], new),
                    }
                )
        groups = [r["group"] for r in rows]
        thr = np.array([r["thr_hits"] for r in rows]) / n_new
        top = np.array([r["top_hits"] for r in rows]) / n_new
        kept = np.array([r["thr_kept"] for r in rows])
        results["n"][str(n_new)] = {
            "rows": len(rows),
            "faces": len({r["group"] for r in rows}),
            "threshold_recall": float(thr.mean()),
            "threshold_mean_kept": float(kept.mean()),
            "threshold_precision": float(
                sum(r["thr_hits"] for r in rows) / max(kept.sum(), 1)
            ),
            "topn_recall": float(top.mean()),
            "top2n_recall": float(np.mean([r["top2_hits"] for r in rows]) / n_new),
            "top3n_recall": float(np.mean([r["top3_hits"] for r in rows]) / n_new),
            "topn_minus_threshold": bootstrap_mean_difference(
                top, thr, groups, args.bootstrap, args.seed
            ),
        }
        print(n_new, json.dumps(results["n"][str(n_new)], indent=2))

    (args.out / "results.json").write_text(json.dumps(results, indent=2))


if __name__ == "__main__":
    main()
