"""Build local annotation packs from the private calibration artifacts.

Three packs are supported:

- ``bases``: every real base used by ``--base real`` (single faces and
  per-spot sheet rectifications), for clean/reject review and ghost-hole
  marking.
- ``eval``: source-disjoint real rectified images with the existing
  high-precision proxy centers pre-loaded, plus the denser proxy as
  suggestions. Sources used as real bases are excluded.
- ``taskb``: original photos with face-sweep rim keypoints pre-loaded
  in photo-frame top/right/bottom/left order for Task B alignment.

The manifests contain absolute local paths and are written under
``debug_out/``; they are never committed.
"""

from __future__ import annotations

import argparse
import json
import random
from pathlib import Path

from PIL import Image

from data.external import _source_name
from data.real_bases import discover_real_bases
from tools.photo_disjoint import enrich_item

REPO = Path(__file__).resolve().parents[2]
DEFAULT_DEBUG_ROOT = REPO / "debug_out"


def source_id_for(path: str | Path) -> str:
    """The physical source behind a rectified artifact.

    ``.../sheet/spot0/02_rectified.png`` belongs to ``sheet``; a plain
    ``.../photo/02_rectified.png`` belongs to ``photo``.
    """
    parent = Path(path).parent
    return parent.parent.name if parent.name.startswith("spot") else parent.name


def _size(path: Path) -> tuple[int, int]:
    with Image.open(path) as image:
        return image.width, image.height


def _item(
    item_id: str,
    path: Path,
    *,
    face_type: str,
    source_id: str,
    spot: int,
    holes: list[list[float]] | None = None,
    suggestions: list[list[float]] | None = None,
    photo_path: Path | None = None,
) -> dict[str, object]:
    width, height = _size(path)
    item = {
        "id": item_id,
        "path": str(path),
        "face_type": face_type,
        "source_id": source_id,
        "spot": spot,
        "width": width,
        "height": height,
        "initial": {
            "status": "unreviewed",
            "holes": holes or [],
            "damage": [],
            "note": "",
        },
        "suggestions": suggestions or [],
    }
    if photo_path is not None:
        item["photo_path"] = str(photo_path)
    return enrich_item(item)


def build_base_manifest(debug_root: Path) -> dict[str, object]:
    library = discover_real_bases(debug_root)
    items = []
    for index, path in enumerate(library.single):
        items.append(
            _item(
                f"base-single-{index:03d}",
                path,
                face_type="single",
                source_id=source_id_for(path),
                spot=0,
            )
        )
    for index, paths in enumerate(library.sheets):
        for spot, path in enumerate(paths):
            items.append(
                _item(
                    f"base-sheet-{index:03d}-spot{spot}",
                    path,
                    face_type="spot",
                    source_id=source_id_for(path),
                    spot=spot,
                )
            )
    for index, path in enumerate(library.spots):
        spot = 0
        for part in path.parts:
            if part.startswith("spot") and part[4:].isdigit():
                spot = int(part[4:])
        items.append(
            _item(
                f"base-spot-{index:03d}",
                path,
                face_type="spot",
                source_id=source_id_for(path),
                spot=spot,
            )
        )
    return {
        "version": 1,
        "kind": "base-audit",
        "items": items,
        "counts": library.counts(),
    }


def build_eval_manifest(debug_root: Path) -> dict[str, object]:
    """Source-disjoint real images with proxy centers pre-loaded."""
    library = discover_real_bases(debug_root)
    base_sources = {source_id_for(path) for path in library.single}
    base_sources.update(
        source_id_for(paths[0]) for paths in library.sheets
    )

    dense = {
        row["canonical"]: row
        for row in json.loads(
            (debug_root / "taska-real-eval" / "manifest.json").read_text()
        )
    }
    precise = json.loads(
        (debug_root / "taska3-real-eval" / "manifest.json").read_text()
    )

    items = []
    for row in precise:
        canonical = row["canonical"]
        source_id = source_id_for(canonical)
        if source_id in base_sources:
            continue
        path = debug_root / canonical
        if not path.is_file():
            continue
        spot = 0
        for part in Path(canonical).parts:
            if part.startswith("spot") and part[4:].isdigit():
                spot = int(part[4:])
        holes = [
            [spot, float(x), float(y)] for x, y in row.get("positions", [])
        ]
        suggestions = [
            [spot, float(x), float(y)]
            for x, y in dense.get(canonical, {}).get("positions", [])
        ]
        items.append(
            _item(
                f"eval-{len(items):03d}",
                path,
                face_type="spot" if "spot" in Path(canonical).parts else "single",
                source_id=source_id,
                spot=spot,
                holes=holes,
                suggestions=suggestions,
            )
        )
    return {"version": 1, "kind": "hole-eval", "items": items}


def _remap_annotations(
    manifest: dict[str, object], out_dir: Path
) -> dict[str, object] | None:
    """Carry saved annotations across a manifest rebuild by image path."""
    manifest_path = out_dir / "manifest.json"
    annotations_path = out_dir / "annotations.json"
    if not manifest_path.exists() or not annotations_path.exists():
        return None
    old_manifest = json.loads(manifest_path.read_text())
    old_state = json.loads(annotations_path.read_text())
    old_paths = {
        item["id"]: item["path"] for item in old_manifest.get("items", [])
    }
    by_path = {
        old_paths[item_id]: annotation
        for item_id, annotation in old_state.get("items", {}).items()
        if item_id in old_paths
    }
    return {
        "version": 1,
        "kind": manifest["kind"],
        "items": {
            item["id"]: by_path[item["path"]]
            for item in manifest["items"]
            if item["path"] in by_path
        },
    }


