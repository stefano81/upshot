"""Adjudicate production vs learned-edge calibration with hand-placed taps.

On real FITA photos there is no ground truth for the face homography,
and rim taps alone mostly test the rim fit, which the cardinal-point
estimators satisfy by construction. So each photo is
tapped twice: four points on the outer rim (face radius 1.0) and four
points on the outer edge of the red ring (radius 0.4, where red meets blue).
A second round repeats both at the diagonals, halfway between the first
taps, because the cardinal directions are the ones the production
estimator fits. A homography is scored by how far the mapped taps land
from their radius, in rings (1 ring = 0.1 face radius).

Usage (from training/):
  uv run python -m experiments.task_b_adjudicate pack
  uv run python -m tools.annotate ../debug_out/annotation/adjudicate/manifest.json
  uv run python -m tools.annotate ../debug_out/annotation/adjudicate-r04/manifest.json
  uv run python -m tools.annotate ../debug_out/annotation/adjudicate-diag-rim/manifest.json
  uv run python -m tools.annotate ../debug_out/annotation/adjudicate-diag-r04/manifest.json
  uv run python -m experiments.task_b_adjudicate score
  uv run python -m experiments.task_b_adjudicate scale
"""

from __future__ import annotations

import argparse
import json
import math
import statistics
from collections import defaultdict
from pathlib import Path

import torch

from experiments.task_b_conic_vs_production import _matrix
from tools.annotation_pack import _item, write_pack

REPO = Path(__file__).resolve().parents[2]
DEBUG = REPO / "debug_out"
PACK = DEBUG / "annotation" / "adjudicate"
INNER_PACK = DEBUG / "annotation" / "adjudicate-r04"
DIAG_PACK = DEBUG / "annotation" / "adjudicate-diag-rim"
DIAG_INNER_PACK = DEBUG / "annotation" / "adjudicate-diag-r04"
COMPARE = DEBUG / "taskb-compare"
LEARNED = DEBUG / "task-b-ring-edge-head" / "gates_learned_thr0.5.json"
PHOTOS = REPO / "debug_photos" / "archery-target-fita-60cm"
# Learned-edge conic accepted on all of these. 441 and 476 are controls
# where production already agrees with it; the rest disagree by 0.1 to 0.36.
PHOTO_IDS = (116, 441, 475, 477, 478, 12, 123, 194, 165, 476)
RINGS = {"rim": 1.0, "r04": 0.4, "rimD": 1.0, "r04D": 0.4}
PACKS = {
    "rim": PACK,
    "r04": INNER_PACK,
    "rimD": DIAG_PACK,
    "r04D": DIAG_INNER_PACK,
}
NOTES = {
    "rim": "STEP 1, RIM: four points on the outermost PRINTED circle, the outer "
    "edge of the white scoring ring (NOT the paper edge), top, right, "
    "bottom, left.",
    "r04": "STEP 2, RED RING: four points where the RED band meets the BLUE "
    "band, well inside the face (NOT the rim), top, right, bottom, left.",
    "rimD": "STEP 3, RIM, DIAGONALS: four points on the outermost PRINTED "
    "circle, halfway between your earlier rim points: up-right, "
    "down-right, down-left, up-left.",
    "r04D": "STEP 4, RED RING, DIAGONALS: four points where the RED band "
    "meets the BLUE band, halfway between your earlier points: up-right, "
    "down-right, down-left, up-left.",
}


def build_pack() -> None:
    """Writes one pack per round; a pack that already exists is left alone."""
    for key, folder in PACKS.items():
        if (folder / "manifest.json").exists():
            continue
        items = []
        for number in PHOTO_IDS:
            item = _item(
                f"fita-{number}-{key}",
                PHOTOS / f"{number}.jpeg",
                face_type="single",
                source_id=f"fita-{number}",
                spot=0,
            )
            item["initial"]["note"] = NOTES[key]
            items.append(item)
        manifest = {"version": 1, "kind": "rim-eval", "items": items}
        print("wrote", write_pack(manifest, folder))


def tap_error(taps, matrix: torch.Tensor, radius: float) -> list[float]:
    pts = torch.tensor(taps, dtype=torch.float64)
    homogeneous = torch.cat([pts, torch.ones(len(pts), 1, dtype=torch.float64)], 1)
    mapped = (matrix @ homogeneous.T).T
    xy = mapped[:, :2] / mapped[:, 2:3]
    return [abs(float(v) - radius) / 0.1 for v in xy.norm(dim=1)]


