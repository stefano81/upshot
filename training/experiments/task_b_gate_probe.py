"""Do the conic gates reject anything? Probe them on non-FITA photos.

Every FITA photo the conic produced a matrix for was accurate to within
0.45 ring, gate-accepted or not, so those gates have never been seen to
catch a bad estimate. This runs the learned-edge conic on the user's own
phone photos and a few images that are not a single colour face (3-spot
sheets, two faces, web images), then reports which pass the gates the app
uses (``inc_p95``/``stability`` 0.03/0.04 with at least three
contributing rings, 0.015/0.02 for thinner fits, ``layout_median``
0.015, ``inner_p95`` 0.03).

Each photo is one of: no estimate, rejected, accepted. The gates are
worth keeping only if rejected/no-estimate photos are the ones without a
usable face. Accepted photos get rim and red-ring taps (cardinal) to check
the estimate, and rejected ones are listed with an overlay to eyeball.

Usage (from training/):
  uv run python -m experiments.task_b_gate_probe run
  uv run python -m tools.annotate ../debug_out/annotation/probe-rim/manifest.json
  uv run python -m tools.annotate ../debug_out/annotation/probe-r04/manifest.json
  uv run python -m experiments.task_b_gate_probe score
"""

from __future__ import annotations

import argparse
import json
import sys
from pathlib import Path

import torch

sys.path.insert(0, ".")
from experiments.task_b_adjudicate import tap_error  # noqa: E402
from experiments.task_b_ring_edge_head import (  # noqa: E402
    Evidence,
    contact_sheet,
    load_net,
    overlay_image,
    pick_device,
    run_variant,
    summarize,
)
from tools import bootstrap_vet as bv  # noqa: E402
from tools.annotation_pack import _item, write_pack  # noqa: E402

REPO = Path(__file__).resolve().parents[2]
PHOTOS = REPO / "debug_photos"
OUT = REPO / "debug_out" / "task-b-gate-probe"
RIM_PACK = REPO / "debug_out" / "annotation" / "probe-rim"
INNER_PACK = REPO / "debug_out" / "annotation" / "probe-r04"
# The limits the app uses (conic_bootstrap.dart). Incidence and
# stability depend on how many rings actually support the fit.
GATE_NAMES = ("inc_p95", "stability", "layout_median", "inner_p95")
FIXED_LIMITS = {
    "layout_median": bv.MAX_LAYOUT_MEDIAN,
    "inner_p95": bv.MAX_INNER_P95,
}


def limits_for(gates: dict[str, float]) -> dict[str, float]:
    inc_limit, stability_limit = bv.conic_gate_limits(
        int(gates.get("n_rings", 0))
    )
    return {
        "inc_p95": inc_limit,
        "stability": stability_limit,
        **FIXED_LIMITS,
    }
# Not single colour faces: expected to be rejected or to have no estimate.
OTHER = (
    "3spot-triagular-2.webp",
    "3spot-triangular-1.jpeg",
    "3spot-triangular-3.webp",
    "3spot-triangular-flipped.jpeg",
    "mixed-two targets.jpeg",
    "im-gunna-frame-this-target-40cm-at-18m-v0-md6h8urnmszb1.webp",
    "kgqxmthmpylh1.webp",
    "p-81140-201537040-145686767624612-2966569430756554819-n1659692737_16596936077538.jpg",
    "p-81140-244746835-223368266523128-9061855035550858242-n1659692746_16596936101062.jpg",
)
NOTES = {
    "probe-rim": "GATE PROBE, STEP 1, RIM: four points on the outermost PRINTED "
    "circle, the outer edge of the white scoring ring (NOT the paper edge), "
    "top, right, bottom, left. If several faces show, tap the largest whole "
    "one. If there is no usable face, set the status to skip.",
    "probe-r04": "GATE PROBE, STEP 2, RED RING: four points where the RED band "
    "meets the BLUE band, well inside the face (NOT the rim), top, right, "
    "bottom, left. Same face as step 1. If it cannot be told apart, set the "
    "status to skip.",
}


