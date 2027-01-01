"""Seed ensembling and dihedral test-time augmentation for Task A.

Scores the reviewed eval pack (source-disjoint from every training
base) with the final model alone, with 8-fold dihedral TTA, with a
4-model ensemble, and with both. Metrics follow the Dart hybrid
harness: the app's 5 mm duplicate suppression, a 12 px greedy
one-to-one match, and every marked hole counted (including holes
outside the face circle).

Fusion (primary, ``avg``). Every pass is inverse-transformed into the
original frame and the maps are averaged, then decoded with the
production decode. The heatmap is a plain grid permutation. Offsets are
vectors and the cell convention (cell c covers pixels 2c..2c+1, label
= pixel index) is not exactly flip-equivariant, so each pass's offset
plane is converted to an absolute predicted point map, that point map
is moved with the exact point transform ``dihedral_arrow`` applies to
training labels, and the offset is recomputed relative to the original
cell centre.

Cross-check (``merge``, TTA arms only). Each pass is decoded to points,
mapped back, clustered greedily by confidence; the cluster score is the
mean over passes of the local 3x3 heatmap maximum at the cluster
position and its position the confidence-weighted mean of one member
per pass.

Usage (from training/):
  uv run python -m experiments.task_a_tta_ensemble
"""

from __future__ import annotations

import argparse
import json
import time
from pathlib import Path

import numpy as np
import torch

from data.annotated_dataset import AnnotatedRectifiedDataset, dihedral_arrow
from experiments.task_a_comparison import decode_peaks
from experiments.task_a_real_finetune import (
    item_group,
    load_model,
    metrics_with_nms,
    nms_radius,
)
from tools.photo_disjoint import assert_disjoint

REPO = Path(__file__).resolve().parents[2]
DEBUG = REPO / "debug_out"
DEFAULT_BASES = DEBUG / "annotation" / "bases"
DEFAULT_PACK = DEBUG / "annotation" / "eval-a4-photo-disjoint" / "manifest.json"
DEFAULT_OUT = DEBUG / "task-a-tta-ensemble"
CHECKPOINTS = (
    DEBUG / "task-a-final" / "model.pt",
    DEBUG / "task-a-real-replay-filtered/replay-full/seed-20261229/last.pt",
    DEBUG / "task-a-real-replay-filtered-seed30/replay-full/seed-20261230/last.pt",
    DEBUG / "task-a-real-replay-filtered-seed31/replay-full/seed-20261231/last.pt",
)
THRESHOLDS = (0.10, 0.15, 0.20, 0.25, 0.30, 0.35)
REFERENCE_THRESHOLD = 0.25
FLOOR = 0.05  # decode floor, as in collect_predictions
SIZE = 512
STRIDE = 2
INCOMPLETE_ID = "eval-013"

IDENTITY = (0, False)
ROTATIONS = tuple((turns, False) for turns in range(4))
DIHEDRAL = tuple((turns, flip) for flip in (False, True) for turns in range(4))
# name -> (model indices, transforms, fusion)
ARMS = {
    "a_final": ((0,), (IDENTITY,), "avg"),
    "b_tta8": ((0,), DIHEDRAL, "avg"),
    "b4_rot4": ((0,), ROTATIONS, "avg"),
    "c_ens4": ((0, 1, 2, 3), (IDENTITY,), "avg"),
    "d_ens4_tta8": ((0, 1, 2, 3), DIHEDRAL, "avg"),
    "b_tta8_merge": ((0,), DIHEDRAL, "merge"),
    "d_ens4_tta8_merge": ((0, 1, 2, 3), DIHEDRAL, "merge"),
}


def forward_points(points: np.ndarray, turns: int, flip: bool) -> np.ndarray:
    """Original-frame points to the transformed frame (as dihedral_arrow)."""
    x, y = points[:, 0].copy(), points[:, 1].copy()
    if flip:
        x = (SIZE - 1) - x
    for _ in range(turns % 4):
        x, y = y, (SIZE - 1) - x
    return np.stack([x, y], axis=1)


def inverse_points(points: np.ndarray, turns: int, flip: bool) -> np.ndarray:
    """Transformed-frame points back to the original frame."""
    x, y = points[:, 0].copy(), points[:, 1].copy()
    for _ in range(turns % 4):
        x, y = (SIZE - 1) - y, x
    if flip:
        x = (SIZE - 1) - x
    return np.stack([x, y], axis=1)