def score() -> None:
    states = {
        key: json.loads((folder / "annotations.json").read_text())["items"]
        for key, folder in PACKS.items()
        if (folder / "annotations.json").exists()
    }
    production = {
        r["id"]: r
        for r in json.loads((COMPARE / "production.json").read_text())["rows"]
    }
    learned = json.loads(LEARNED.read_text())
    print("error in rings (mean / max over 4 taps); 1 ring = 0.1 face radius")
    print(f"{'photo':8} {'ring':5} {'production':>16} {'learned conic':>16}  winner")
    totals: dict[str, dict[str, list[float]]] = {
        key: {"production": [], "learned": []} for key in RINGS
    }
    for number in PHOTO_IDS:
        name = f"fita/{number}.jpeg"
        winner = production[name]["winner"]
        estimators = {
            "production": _matrix(winner),
            "learned": torch.tensor(
                learned[name]["matrix"], dtype=torch.float64
            ).reshape(3, 3),
        }
        for key, radius in RINGS.items():
            entry = states.get(key, {}).get(f"fita-{number}-{key}", {})
            taps = entry.get("rim", [])
            if entry.get("status") != "ok" or len(taps) != 4:
                print(f"{number:<8} {key:5} not annotated")
                continue
            cells = {}
            for label, matrix in estimators.items():
                errors = tap_error(taps, matrix, radius)
                cells[label] = f"{sum(errors) / 4:5.2f} / {max(errors):5.2f}"
                totals[key][label].extend(errors)
            print(
                f"{number:<8} {key:5} {cells['production']:>16} "
                f"{cells['learned']:>16}  {winner['stage']}/{winner['verdict']}"
            )
    for key, radius in RINGS.items():
        for label, errors in totals[key].items():
            if errors:
                mean = sum(errors) / len(errors)
                print(
                    f"{key:5} (radius {radius}) mean error, {label}: "
                    f"{mean:.2f} rings ({len(errors)} taps)"
                )


def _circle(radius: float, count: int = 48) -> torch.Tensor:
    angle = torch.arange(count, dtype=torch.float64) * (2 * math.pi / count)
    return torch.stack(
        [radius * torch.cos(angle), radius * torch.sin(angle), torch.ones_like(angle)]
    )


def _mapped_norm(candidate: torch.Tensor, learned: torch.Tensor, radius: float):
    """Mean and spread of ``|candidate(photo point)|`` over the learned
    conic's circle of ``radius``: 1.0 means the same scale, the spread is
    the angular distortion."""
    photo = torch.linalg.inv(learned) @ _circle(radius)
    mapped = candidate @ photo
    norms = (mapped[:2] / mapped[2:3]).norm(dim=0)
    return float(norms.mean()) / radius, float(norms.std())


def scale() -> None:
    """Scale of every production candidate relative to the learned conic,
    over all FITA photos where the conic is accepted, grouped by stage."""
    production = {
        r["id"]: r
        for r in json.loads((COMPARE / "production.json").read_text())["rows"]
    }
    rows: dict[tuple[str, bool], list[tuple[float, float, float]]] = defaultdict(list)
    for name, record in json.loads(LEARNED.read_text()).items():
        if not record["accepted"] or not name.startswith("fita"):
            continue
        reference = torch.tensor(record["matrix"], dtype=torch.float64).reshape(3, 3)
        winner = production[name]["winner"]
        winner_h = _matrix(winner) if winner else None
        for candidate in production[name]["candidates"]:
            matrix = _matrix(candidate)
            if matrix is None:
                continue
            rim, spread = _mapped_norm(matrix, reference, 1.0)
            inner, _ = _mapped_norm(matrix, reference, 0.4)
            is_winner = winner_h is not None and torch.equal(matrix, winner_h)
            rows[(candidate["stage"], is_winner)].append((rim, inner, spread))
    print("production scale relative to the learned conic (1.0 = same)")
    for (stage, is_winner), values in sorted(rows.items()):
        rim = sorted(v[0] for v in values)
        print(
            f"  {stage:13} {'winner ' if is_winner else 'any    '}n={len(values):3d} "
            f"rim median {statistics.median(rim):.3f} "
            f"(IQR {rim[len(rim) // 4]:.3f}-{rim[3 * len(rim) // 4]:.3f}) "
            f"r0.4 median {statistics.median(v[1] for v in values):.3f} "
            f"angular std {statistics.median(v[2] for v in values):.3f} "
            f"within 3%: {sum(abs(x - 1) < 0.03 for x in rim)}"
        )


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("command", choices=("pack", "score", "scale"))
    args = parser.parse_args()
    {"pack": build_pack, "score": score, "scale": scale}[args.command]()


if __name__ == "__main__":
    main()