def photo_paths() -> list[Path]:
    own = sorted((PHOTOS / "Photos-1-001 (1)").glob("PXL_*.jpg"))
    own += sorted(PHOTOS.glob("PXL_*.jpg"))
    own += sorted((PHOTOS / "ifaa").glob("PXL_*.jpg"))
    return own + [PHOTOS / name for name in OTHER if (PHOTOS / name).exists()]


def photo_id(path: Path) -> str:
    return path.relative_to(PHOTOS).as_posix()


def within_limits(gates: dict[str, float]) -> bool:
    return all(
        gates[name] <= limit for name, limit in limits_for(gates).items()
    )


def run() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    device = pick_device("cpu")
    net, thr = load_net(device)
    evidence = Evidence(net, device, thr)
    records: dict[str, dict] = {}
    overlays = []
    for path in photo_paths():
        arr = bv.load(path)
        result = run_variant(arr, evidence)
        record = summarize(result)
        record["height"], record["width"] = int(arr.shape[0]), int(arr.shape[1])
        if "gates" in record:
            record["status"] = "accept" if within_limits(record["gates"]) else "reject"
        else:
            record["status"] = "no-estimate"
        records[photo_id(path)] = record
        gates = record.get("gates", {})
        print(
            f"{record['status']:12} {photo_id(path)[:58]:58} "
            + " ".join(f"{k}={gates[k]:.4f}" for k in GATE_NAMES if k in gates),
            flush=True,
        )
        evidence.photo = arr
        evidence.prob, evidence.scale = evidence.predict(arr, evidence.long_side)
        dest = OUT / f"overlay_{len(overlays):02d}.png"
        overlay_image(arr, evidence, result).save(dest)
        overlays.append(dest)
    (OUT / "probe.json").write_text(json.dumps(records, indent=1))
    for n in range(0, len(overlays), 8):
        contact_sheet(overlays[n : n + 8], OUT / f"sheet_{n // 8}.jpg")
    counts = {
        status: sum(r["status"] == status for r in records.values())
        for status in ("accept", "reject", "no-estimate")
    }
    print(counts, "of", len(records))
    accepted = [name for name, r in records.items() if r["status"] == "accept"]
    for key, folder in (("probe-rim", RIM_PACK), ("probe-r04", INNER_PACK)):
        items = []
        for name in accepted:
            item = _item(
                f"{name}-{key}",
                PHOTOS / name,
                face_type="single",
                source_id=name,
                spot=0,
            )
            item["initial"]["note"] = NOTES[key]
            items.append(item)
        if items:
            print(
                "wrote",
                write_pack({"version": 1, "kind": "rim-eval", "items": items}, folder),
            )


def score() -> None:
    records = json.loads((OUT / "probe.json").read_text())
    states = {
        key: json.loads((folder / "annotations.json").read_text())["items"]
        for key, folder in (("probe-rim", RIM_PACK), ("probe-r04", INNER_PACK))
        if (folder / "annotations.json").exists()
    }
    print(f"{'photo':58} {'ring':9} conic error (mean / worst, rings)")
    worst = 0.0
    for name, record in records.items():
        if record["status"] != "accept":
            continue
        matrix = torch.tensor(record["matrix"], dtype=torch.float64).reshape(3, 3)
        for key, radius in (("probe-rim", 1.0), ("probe-r04", 0.4)):
            entry = states.get(key, {}).get(f"{name}-{key}", {})
            taps = entry.get("rim", [])
            if entry.get("status") != "ok" or len(taps) != 4:
                print(f"{name[:58]:58} {key:9} not annotated or skipped")
                continue
            errors = tap_error(taps, matrix, radius)
            worst = max(worst, max(errors))
            print(f"{name[:58]:58} {key:9} {sum(errors) / 4:5.2f} / {max(errors):5.2f}")
    print(f"worst tap over accepted photos: {worst:.2f} rings")


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("command", choices=("run", "score"))
    args = parser.parse_args()
    {"run": run, "score": score}[args.command]()


if __name__ == "__main__":
    main()
