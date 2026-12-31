"""Export labelled annotator items as a Dart harness pack.

The own-photo packs are labelled on a padded view of each spot (the
rectifier sees ``pad_scale`` times the face radius) while the engine
works on its own frame, where the rim touches the border. This maps the
saved hole centers back to the engine frame and writes the pack
``tool/hybrid_eval_test.dart`` reads: engine-frame PNGs plus a manifest
of ``holes_px``.

Holes the engine frame cannot show (outside the image) are dropped and
counted; ``inside_rim`` counts those within the rim circle.

Usage (from ``training/``)::

    uv run python -m tools.annotation_dart_pack \
        ../debug_out/annotation/own-photos/manifest.json \
        --out ../debug_out/annotation/own-photos/dart-pack
"""

from __future__ import annotations

import argparse
import json
import math
import shutil
from pathlib import Path


def pad_to_engine(
    value: float, pad_size: int, pad_scale: float, engine_size: int
) -> float:
    """One axis of a padded-view pixel in the engine frame's pixels.

    ``norm = 2 * pad_px / (pad_size - 1) - 1`` is the face coordinate
    over ``pad_scale``; the engine frame spans exactly one face radius.
    """
    norm = 2 * value / (pad_size - 1) - 1
    return (norm * pad_scale + 1) / 2 * (engine_size - 1)


def export(manifest_path: Path, out: Path) -> dict[str, int]:
    manifest = json.loads(manifest_path.read_text())
    annotations = json.loads((manifest_path.parent / "annotations.json").read_text())[
        "items"
    ]
    out.mkdir(parents=True, exist_ok=True)
    items: list[dict[str, object]] = []
    counts = {"spots": 0, "holes": 0, "outside_image": 0, "inside_rim": 0}
    for item in manifest["items"]:
        annotation = annotations.get(item["id"], {})
        if annotation.get("status") != "ok":
            continue
        size = int(item["engine_size"])
        half = (size - 1) / 2
        holes: list[list[float]] = []
        for _spot, x, y in annotation.get("holes", []):
            args = (item["width"], item["pad_scale"], size)
            ex, ey = pad_to_engine(x, *args), pad_to_engine(y, *args)
            if not (0 <= ex <= size - 1 and 0 <= ey <= size - 1):
                counts["outside_image"] += 1
                continue
            holes.append([ex, ey])
            if math.hypot(ex - half, ey - half) <= half:
                counts["inside_rim"] += 1
        image = f"{item['id']}.png"
        shutil.copyfile(item["engine_path"], out / image)
        items.append(
            {
                "id": item["id"],
                "group": item["source_id"],
                "spot_index": item["spot"],
                "face_type": item["layout"],
                "image": image,
                "width": size,
                "height": size,
                "holes_px": holes,
            }
        )
        counts["spots"] += 1
        counts["holes"] += len(holes)
    (out / "manifest.json").write_text(
        json.dumps({"version": 1, "items": items}, indent=1)
    )
    return counts


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("manifest", type=Path)
    parser.add_argument("--out", type=Path, required=True)
    args = parser.parse_args()
    print(export(args.manifest, args.out))


if __name__ == "__main__":
    main()
