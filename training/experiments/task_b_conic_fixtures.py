"""Golden fixtures for the Dart port of the two-conic bootstrap.

Runs the Python bootstrap (the existing ``tools.bootstrap_vet`` gates, fed
by the learned ring-edge evidence) over the comparison photo set and
records, per photo, the inputs and outputs of each stage so the Dart
geometry can be tested without the network:

* ``center``: the ink centre the evidence returned,
* ``rings``: the ring points per printed boundary, photo pixels,
* ``estimate``: the photo-to-face matrix, ``gates`` and ``accepted``,
* ``route``: ``pair`` (two-conic rectification) or ``joint`` (sparse fallback),
* ``displacements``: the layout check's per-ray (displacement, boundary).

Usage (from training/):
  uv run python -m experiments.task_b_conic_fixtures dump
  uv run python -m experiments.task_b_conic_fixtures pick
"""

from __future__ import annotations

import argparse
import json
import time
from pathlib import Path

import torch

import tools.bootstrap_vet as bv
from experiments.task_b_ring_edge_head import Evidence, load_net
from tools.bootstrap_vet import (
    MAX_INNER_P95,
    MAX_LAYOUT_MEDIAN,
    conic_gate_limits,
)

REPO = Path(__file__).resolve().parents[2]
JOBS = REPO / "debug_out" / "taskb-compare" / "jobs.json"
OUT = REPO / "debug_out" / "task-b-conic-fixtures"
GOLDEN = REPO / "test" / "recognition" / "fixtures" / "conic_bootstrap_golden.json"
THRESHOLD = 0.5


def _pair(key: tuple[str, str]) -> str:
    return "-".join(key)


class Recorder(Evidence):
    """Evidence that remembers the photo-pass centre and ring points."""

    def __init__(self, *args, **kwargs) -> None:
        super().__init__(*args, **kwargs)
        self.center = None
        self.rings = None

    def ink_center(self, arr):
        self.center = super().ink_center(arr)
        self.rings = None
        return self.center

    def ring_points(self, arr, center, n_rays=48):
        out = super().ring_points(arr, center, n_rays)
        if self.rings is None and arr is self.photo:
            self.rings = out
        return out


def record(job: dict, evidence: Recorder) -> dict:
    arr = bv.load(job["path"])
    saved = bv.ink_center, bv.ring_points
    bv.ink_center, bv.ring_points = evidence.ink_center, evidence.ring_points
    started = time.time()
    try:
        outcome, error = bv.bootstrap(arr)
    except Exception as exc:  # a fit that blows up counts as a reject
        outcome, error = None, f"exception {type(exc).__name__}"
    finally:
        bv.ink_center, bv.ring_points = saved
    row: dict = {
        "id": job["id"],
        "set": job["set"],
        "width": int(arr.shape[1]),
        "height": int(arr.shape[0]),
        "seconds": time.time() - started,
        "center": None if evidence.center is None else list(evidence.center),
        "rings": {}
        if evidence.rings is None
        else {
            _pair(k): [list(map(float, p)) for p in v]
            for k, v in evidence.rings.items()
        },
    }
    if outcome is None:
        row["error"] = str(error)
        return row
    estimate, fitted, gates, accepted, _, disp = outcome
    row["route"] = (
        "joint" if any(v[2].conic is None for v in fitted.values()) else "pair"
    )
    row["accepted"] = bool(accepted)
    row["gates"] = {k: float(v) for k, v in gates.items()}
    row["estimate"] = [float(v) for v in estimate.reshape(-1)]
    row["displacements"] = [[float(d), _pair(p)] for d, p in disp]
    return row


def dump() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    torch.set_num_threads(4)
    jobs = json.loads(JOBS.read_text())
    net, _ = load_net(torch.device("cpu"))
    evidence = Recorder(net, torch.device("cpu"), THRESHOLD)
    rows = []
    for index, job in enumerate(jobs):
        rows.append(record(job, evidence))
        if index % 20 == 0:
            print(index, len(jobs), rows[-1]["id"], flush=True)
    (OUT / "all.json").write_text(json.dumps(rows))
    done = [r for r in rows if "estimate" in r]
    print(
        "photos",
        len(rows),
        "with result",
        len(done),
        "accepted",
        sum(r["accepted"] for r in done),
        "joint route",
        sum(r["route"] == "joint" for r in done),
    )


def gate_margin(row: dict) -> float:
    """Smallest relative distance of any gate from its decision limit.

    The Dart port draws RANSAC candidates from a different generator
    than torch, so a row sitting on a limit can land on the other side
    there even though the geometry agrees. Golden rows stay away from
    the boundary; the parity harness covers the real near-limit rows.
    """
    gates = row["gates"]
    inc_limit, stability_limit = conic_gate_limits(int(gates["n_rings"]))
    limits = {
        "inc_p95": inc_limit,
        "stability": stability_limit,
        "layout_median": MAX_LAYOUT_MEDIAN,
        "inner_p95": MAX_INNER_P95,
    }
    return min(
        abs(gates[name] - limit) / limit for name, limit in limits.items()
    )


def pick() -> None:
    rows = json.loads((OUT / "all.json").read_text())
    done = [r for r in rows if "estimate" in r]
    chosen: list[dict] = []
    margin = 0.15

    def take(predicate, count: int) -> None:
        for minimum in (margin, 0.0):
            for row in done:
                if count <= 0:
                    break
                if (
                    predicate(row)
                    and row not in chosen
                    and gate_margin(row) >= minimum
                ):
                    chosen.append(row)
                    count -= 1

    take(lambda r: r["route"] == "pair" and r["accepted"], 4)
    take(lambda r: r["route"] == "pair" and not r["accepted"], 2)
    take(lambda r: r["route"] == "joint" and r["accepted"], 1)
    take(lambda r: r["route"] == "joint" and not r["accepted"], 1)
    take(lambda r: r["set"] == "taps", 1)

    def trim(row: dict) -> dict:
        slim = dict(row)
        slim["rings"] = {
            k: [[round(x, 3), round(y, 3)] for x, y in v]
            for k, v in row["rings"].items()
        }
        slim["displacements"] = [[round(d, 5), p] for d, p in row["displacements"]]
        slim.pop("seconds", None)
        return slim

    GOLDEN.parent.mkdir(parents=True, exist_ok=True)
    GOLDEN.write_text(json.dumps([trim(r) for r in chosen]))
    print("wrote", GOLDEN, len(chosen), "photos", GOLDEN.stat().st_size, "bytes")
    for row in chosen:
        print(row["id"], row["route"], row["accepted"], list(row["rings"]))


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("command", choices=("dump", "pick"))
    args = parser.parse_args()
    {"dump": dump, "pick": pick}[args.command]()


if __name__ == "__main__":
    main()