def _photo_frame_rim(points) -> list[list[float]]:
    """Order four rim points as top, right, bottom, left in the photo.

    Calibration artifacts can carry the points in a rotated or reflected
    order; Task B's label convention is the photo-frame extremes.
    """
    pts = [(float(x), float(y)) for x, y in points]
    top = min(pts, key=lambda point: point[1])
    right = max(pts, key=lambda point: point[0])
    bottom = max(pts, key=lambda point: point[1])
    left = min(pts, key=lambda point: point[0])
    return [list(top), list(right), list(bottom), list(left)]


def build_images_manifest(
    paths: list[Path], *, kind: str = "image-annotation"
) -> dict[str, object]:
    """A pack from arbitrary local images, classified while annotating.

    New photos have no calibration pre-load. The annotator lets the
    user mark each image as single, vertical 3-spot, or triangular
    3-spot and records rim/hole/damage geometry per spot.
    """
    images = []
    for path in paths:
        if path.is_dir():
            images.extend(
                sorted(
                    candidate
                    for candidate in path.rglob("*")
                    if candidate.suffix.lower()
                    in {".jpg", ".jpeg", ".png", ".webp"}
                )
            )
        elif path.is_file():
            images.append(path)
    items = []
    for path in images:
        item = _item(
            f"image-{len(items):03d}",
            path,
            face_type=(
                "ifaa5-spot"
                if "ifaa" in (part.lower() for part in path.parts)
                else "single"
            ),
            source_id=source_id_for(path),
            spot=0,
            photo_path=path,
        )
        item["initial"] = {
            "status": "unreviewed",
            "holes": [],
            "damage": [],
            "rim": [],
            "note": "",
        }
        items.append(item)
    return {"version": 1, "kind": kind, "items": items}


def build_taskb_manifest(
    debug_root: Path, *, limit: int = 60, split: str = "test"
) -> dict[str, object]:
    """Original photos with pre-loaded rim keypoints for Task B.

    Uses the local face-sweep calibrations as a starting point. Sources
    are deduplicated, base-photo sources are excluded, and — when the
    all-data split manifest is present — only the requested split's
    sources are used. One image per source, deterministic order.
    """
    photos_root = debug_root.parent / "debug_photos"
    sweep_path = debug_root / "face-sweep" / "results.jsonl"
    rows = [
        json.loads(line) for line in sweep_path.read_text().splitlines()
    ]
    split_path = debug_root / "all-data-trained" / "split-manifest.json"
    split_of = {}
    if split_path.is_file():
        split_of = json.loads(split_path.read_text()).get("split_of", {})

    library = discover_real_bases(debug_root)
    base_sources = {source_id_for(path) for path in library.single}
    base_sources.update(source_id_for(path) for path in library.spots)
    base_sources.update(
        source_id_for(paths[0]) for paths in library.sheets
    )

    eligible = []
    for row in rows:
        if not row.get("keypoints"):
            continue
        selection = row.get("selection") or {}
        if selection.get("candidate_count") != 1:
            continue
        relative = row["path"]
        path = photos_root / relative
        if not path.is_file():
            continue
        if "3spot" in relative or "mixed-two" in relative:
            continue
        if ".coco/" in relative:
            source = _source_name(Path(relative).name)
        else:
            source = source_id_for(relative)
            if source in base_sources:
                continue
        if split_of and source in split_of and split_of[source] != split:
            continue
        eligible.append((source, relative, path, row))

    random.Random(20261227).shuffle(eligible)
    items = []
    seen = set()
    for source, relative, path, row in eligible:
        if source in seen:
            continue
        seen.add(source)
        with Image.open(path) as image:
            width, height = image.width, image.height
        processed_w = row.get("processed_width") or width
        processed_h = row.get("processed_height") or height
        rim = [
            [x * width / processed_w, y * height / processed_h]
            for x, y in _photo_frame_rim(row["keypoints"])
        ]
        item = _item(
            f"rim-{len(items):03d}",
            path,
            face_type="single",
            source_id=source,
            spot=0,
            holes=[],
            suggestions=[],
            photo_path=path,
        )
        item["initial"] = {
            "status": "unreviewed",
            "holes": [],
            "damage": [],
            "rim": rim,
            "note": "",
        }
        items.append(item)
        if len(items) >= limit:
            break
    return {"version": 1, "kind": "rim-eval", "items": items}


def write_pack(manifest: dict[str, object], out_dir: Path) -> Path:
    out_dir.mkdir(parents=True, exist_ok=True)
    remapped = _remap_annotations(manifest, out_dir)
    path = out_dir / "manifest.json"
    path.write_text(json.dumps(manifest, indent=2) + "\n")
    annotations = out_dir / "annotations.json"
    if remapped is not None:
        annotations.write_text(json.dumps(remapped, indent=2) + "\n")
    elif not annotations.exists():
        annotations.write_text(
            json.dumps(
                {"version": 1, "kind": manifest["kind"], "items": {}},
                indent=2,
            )
            + "\n"
        )
    return path


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument(
        "pack", choices=("bases", "eval", "taskb", "images")
    )
    parser.add_argument("--debug-root", type=Path, default=DEFAULT_DEBUG_ROOT)
    parser.add_argument("--out", type=Path, required=True)
    parser.add_argument("paths", nargs="*")
    args = parser.parse_args()

    if args.pack == "bases":
        manifest = build_base_manifest(args.debug_root)
    elif args.pack == "eval":
        manifest = build_eval_manifest(args.debug_root)
    elif args.pack == "taskb":
        manifest = build_taskb_manifest(args.debug_root)
    else:
        if not args.paths:
            parser.error("images requires at least one path")
        manifest = build_images_manifest([Path(path) for path in args.paths])
    path = write_pack(manifest, args.out)
    print(f"wrote {len(manifest['items'])} items -> {path}")


if __name__ == "__main__":
    main()