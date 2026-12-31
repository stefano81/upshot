"""Does re-encoding a photo change the app's automatic calibration?

The gallery import re-encodes the picked photo, so the calibration can
see slightly different pixels than the original file. This script
writes re-encoded copies of the photos in a Dart calibration job list,
and compares the calibration the Dart harness returns for each copy
with the one it returns for the original.

Two steps (the Dart run sits between them)::

    uv run python -m experiments.calibration_recode_robustness make \
        --jobs ../debug_out/taskb-compare/jobs.json \
        --out ../debug_out/recode
    cd .. && flutter test tool/calibration_dump_test.dart \
        --dart-define=CONIC=true \
        --dart-define=JOBS=debug_out/recode/jobs.json \
        --dart-define=OUT=debug_out/recode/production.json
    cd training && uv run python -m experiments.calibration_recode_robustness \
        compare --dump ../debug_out/recode/production.json

A homography maps photo pixels to face coordinates (rim radius 1). The
displacement of a copy is how far the rim's image moves, in the
original's pixel frame, relative to the rim's radius in pixels.
"""

from __future__ import annotations

import argparse
import json
import math
from collections import Counter
from pathlib import Path

import numpy as np
from PIL import Image

# (name, scale, JPEG quality)
VARIANTS: tuple[tuple[str, float, int], ...] = (
    ("q85", 1.0, 85),
    ("q60", 1.0, 60),
    ("half-q85", 0.5, 85),
)
_RIM_POINTS = 24
_BAD_DISPLACEMENT = 0.02


def _make(jobs_path: Path, out_dir: Path) -> None:
    jobs = json.loads(jobs_path.read_text())
    out_dir.mkdir(parents=True, exist_ok=True)
    rows: list[dict[str, object]] = []
    for index, job in enumerate(jobs):
        rows.append({"id": f"{index}|orig", "path": job["path"], "face": job["face"]})
        with Image.open(job["path"]) as image:
            exif = image.info.get("exif")
            rgb = image.convert("RGB")
            for name, scale, quality in VARIANTS:
                size = (round(rgb.width * scale), round(rgb.height * scale))
                resized = rgb if scale == 1.0 else rgb.resize(size, Image.LANCZOS)
                target = out_dir / f"{index}-{name}.jpg"
                kwargs = {"exif": exif} if exif else {}
                resized.save(target, "JPEG", quality=quality, **kwargs)
                rows.append(
                    {
                        "id": f"{index}|{name}",
                        "path": str(target.resolve()),
                        "face": job["face"],
                    }
                )
    (out_dir / "jobs.json").write_text(json.dumps(rows, indent=1))
    print(f"wrote {len(rows)} jobs to {out_dir / 'jobs.json'}")


def _rim_in_original_frame(
    matrix: list[float], scale: tuple[float, float]
) -> np.ndarray:
    """Rim sample points in the original photo's pixel frame, shape (N, 2)."""
    inverse = np.linalg.inv(np.array(matrix, dtype=float).reshape(3, 3))
    angles = np.linspace(0, 2 * math.pi, _RIM_POINTS, endpoint=False)
    face = np.stack([np.cos(angles), np.sin(angles), np.ones_like(angles)])
    photo = inverse @ face
    photo = photo[:2] / photo[2]
    return (photo / np.array(scale)[:, None]).T


def _displacement(original: np.ndarray, copy: np.ndarray) -> float:
    centre = original.mean(axis=0)
    radius = float(np.linalg.norm(original - centre, axis=1).mean())
    return float(np.linalg.norm(original - copy, axis=1).max() / radius)


def _accepted(row: dict[str, object]) -> dict[str, object] | None:
    """The row's winner, or None when calibration did not accept one."""
    winner = row.get("winner")
    return winner if isinstance(winner, dict) and winner.get("accepted") else None


def _compare(dump_path: Path) -> None:
    rows = json.loads(dump_path.read_text())["rows"]
    by_job: dict[str, dict[str, dict[str, object]]] = {}
    for row in rows:
        index, variant = str(row["id"]).split("|")
        by_job.setdefault(index, {})[variant] = row

    summary: dict[str, Counter[str]] = {name: Counter() for name, _, _ in VARIANTS}
    worst: list[tuple[float, str, str, str]] = []
    for index, variants in by_job.items():
        original = variants["orig"]
        base = _accepted(original)
        for name, _, _ in VARIANTS:
            copy = variants[name]
            winner = _accepted(copy)
            counter = summary[name]
            counter["photos"] += 1
            if base is None and winner is None:
                counter["both_fail"] += 1
                continue
            if base is None:
                counter["gained"] += 1
                continue
            if winner is None:
                counter["lost"] += 1
                worst.append((9.99, index, name, "lost"))
                continue
            if winner["stage"] != base["stage"]:
                counter["stage_changed"] += 1
            scale = (
                int(copy["width"]) / int(original["width"]),
                int(copy["height"]) / int(original["height"]),
            )
            moved = _displacement(
                _rim_in_original_frame(base["matrix"], (1.0, 1.0)),
                _rim_in_original_frame(winner["matrix"], scale),
            )
            counter["compared"] += 1
            if moved > _BAD_DISPLACEMENT:
                counter["moved_over_2pct"] += 1
                worst.append((moved, index, name, f"{base['stage']}>{winner['stage']}"))
    for name, counter in summary.items():
        print(name, dict(counter))
    for moved, index, name, note in sorted(worst, reverse=True)[:15]:
        print(f"  {moved:5.2f}  job {index:>4}  {name:9}  {note}")


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    sub = parser.add_subparsers(dest="command", required=True)
    make = sub.add_parser("make")
    make.add_argument("--jobs", type=Path, required=True)
    make.add_argument("--out", type=Path, required=True)
    compare = sub.add_parser("compare")
    compare.add_argument("--dump", type=Path, required=True)
    args = parser.parse_args()
    if args.command == "make":
        _make(args.jobs, args.out)
    else:
        _compare(args.dump)


if __name__ == "__main__":
    main()
