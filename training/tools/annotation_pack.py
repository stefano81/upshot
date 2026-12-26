"""Build local annotation packs from the private calibration artifacts.

Two packs are supported:

- ``bases``: every real base used by ``--base real`` (single faces and
  per-spot sheet rectifications), for clean/reject review and ghost-hole
  marking.
- ``eval``: source-disjoint real rectified images with the existing
  high-precision proxy centers pre-loaded, plus the denser proxy as
  suggestions. Sources used as real bases are excluded.

The manifests contain absolute local paths and are written under
``debug_out/``; they are never committed.
"""

from __future__ import annotations

import argparse
import json
from pathlib import Path

from PIL import Image

from data.real_bases import discover_real_bases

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
) -> dict[str, object]:
    width, height = _size(path)
    return {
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


def write_pack(manifest: dict[str, object], out_dir: Path) -> Path:
    out_dir.mkdir(parents=True, exist_ok=True)
    path = out_dir / "manifest.json"
    path.write_text(json.dumps(manifest, indent=2) + "\n")
    annotations = out_dir / "annotations.json"
    if not annotations.exists():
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
    parser.add_argument("pack", choices=("bases", "eval"))
    parser.add_argument("--debug-root", type=Path, default=DEFAULT_DEBUG_ROOT)
    parser.add_argument("--out", type=Path, required=True)
    args = parser.parse_args()

    manifest = (
        build_base_manifest(args.debug_root)
        if args.pack == "bases"
        else build_eval_manifest(args.debug_root)
    )
    path = write_pack(manifest, args.out)
    print(f"wrote {len(manifest['items'])} items -> {path}")


if __name__ == "__main__":
    main()