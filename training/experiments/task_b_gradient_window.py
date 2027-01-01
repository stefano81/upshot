"""Score the gradient-voting window sweep against the learned conic and taps.

``tool/gradient_window_probe_test.dart`` runs ``GradientVotingEstimator``
over the FITA photos with several anchor windows. For each window this
reports coverage (photos where the estimator still returns a transform),
its scale against the learned conic (1.0 = same; the conic is within
tapping noise on every tapped photo), and the hand-tap error on the
tapped photos.

  flutter test tool/gradient_window_probe_test.dart
  uv run python -m experiments.task_b_gradient_window
"""

from __future__ import annotations

import json
import statistics
import sys

import torch

sys.path.insert(0, ".")
from experiments.task_b_adjudicate import (  # noqa: E402
    ALL_IDS,
    DEBUG,
    KEY_IDS,
    PACKS,
    RINGS,
    _mapped_norm,
    tap_error,
)

LEARNED = DEBUG / "task-b-ring-edge-head" / "gates_learned_thr0.5.json"
SWEEP = DEBUG / "taskb-compare" / "gradient_window.json"


def main() -> None:
    sweep = {r["id"]: r for r in json.loads(SWEEP.read_text())["rows"]}
    learned = json.loads(LEARNED.read_text())
    states = {
        key: json.loads((folder / "annotations.json").read_text())["items"]
        for key, folder in PACKS.items()
        if (folder / "annotations.json").exists()
    }
    variants = [k for k in next(iter(sweep.values())) if k != "id"]
    print(
        f"{'window':10} {'photos':>6} {'with matrix':>11} {'rim scale median':>16} "
        f"{'IQR':>13} {'within 3%':>9} {'r0.4 median':>11}"
    )
    taps_by_variant: dict[str, dict[float, list[float]]] = {}
    for variant in variants:
        rim_scale: list[float] = []
        inner_scale: list[float] = []
        covered = 0
        taps: dict[float, list[float]] = {1.0: [], 0.4: []}
        for name, row in sweep.items():
            cell = row[variant]
            if not cell["matrix"]:
                continue
            covered += 1
            matrix = torch.tensor(cell["matrix"], dtype=torch.float64).reshape(3, 3)
            record = learned.get(name, {})
            if "matrix" in record:
                reference = torch.tensor(record["matrix"], dtype=torch.float64).reshape(
                    3, 3
                )
                rim_scale.append(_mapped_norm(matrix, reference, 1.0)[0])
                inner_scale.append(_mapped_norm(matrix, reference, 0.4)[0])
            number = int(name.split("/")[1].split(".")[0])
            if number not in ALL_IDS:
                continue
            for key, radius in RINGS.items():
                if number not in KEY_IDS[key]:
                    continue
                entry = states.get(key, {}).get(f"fita-{number}-{key}", {})
                tapped = entry.get("rim", [])
                if entry.get("status") == "ok" and len(tapped) == 4:
                    taps[radius].extend(tap_error(tapped, matrix, radius))
        taps_by_variant[variant] = taps
        rim = sorted(rim_scale)
        if not rim:
            print(
                f"{variant:10} {len(sweep):6d} {covered:11d} "
                f"{'n/a':>16} {'n/a':>13} {'0/0':>9} {'n/a':>11}"
            )
            continue
        iqr = f"{rim[len(rim) // 4]:.3f}-{rim[3 * len(rim) // 4]:.3f}"
        within = sum(abs(x - 1) < 0.03 for x in rim)
        print(
            f"{variant:10} {len(sweep):6d} {covered:11d} "
            f"{statistics.median(rim):16.3f} {iqr:>13} {within:5d}/{len(rim):<3d} "
            f"{statistics.median(inner_scale):11.3f}"
        )
    print("\nhand-tap error of the estimator's own transform (mean / worst ring)")
    for variant, taps in taps_by_variant.items():
        cells = [
            f"r={radius} {sum(e) / len(e):5.2f} / {max(e):5.2f} ({len(e) // 4} photos)"
            for radius, e in taps.items()
            if e
        ]
        print(f"  {variant:10} " + "   ".join(cells))


if __name__ == "__main__":
    main()
