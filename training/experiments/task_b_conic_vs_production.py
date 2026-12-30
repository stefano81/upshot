"""Compare the production calibration with the two-conic estimator.

Three stages, each re-runnable (run from ``training/``):

  uv run python -m experiments.task_b_conic_vs_production jobs
      Write the photo list for ``tool/calibration_dump_test.dart``.
  uv run python -m experiments.task_b_conic_vs_production conic
      Run the conic bootstrap (``tools.bootstrap_vet``) on every job.
  uv run python -m experiments.task_b_conic_vs_production compare
      Join the Dart dump with the conic results and report.

Between ``jobs`` and ``conic``/``compare`` run the Dart dump::

  flutter test tool/calibration_dump_test.dart \\
    --dart-define=JOBS=debug_out/taskb-compare/jobs.json \\
    --dart-define=OUT=debug_out/taskb-compare/production.json

All homographies are photo -> face (rim = 1) in the photo's pixel
frame. Both sides read the photo without applying EXIF orientation;
``compare`` checks the recorded sizes and refuses mismatched rows.

Two measurements:

- error against ground truth (rows that carry ``photo_to_spot``): the
  worst ring radial error over radii 0.4, 0.6, 0.8, as the bootstrap
  reports it;
- disagreement between two estimates: the app's
  ``geometricDisagreement`` (worst radial-norm difference over rings
  0.4, 0.7, 1.0), which is rotation-invariant.
"""

from __future__ import annotations

import argparse
import json
import math
import sys
from pathlib import Path

import torch

sys.path.insert(0, ".")
from common.calibration_geometry import ring_radial_error  # noqa: E402
from tools.bootstrap_vet import (  # noqa: E402
    bootstrap,
    clean_fita_files,
    load,
)

REPO = Path(__file__).resolve().parents[2]
WORK = REPO / "debug_out" / "taskb-compare"
GT_RADII = (0.4, 0.6, 0.8)
TOLERANCE = 0.075
PACK_BASE = Path("data/generated/experiment-real-512")
TILTED_DEG = 50.0


def build_jobs(fita_stride: int, taps: bool) -> list[dict]:
    jobs: list[dict] = []
    src, clean = clean_fita_files()
    inventory = {
        row["file"]: row
        for row in json.loads(
            (REPO / "debug_out/fita-60cm-check/inventory.json").read_text()
        )
    }
    for name in clean[::fita_stride]:
        tilt = float(inventory[name]["tilt_proxy_deg"])
        jobs.append(
            {
                "id": f"fita/{name}",
                "path": str(src / name),
                "face": "metricFace60",
                "set": "fita-tilted" if tilt >= TILTED_DEG else "fita",
                "tilt_deg": tilt,
            }
        )
    samples = [
        json.loads(line)
        for line in (PACK_BASE / "samples.jsonl").read_text().splitlines()
    ]
    singles = [s for s in samples if s["face_type"] == "single"]
    for s in singles[::20][:12]:
        jobs.append(
            {
                "id": f"pack/{s['sample_id']}",
                "path": str((PACK_BASE / s["photo"]).resolve()),
                "face": "face40Single",
                "set": "pack",
                "photo_to_spot": s["photo_to_spot"],
            }
        )
    for pilot in ("longitudinal-real-pilot-v4", "longitudinal-real-pilot-v3"):
        folder = Path("data/generated") / pilot
        if not (folder / "samples.jsonl").exists():
            continue
        rows = [
            json.loads(line)
            for line in (folder / "samples.jsonl").read_text().splitlines()
        ]
        rows = [s for s in rows if s.get("face_type") == "single"][:6]
        for s in rows:
            job = {
                "id": f"pilot/{s['sample_id']}",
                "path": str((folder / s["photo"]).resolve()),
                "face": "face40Single",
                "set": "pilot",
            }
            if "photo_to_spot" in s:
                job["photo_to_spot"] = s["photo_to_spot"]
            jobs.append(job)
        break
    if taps:
        pack = REPO / "debug_out/annotation/taskb"
        items = json.loads((pack / "manifest.json").read_text())["items"]
        state = json.loads((pack / "annotations.json").read_text())["items"]
        for item in items:
            job = {
                "id": f"taps/{item['id']}",
                "path": item["path"],
                "face": "face40Single",
                "set": "taps",
            }
            entry = state.get(item["id"], {})
            if entry.get("status") == "ok" and len(entry.get("rim", [])) == 4:
                job["rim_taps"] = entry["rim"]
            jobs.append(job)
    return jobs


