"""End-to-end A/B of the app's calibration with and without the learned conic.

Both arms come from ``tool/calibration_dump_test.dart``, which runs the
app's ``arbitratedCalibrationWork`` (classical chain, learned rim, verify
gate, arbitration) on every photo of ``taskb-compare/jobs.json``:

  flutter test tool/calibration_dump_test.dart \\
    --dart-define=JOBS=debug_out/taskb-compare/jobs.json \\
    --dart-define=OUT=debug_out/taskb-compare/ab_base.json
  flutter test tool/calibration_dump_test.dart \\
    --dart-define=JOBS=debug_out/taskb-compare/jobs.json \\
    --dart-define=CONIC=true \\
    --dart-define=OUT=debug_out/taskb-compare/ab_conic.json
  uv run python -m experiments.task_b_ab

The winner's homography is scored against the hand taps of the adjudication
rounds (FITA photos), the rim taps of the ``taps`` set, and the ground-truth
rows of the synthetic ``pack`` and ``pilot`` sets, for each arm.
"""

from __future__ import annotations

import json
import sys
from collections import Counter, defaultdict

import torch

sys.path.insert(0, ".")
from experiments.task_b_adjudicate import (  # noqa: E402
    ALL_IDS,
    KEY_IDS,
    PACKS,
    RINGS,
    tap_error,
)
from experiments.task_b_conic_vs_production import (  # noqa: E402
    WORK as COMPARE,
    gt_error,
    rim_tap_error,
)


def matrix(entry: dict | None) -> torch.Tensor | None:
    if not entry or not entry.get("matrix"):
        return None
    return torch.tensor(entry["matrix"], dtype=torch.float64).reshape(3, 3)


def load(name: str) -> dict[str, dict]:
    rows = json.loads((COMPARE / name).read_text())["rows"]
    return {row["id"]: row for row in rows}


def summary(errors: list[float]) -> str:
    if not errors:
        return "n/a"
    return f"{sum(errors) / len(errors):5.2f} / {max(errors):5.2f} ({len(errors)})"


def main() -> None:
    arms = {"base": load("ab_base.json"), "conic": load("ab_conic.json")}
    jobs = {j["id"]: j for j in json.loads((COMPARE / "jobs.json").read_text())}

    print("winner stage per arm")
    for label, rows in arms.items():
        stages = Counter(
            (r["winner"]["stage"] if r.get("winner") else "none")
            for r in rows.values()
            if "error" not in r
        )
        print(f"  {label:6} {dict(stages)}")
    changed = [
        i
        for i in jobs
        if (arms["base"][i].get("winner") or {}).get("stage")
        != (arms["conic"][i].get("winner") or {}).get("stage")
    ]
    print(f"photos whose winner stage changes: {len(changed)} of {len(jobs)}")
    errors = {
        label: sum("error" in r for r in rows.values()) for label, rows in arms.items()
    }
    print(f"photos with a harness error: {errors}")

    won = [
        r
        for r in arms["conic"].values()
        if r.get("winner") and r["winner"]["stage"] == "learnedConic"
    ]
    verdicts = Counter(r["winner"]["verdict"] for r in won)
    refined = [
        r["id"] for r in won if (r["winner"].get("refinement_scale_error") or 0) > 0
    ]
    print(f"conic winners: {len(won)}, verdicts {dict(verdicts)}")
    print(f"conic winners the verify loop refined: {len(refined)} {refined}")
    manual = {
        label: [i for i, r in rows.items() if not r.get("winner")]
        for label, rows in arms.items()
    }
    print(
        "no winner (manual): "
        + ", ".join(f"{label} {len(ids)}" for label, ids in manual.items())
    )

    states = {
        key: json.loads((folder / "annotations.json").read_text())["items"]
        for key, folder in PACKS.items()
        if (folder / "annotations.json").exists()
    }
    pooled: dict[tuple[str, float], list[float]] = defaultdict(list)
    worst_rows: list[tuple[float, str, str, float]] = []
    for number in ALL_IDS:
        name = f"fita/{number}.jpeg"
        for label, rows in arms.items():
            winner_matrix = matrix((rows[name] or {}).get("winner"))
            if winner_matrix is None:
                continue
            for key, radius in RINGS.items():
                if number not in KEY_IDS[key]:
                    continue
                entry = states.get(key, {}).get(f"fita-{number}-{key}", {})
                taps = entry.get("rim", [])
                if entry.get("status") != "ok" or len(taps) != 4:
                    continue
                errs = tap_error(taps, winner_matrix, radius)
                pooled[(label, radius)].extend(errs)
                worst_rows.append((max(errs), label, name, radius))
    print("\nFITA hand taps, winner of each arm (mean / worst ring, taps)")
    for radius in (1.0, 0.4):
        for label in arms:
            print(f"  r={radius} {label:6} {summary(pooled[(label, radius)])}")
    print("  worst five taps per arm:")
    for label in arms:
        top = sorted((w for w in worst_rows if w[1] == label), reverse=True)[:5]
        print(
            f"    {label:6} "
            + "; ".join(f"{n.split('/')[1]} r{r} {e:.2f}" for e, _, n, r in top)
        )

    print("\nground-truth rows (pack, pilot): worst radial error, face radii")
    worse = 0
    gt_rows = [j for j in jobs.values() if "photo_to_spot" in j]
    for job in gt_rows:
        line = []
        values = {}
        for label, rows in arms.items():
            winner_matrix = matrix((rows[job["id"]] or {}).get("winner"))
            values[label] = (
                gt_error(job["photo_to_spot"], winner_matrix)
                if winner_matrix is not None
                else None
            )
            line.append(
                f"{label} {values[label]:.4f}"
                if values[label] is not None
                else f"{label} none"
            )
        if (
            values["conic"] is not None
            and values["base"] is not None
            and values["conic"] > values["base"] + 0.002
        ):
            worse += 1
            line.append("<- conic worse")
        print(f"  {job['id'][:34]:34} " + "  ".join(line))
    print(
        f"rows where the conic arm is worse by more than 0.002: {worse} of {len(gt_rows)}"
    )

    print("\nrim taps of the `taps` set (worst |norm-1|, rings)")
    for job in jobs.values():
        if "rim_taps" not in job:
            continue
        cells = []
        for label, rows in arms.items():
            winner_matrix = matrix((rows[job["id"]] or {}).get("winner"))
            cells.append(
                f"{label} {rim_tap_error(job['rim_taps'], winner_matrix) * 10:5.2f}"
                if winner_matrix is not None
                else f"{label}  none"
            )
        print(f"  {job['id']:14} " + "  ".join(cells))


if __name__ == "__main__":
    main()