def check_transforms() -> None:
    """The point maps must agree with how dihedral_arrow moves pixels."""
    rng = np.random.default_rng(0)
    for turns, flip in DIHEDRAL:
        image = torch.zeros(1, SIZE, SIZE)
        row, col = 100, 300
        image[0, row, col] = 1.0
        moved, _ = dihedral_arrow(image, torch.zeros(0, 2), turns, flip)
        idx = int(torch.argmax(moved))
        found = np.array([[idx % SIZE, idx // SIZE]], dtype=np.float64)
        expected = forward_points(np.array([[col, row]], dtype=np.float64), turns, flip)
        assert np.allclose(found, expected), (turns, flip, found, expected)
        points = rng.uniform(0, SIZE - 1, size=(5, 2))
        round_trip = inverse_points(forward_points(points, turns, flip), turns, flip)
        assert np.allclose(round_trip, points), (turns, flip)


def grid_inverse(maps: torch.Tensor, turns: int, flip: bool) -> torch.Tensor:
    """Undo ``dihedral_arrow``'s spatial permutation on (..., H, W) maps."""
    maps = torch.rot90(maps, -(turns % 4), dims=[-2, -1])
    return torch.flip(maps, dims=[-1]) if flip else maps


def cell_centres(n: int) -> torch.Tensor:
    """Cell centres in pixels as (2, n, n): x plane then y plane."""
    cells = (torch.arange(n, dtype=torch.float32) + 0.5) * STRIDE
    return torch.stack(
        [cells.reshape(1, n).expand(n, n), cells.reshape(n, 1).expand(n, n)]
    )


def to_original_frame(heat: torch.Tensor, offset: torch.Tensor, turns, flip):
    """Pass-frame heat (H, W) and offset (2, H, W) in the original frame."""
    n = heat.shape[-1]
    centres = cell_centres(n)
    absolute = (centres + offset * STRIDE).reshape(2, -1).numpy().astype(np.float64)
    points = inverse_points(absolute.T, turns, flip)
    point_map = torch.from_numpy(points.T.reshape(2, n, n)).float()
    moved = grid_inverse(torch.cat([heat.unsqueeze(0), point_map]), turns, flip)
    return moved[0], (moved[1:] - centres) / STRIDE


def check_map_inverse() -> None:
    """A synthetic peak must survive inverse mapping at the same point."""
    n = SIZE // STRIDE
    rng = np.random.default_rng(1)
    for turns, flip in DIHEDRAL:
        for point in rng.uniform(8, SIZE - 8, size=(6, 2)):
            moved = forward_points(point[None], turns, flip)[0]
            cx, cy = int(moved[0] // STRIDE), int(moved[1] // STRIDE)
            heat = torch.zeros(n, n)
            heat[cy, cx] = 1.0
            offset = torch.zeros(2, n, n)
            offset[0, cy, cx] = moved[0] / STRIDE - (cx + 0.5)
            offset[1, cy, cx] = moved[1] / STRIDE - (cy + 0.5)
            fused_heat, fused_offset = to_original_frame(heat, offset, turns, flip)
            (peak,) = decode_peaks(fused_heat, fused_offset, 0.5)
            assert abs(peak[0] - point[0]) < 1e-3, (turns, flip, peak, point)
            assert abs(peak[1] - point[1]) < 1e-3, (turns, flip, peak, point)


def decode_pass(heat: torch.Tensor, offset: torch.Tensor, turns: int, flip: bool):
    """Decoded peaks (n, 3) mapped back to the original frame."""
    peaks = decode_peaks(heat, offset, FLOOR)
    if not peaks:
        return np.zeros((0, 3))
    array = np.asarray(peaks, dtype=np.float64)
    array[:, :2] = inverse_points(array[:, :2], turns, flip)
    return array


def merge_passes(passes: list[dict], radius: float) -> list[tuple[float, float, float]]:
    """Greedy cluster of per-pass peaks; mean-heatmap score per cluster."""
    peaks = np.concatenate([p["peaks"] for p in passes])
    owner = np.concatenate(
        [np.full(len(p["peaks"]), i) for i, p in enumerate(passes)]
    ).astype(int)
    order = np.argsort(-peaks[:, 2], kind="stable")
    peaks, owner = peaks[order], owner[order]
    alive = np.ones(len(peaks), dtype=bool)
    positions = []
    for seed in range(len(peaks)):
        if not alive[seed]:
            continue
        distance2 = ((peaks[:, :2] - peaks[seed, :2]) ** 2).sum(axis=1)
        within = alive & (distance2 <= radius**2)
        alive &= ~within
        members = {}
        for index in np.flatnonzero(within):  # confidence-descending
            members.setdefault(owner[index], index)
        chosen = peaks[list(members.values())]
        weights = chosen[:, 2]
        positions.append((chosen[:, :2] * weights[:, None]).sum(0) / weights.sum())
    if not positions:
        return []
    positions = np.asarray(positions)
    score = np.zeros(len(positions))
    for p in passes:
        mapped = forward_points(positions, p["turns"], p["flip"])
        cells = np.clip(np.floor(mapped / STRIDE).astype(int), 0, SIZE // STRIDE - 1)
        padded = np.pad(p["heat"], 1)
        window = np.maximum.reduce(
            [
                padded[cells[:, 1] + 1 + dy, cells[:, 0] + 1 + dx]
                for dy in (-1, 0, 1)
                for dx in (-1, 0, 1)
            ]
        )
        score += window
    score /= len(passes)
    order = np.argsort(-score, kind="stable")
    return [
        (float(positions[i, 0]), float(positions[i, 1]), float(score[i])) for i in order
    ]


def image_counts(prediction, truth, provenance: str, threshold: float) -> list[int]:
    metrics = metrics_with_nms(([prediction], [truth], [provenance]), threshold)
    return [metrics["tp"], metrics["fp"], metrics["fn"]]


def f1_of(tp, fp, fn):
    return 2 * tp / np.maximum(2 * tp + fp + fn, 1)


def pooled(counts: np.ndarray) -> dict:
    tp, fp, fn = (int(v) for v in counts.sum(axis=0))
    precision = tp / max(tp + fp, 1)
    recall = tp / max(tp + fn, 1)
    return {
        "tp": tp,
        "fp": fp,
        "fn": fn,
        "precision": precision,
        "recall": recall,
        "f1": float(f1_of(tp, fp, fn)),
    }


def group_sums(counts: np.ndarray, groups: list[str]):
    """counts (images, 3) -> (groups, 3) sums."""
    names = sorted(set(groups))
    index = {name: i for i, name in enumerate(names)}
    sums = np.zeros((len(names), 3))
    for row, group in zip(counts, groups, strict=True):
        sums[index[group]] += row
    return sums


def bootstrap_difference(
    arm_sums: np.ndarray, base_sums: np.ndarray, n_boot: int, seed: int
) -> dict:
    """Paired micro-F1 difference, resampling whole source groups."""
    n_groups = len(arm_sums)
    rng = np.random.default_rng(seed)
    draws = rng.integers(0, n_groups, size=(n_boot, n_groups))
    weights = np.stack([np.bincount(d, minlength=n_groups) for d in draws])
    boot_arm = weights @ arm_sums
    boot_base = weights @ base_sums
    delta = f1_of(*boot_arm.T) - f1_of(*boot_base.T)
    point = f1_of(*arm_sums.sum(0)) - f1_of(*base_sums.sum(0))
    low, high = np.percentile(delta, [2.5, 97.5])
    return {
        "delta_f1": float(point),
        "ci95": [float(low), float(high)],
        "p_delta_le_0": float((delta <= 0).mean()),
    }


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--pack", type=Path, default=DEFAULT_PACK)
    parser.add_argument("--bases", type=Path, default=DEFAULT_BASES)
    parser.add_argument(
        "--allow-shared-photos",
        action="store_true",
        help="score on a pack that shares original photos with the bases",
    )
    parser.add_argument("--out", type=Path, default=DEFAULT_OUT)
    parser.add_argument("--bootstrap", type=int, default=5000)
    parser.add_argument("--seed", type=int, default=20261229)
    parser.add_argument(
        "--cluster-px",
        type=float,
        default=nms_radius("real-single"),
        help="merge radius for decoded points (default: the 5 mm NMS radius)",
    )
    args = parser.parse_args()
    if not args.allow_shared_photos:
        assert_disjoint(args.bases / "manifest.json", args.pack)
    torch.set_num_threads(4)
    args.out.mkdir(parents=True, exist_ok=True)
    check_transforms()
    check_map_inverse()

    device = torch.device("cpu")
    models = [load_model(path, device).eval() for path in CHECKPOINTS]
    # Marked holes outside the face circle count as misses, as in the
    # Dart harness, so the dataset's inside-face filter is off.
    dataset = AnnotatedRectifiedDataset(args.pack, status="ok", inside_face=False)

    ids, groups, truths, provenances = [], [], [], []
    predictions: dict[str, list] = {name: [] for name in ARMS}
    started = time.time()
    for index, (item, _) in enumerate(dataset.samples):
        image, centers, provenance = dataset[index]
        ids.append(item["id"])
        groups.append(item_group(item))
        truths.append(centers)
        provenances.append(provenance)
        batch = torch.stack(
            [dihedral_arrow(image, centers, t, f)[0] for t, f in DIHEDRAL]
        )
        passes: dict[tuple[int, tuple[int, bool]], dict] = {}
        with torch.no_grad():
            for m, model in enumerate(models):
                heat, offset = model(batch)
                for k, (turns, flip) in enumerate(DIHEDRAL):
                    fused_heat, fused_offset = to_original_frame(
                        heat[k, 0], offset[k], turns, flip
                    )
                    passes[(m, (turns, flip))] = {
                        "turns": turns,
                        "flip": flip,
                        "heat": heat[k, 0].numpy(),
                        "peaks": decode_pass(heat[k, 0], offset[k], turns, flip),
                        "orig_heat": fused_heat,
                        "orig_offset": fused_offset,
                    }
        for name, (members, transforms, fusion) in ARMS.items():
            chosen = [passes[(m, t)] for m in members for t in transforms]
            if fusion == "avg":
                predictions[name].append(
                    decode_peaks(
                        torch.stack([p["orig_heat"] for p in chosen]).mean(0),
                        torch.stack([p["orig_offset"] for p in chosen]).mean(0),
                        FLOOR,
                    )
                )
            else:
                predictions[name].append(merge_passes(chosen, args.cluster_px))
        print(
            f"{item['id']} done ({index + 1}/{len(dataset)}, "
            f"{time.time() - started:.0f}s)",
            flush=True,
        )

    # Per-image counts at every threshold: counts[arm][t] -> (images, 3).
    counts = {
        arm: {
            t: np.array(
                [
                    image_counts(pred, truth, prov, t)
                    for pred, truth, prov in zip(
                        predictions[arm], truths, provenances, strict=True
                    )
                ]
            )
            for t in THRESHOLDS
        }
        for arm in predictions
    }

    complete = np.array([i != INCOMPLETE_ID for i in ids])
    subsets = {
        f"complete_{int(complete.sum())}": complete,
        f"all_{len(ids)}": np.ones(len(ids), dtype=bool),
    }
    passes_per_photo = {
        **{name: len(m) * len(t) for name, (m, t, _) in ARMS.items()},
    }

    results = {
        "config": {
            "checkpoints": [str(p) for p in CHECKPOINTS],
            "thresholds": THRESHOLDS,
            "match_px": 12.0,
            "nms_px": nms_radius("real-single"),
            "cluster_px": args.cluster_px,
            "bootstrap": args.bootstrap,
            "seed": args.seed,
            "holes_marked": int(sum(len(t) for t in truths)),
        },
        "passes_per_photo": passes_per_photo,
        "subsets": {},
    }
    for subset, mask in subsets.items():
        sub_groups = [g for g, keep in zip(groups, mask, strict=True) if keep]
        block = {
            "n_images": int(mask.sum()),
            "n_groups": len(set(sub_groups)),
            "n_holes": int(sum(len(t) for t, k in zip(truths, mask, strict=True) if k)),
            "arms": {},
        }
        base = group_sums(counts["a_final"][REFERENCE_THRESHOLD][mask], sub_groups)
        base_best_t = max(
            THRESHOLDS,
            key=lambda t: pooled(counts["a_final"][t][mask])["f1"],
        )
        base_best = group_sums(counts["a_final"][base_best_t][mask], sub_groups)
        block["a_best_threshold"] = base_best_t
        for arm in counts:
            sweep = {f"{t:.2f}": pooled(counts[arm][t][mask]) for t in THRESHOLDS}
            best_t = max(THRESHOLDS, key=lambda t: sweep[f"{t:.2f}"]["f1"])
            entry = {
                "sweep": sweep,
                "at_0.25": sweep["0.25"],
                "best_threshold": best_t,
                "best": sweep[f"{best_t:.2f}"],
                "vs_a_at_0.25": bootstrap_difference(
                    group_sums(counts[arm][0.25][mask], sub_groups),
                    base,
                    args.bootstrap,
                    args.seed,
                ),
                "best_vs_a_at_0.25": bootstrap_difference(
                    group_sums(counts[arm][best_t][mask], sub_groups),
                    base,
                    args.bootstrap,
                    args.seed,
                ),
                "best_vs_a_best": bootstrap_difference(
                    group_sums(counts[arm][best_t][mask], sub_groups),
                    base_best,
                    args.bootstrap,
                    args.seed,
                ),
            }
            block["arms"][arm] = entry
        results["subsets"][subset] = block

    # Cost of one pass on this CPU (batch 1), for the multiplier context.
    probe = torch.stack([dataset[0][0]])
    with torch.no_grad():
        models[0](probe)
        start = time.perf_counter()
        for _ in range(5):
            models[0](probe)
    results["cpu_ms_per_pass_batch1"] = (time.perf_counter() - start) / 5 * 1000

    results["per_image"] = [
        {
            "id": ids[i],
            "group": groups[i],
            "n_truth": len(truths[i]),
            **{arm: counts[arm][0.25][i].tolist() for arm in counts},
        }
        for i in range(len(ids))
    ]
    (args.out / "results.json").write_text(json.dumps(results, indent=2) + "\n")

    lines = []
    for subset, block in results["subsets"].items():
        lines.append(
            f"\n== {subset}: {block['n_images']} faces, {block['n_groups']} "
            f"groups, {block['n_holes']} holes =="
        )
        lines.append(
            f"{'arm':18} {'pass':>4} {'thr':>5} {'TP':>5} {'FP':>5} {'FN':>5} "
            f"{'P':>6} {'R':>6} {'F1':>6}   dF1 vs a@0.25 [95% CI]"
        )
        for arm, entry in block["arms"].items():
            for label, row, diff in (
                ("0.25", entry["at_0.25"], entry["vs_a_at_0.25"]),
                (
                    f"{entry['best_threshold']:.2f}*",
                    entry["best"],
                    entry["best_vs_a_at_0.25"],
                ),
            ):
                lines.append(
                    f"{arm:18} {passes_per_photo[arm]:4d} {label:>5} "
                    f"{row['tp']:5d} {row['fp']:5d} {row['fn']:5d} "
                    f"{row['precision']:6.3f} {row['recall']:6.3f} "
                    f"{row['f1']:6.3f}   {diff['delta_f1']:+.4f} "
                    f"[{diff['ci95'][0]:+.4f}, {diff['ci95'][1]:+.4f}]"
                )
    for subset, block in results["subsets"].items():
        lines.append(f"\nF1 sweep, {subset}, and best-vs-a-best paired dF1:")
        lines.append(f"{'arm':18} " + " ".join(f"{t:>6.2f}" for t in THRESHOLDS))
        for arm, entry in block["arms"].items():
            diff = entry["best_vs_a_best"]
            cells = " ".join(
                f"{entry['sweep'][f'{t:.2f}']['f1']:6.3f}" for t in THRESHOLDS
            )
            lines.append(
                f"{arm:18} {cells}   best-vs-a-best {diff['delta_f1']:+.4f} "
                f"[{diff['ci95'][0]:+.4f}, {diff['ci95'][1]:+.4f}]"
            )

    lines.append(
        "\n(* = best threshold on this pack; optimistic, chosen on the eval set)"
    )
    lines.append(f"CPU ms per pass (batch 1): {results['cpu_ms_per_pass_batch1']:.0f}")
    text = "\n".join(lines)
    (args.out / "summary.txt").write_text(text + "\n")
    print(text)
    print(f"\nresults: {args.out / 'results.json'}")


if __name__ == "__main__":
    main()