def gt_error(photo_to_spot, estimate: torch.Tensor) -> float:
    truth = torch.tensor(photo_to_spot, dtype=torch.float64)
    face_to_photo = torch.linalg.inv(truth)
    return max(
        float(ring_radial_error(face_to_photo, estimate, r).abs().max())
        for r in GT_RADII
    )


def rim_tap_error(taps, estimate: torch.Tensor) -> float:
    """Worst |norm - 1| of the user's rim taps mapped through the estimate."""
    pts = torch.tensor(taps, dtype=torch.float64)
    homogeneous = torch.cat([pts, torch.ones(len(pts), 1, dtype=torch.float64)], 1)
    mapped = (estimate @ homogeneous.T).T
    xy = mapped[:, :2] / mapped[:, 2:3]
    return float((xy.norm(dim=1) - 1.0).abs().max())


def disagreement(a: torch.Tensor, b: torch.Tensor, per_ring: int = 24) -> float:
    """The app's geometricDisagreement: b after a's inverse, radial only."""
    round_trip = b @ torch.linalg.inv(a)
    worst = 0.0
    for radius in (0.4, 0.7, 1.0):
        angle = torch.arange(per_ring, dtype=torch.float64) * (2 * math.pi / per_ring)
        pts = torch.stack(
            [
                radius * torch.cos(angle),
                radius * torch.sin(angle),
                torch.ones_like(angle),
            ]
        )
        mapped = round_trip @ pts
        xy = mapped[:2] / mapped[2]
        worst = max(worst, float((xy.norm(dim=0) - radius).abs().max()))
    return worst


def run_conic(jobs: list[dict]) -> dict[str, dict]:
    out: dict[str, dict] = {}
    for index, job in enumerate(jobs):
        arr = load(job["path"])
        outcome, err = bootstrap(arr)
        row: dict = {"height": int(arr.shape[0]), "width": int(arr.shape[1])}
        if outcome is None:
            row.update(status="no-solution", reason=str(err))
        else:
            estimate, _fitted, gates, accepted, _rect, _disp = outcome
            row.update(
                status="accept" if accepted else "reject",
                gates={k: float(v) for k, v in gates.items()},
                matrix=estimate.tolist(),
            )
        out[job["id"]] = row
        print(f"[{index + 1}/{len(jobs)}] {job['id']}: {row['status']}")
    return out


def _matrix(entry: dict | None) -> torch.Tensor | None:
    if not entry or not entry.get("matrix"):
        return None
    return torch.tensor(entry["matrix"], dtype=torch.float64).reshape(3, 3)


def compare(jobs: list[dict], production: list[dict], conic: dict) -> dict:
    by_id = {row["id"]: row for row in production}
    rows = []
    for job in jobs:
        prod = by_id.get(job["id"])
        con = conic.get(job["id"])
        row: dict = {"id": job["id"], "set": job["set"]}
        if prod is None or con is None or "error" in prod:
            row["skipped"] = "missing" if prod is None or con is None else prod["error"]
            rows.append(row)
            continue
        if (prod["width"], prod["height"]) != (con["width"], con["height"]):
            row["skipped"] = "frame mismatch"
            rows.append(row)
            continue
        winner = prod.get("winner")
        winner_h = _matrix(winner)
        conic_h = _matrix(con)
        row["prod_stage"] = winner["stage"] if winner else None
        row["prod_accepted"] = bool(winner and winner["accepted"])
        row["prod_verdict"] = winner["verdict"] if winner else None
        row["conic_status"] = con["status"]
        row["conic_gates"] = con.get("gates")
        if winner_h is not None and conic_h is not None:
            row["disagreement"] = disagreement(winner_h, conic_h)
        if "photo_to_spot" in job:
            if winner_h is not None:
                row["prod_gt_error"] = gt_error(job["photo_to_spot"], winner_h)
            if conic_h is not None:
                row["conic_gt_error"] = gt_error(job["photo_to_spot"], conic_h)
            row["candidate_gt_error"] = {
                c["stage"]: gt_error(job["photo_to_spot"], _matrix(c))
                for c in prod["candidates"]
                if _matrix(c) is not None
            }
        if "rim_taps" in job:
            if winner_h is not None:
                row["prod_rim_tap_error"] = rim_tap_error(job["rim_taps"], winner_h)
            if conic_h is not None:
                row["conic_rim_tap_error"] = rim_tap_error(job["rim_taps"], conic_h)
        rows.append(row)
    return {"rows": rows, "summary": summarize(rows)}


def summarize(rows: list[dict]) -> dict:
    summary: dict = {}
    for name in sorted({r["set"] for r in rows}):
        group = [r for r in rows if r["set"] == name and "skipped" not in r]
        both = [r for r in group if "disagreement" in r]
        conic_ok = [r for r in group if r["conic_status"] == "accept"]
        prod_ok = [r for r in group if r["prod_accepted"]]
        entry = {
            "n": len(group),
            "skipped": sum(1 for r in rows if r["set"] == name and "skipped" in r),
            "production_accepted": len(prod_ok),
            "conic_accepted": len(conic_ok),
            "both_accepted": sum(1 for r in prod_ok if r["conic_status"] == "accept"),
            "disagree_over_tolerance_among_both_accepted": sum(
                1
                for r in prod_ok
                if r["conic_status"] == "accept"
                and r.get("disagreement", 0) > TOLERANCE
            ),
            "prod_pass_conic_accept_disagree": sum(
                1
                for r in prod_ok
                if r["prod_verdict"] == "pass"
                and r["conic_status"] == "accept"
                and r.get("disagreement", 0) > TOLERANCE
            ),
            "conic_only": sum(1 for r in conic_ok if not r["prod_accepted"]),
            "production_only": sum(1 for r in prod_ok if r["conic_status"] != "accept"),
        }
        stages: dict[str, int] = {}
        verdicts: dict[str, int] = {}
        for r in group:
            stages[str(r["prod_stage"])] = stages.get(str(r["prod_stage"]), 0) + 1
            verdicts[str(r["prod_verdict"])] = (
                verdicts.get(str(r["prod_verdict"]), 0) + 1
            )
        entry["winner_stage"] = stages
        entry["winner_verdict"] = verdicts
        both_accepted = [
            r
            for r in group
            if r["prod_accepted"]
            and r["conic_status"] == "accept"
            and "disagreement" in r
        ]
        if both_accepted:
            values = sorted(r["disagreement"] for r in both_accepted)
            entry["disagreement_both_accepted"] = {
                "n": len(values),
                "median": values[len(values) // 2],
                "max": values[-1],
            }
        taps = [r for r in group if "prod_rim_tap_error" in r]
        if taps:
            values = sorted(r["prod_rim_tap_error"] for r in taps)
            entry["prod_rim_tap_error"] = {
                "n": len(values),
                "median": values[len(values) // 2],
                "max": values[-1],
            }
        if both:
            values = sorted(r["disagreement"] for r in both)
            entry["disagreement_median"] = values[len(values) // 2]
            entry["disagreement_max"] = values[-1]
        scored = [r for r in group if "prod_gt_error" in r or "conic_gt_error" in r]
        if scored:
            for key in ("prod_gt_error", "conic_gt_error"):
                values = sorted(r[key] for r in scored if key in r)
                if values:
                    entry[f"{key}_median"] = values[len(values) // 2]
                    entry[f"{key}_max"] = values[-1]
                    entry[f"{key}_n"] = len(values)
        summary[name] = entry
    return summary


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("stage", choices=["jobs", "conic", "compare"])
    parser.add_argument("--fita-stride", type=int, default=5)
    parser.add_argument("--taps", action="store_true")
    args = parser.parse_args()
    WORK.mkdir(parents=True, exist_ok=True)
    if args.stage == "jobs":
        jobs = build_jobs(args.fita_stride, args.taps)
        (WORK / "jobs.json").write_text(json.dumps(jobs, indent=1))
        counts = {
            s: sum(1 for j in jobs if j["set"] == s) for s in {j["set"] for j in jobs}
        }
        print(f"{len(jobs)} jobs: {counts}")
    elif args.stage == "conic":
        jobs = json.loads((WORK / "jobs.json").read_text())
        (WORK / "conic.json").write_text(json.dumps(run_conic(jobs)))
    else:
        jobs = json.loads((WORK / "jobs.json").read_text())
        production = json.loads((WORK / "production.json").read_text())["rows"]
        conic = json.loads((WORK / "conic.json").read_text())
        result = compare(jobs, production, conic)
        (WORK / "comparison.json").write_text(json.dumps(result, indent=1))
        print(json.dumps(result["summary"], indent=1))


if __name__ == "__main__":
    main()
