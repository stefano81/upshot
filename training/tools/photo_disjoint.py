"""Check and enforce photo-disjoint train/eval packs.

``source_id`` names alone do not keep a split honest: one physical photo
reaches the packs under several ids (``-baseleft``, ``-spot2``, a sheet
and its derived spots). This resolves the original photograph each item
was rectified from (the ``01_photo.png`` the rectifier wrote next to the
item's rectified image, or one directory up for per-spot output) and
compares content hashes.

It catches the same file under different ids, not a re-encoded or
re-cropped copy: a different byte stream hashes differently.

Usage (from training/):
  uv run python -m tools.photo_disjoint BASES_MANIFEST EVAL_MANIFEST
  uv run python -m tools.photo_disjoint BASES_MANIFEST EVAL_MANIFEST \
      --out ../debug_out/annotation/eval-a4-photo-disjoint \
      --dart-pack ../debug_out/annotation/eval-a4/dart-pack-complete \
      --dart-pack ../debug_out/annotation/eval-a4/dart-pack-all

Without ``--out`` the command only checks and exits non-zero on overlap.
With ``--out`` it writes a pack containing only eval items whose original
photo is absent from the bases, preserving their annotations. Repeated
``--dart-pack`` directories are subset to the same item ids and their
bootstrap ``group`` is set to the original-photo id.
"""

from __future__ import annotations

import argparse
import hashlib
import json
import shutil
import sys
from pathlib import Path

PHOTO_NAME = "01_photo.png"
RECTIFIED_NAME = "02_rectified.png"


def source_photo_path(item: dict) -> Path | None:
    """The original photo behind an item, when it can be resolved.

    Manifests written by ``annotation_pack`` and the own-photo exporter
    carry ``photo_path`` explicitly. Older rectified manifests are
    resolved through the rectifier's ``01_photo.png`` sidecar. An
    arbitrary image is *not* assumed to be its own source: that would
    silently make a generated spot image look like a distinct photo.
    """
    explicit = item.get("photo_path")
    if explicit:
        path = Path(explicit)
        if not path.is_absolute():
            path = Path(item.get("path", ".")).parent / path
        return path if path.is_file() else None
    item_path = item.get("path")
    if not item_path:
        return None
    path = Path(item_path)
    if path.name == PHOTO_NAME:
        return path if path.is_file() else None
    for candidate in (path.parent, path.parent.parent):
        photo = candidate / PHOTO_NAME
        if photo.is_file():
            return photo
    return None


def _sha256(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


def photo_hash(item: dict) -> str | None:
    """The content hash of the item's original photo, if resolvable."""
    recorded = item.get("photo_sha256")
    if isinstance(recorded, str) and recorded:
        return recorded
    photo = source_photo_path(item)
    return _sha256(photo) if photo is not None else None


def photo_group(item: dict) -> str | None:
    """A grouping key shared by every crop of one original photo."""
    digest = photo_hash(item)
    return f"photo:{digest}" if digest is not None else None


def enrich_item(item: dict) -> dict:
    """Return a copy with ``photo_path`` and ``photo_sha256`` when known."""
    enriched = dict(item)
    photo = source_photo_path(item)
    if photo is not None:
        enriched["photo_path"] = str(photo)
        enriched["photo_sha256"] = _sha256(photo)
    return enriched


def enrich_manifest(manifest: dict) -> dict:
    """Return a manifest whose items carry original-photo identity."""
    return {**manifest, "items": [enrich_item(item) for item in manifest["items"]]}


def _items(manifest: Path) -> list[dict]:
    return json.loads(manifest.read_text())["items"]


def unresolved_photo_items(manifest: Path) -> list[str]:
    """Ids whose original photo cannot be resolved."""
    return [item["id"] for item in _items(manifest) if photo_hash(item) is None]


def _shared_between(bases: list[dict], evals: list[dict]) -> dict[str, list[str]]:
    by_photo: dict[str, list[str]] = {}
    for item in bases:
        digest = photo_hash(item)
        if digest is not None:
            by_photo.setdefault(digest, []).append(item["id"])
    shared: dict[str, list[str]] = {}
    for item in evals:
        digest = photo_hash(item)
        if digest is None:
            shared[item["id"]] = ["<unresolved>"]
        elif digest in by_photo:
            shared[item["id"]] = by_photo[digest]
    return shared


def shared_photos(bases_manifest: Path, eval_manifest: Path) -> dict[str, list[str]]:
    """Eval item id -> ids of the base items rectified from the same photo.

    An item whose photo cannot be found is reported against the id
    ``"<unresolved>"`` rather than skipped: a check that silently passes
    what it could not read proves nothing.
    """
    return _shared_between(_items(bases_manifest), _items(eval_manifest))


def assert_disjoint(bases_manifest: Path, eval_manifest: Path) -> None:
    """Raise when any eval item shares a photo with a base item.

    Unresolved base photos also fail: without them the check cannot
    prove the eval pack is disjoint.
    """
    unresolved = unresolved_photo_items(bases_manifest)
    if unresolved:
        raise ValueError(
            f"{len(unresolved)} base item(s) have no resolvable original "
            f"photo ({bases_manifest}): {', '.join(unresolved)}"
        )
    shared = shared_photos(bases_manifest, eval_manifest)
    if not shared:
        return
    lines = [f"  {e} <- {', '.join(b)}" for e, b in sorted(shared.items())]
    raise ValueError(
        f"{len(shared)} eval item(s) share a photograph with the bases "
        f"({eval_manifest} vs {bases_manifest}):\n" + "\n".join(lines)
    )


def write_disjoint_pack(
    bases_manifest: Path, eval_manifest: Path, out_dir: Path
) -> tuple[dict[str, dict], dict[str, list[str]]]:
    """Write the eval items that share no original photo with the bases.

    Returns ``(kept_items_by_id, excluded)``. Annotations are copied for
    the kept ids, so the reviewed labels survive the split. The output
    manifest records the source manifests and exclusions for audit.
    """
    unresolved = unresolved_photo_items(bases_manifest)
    if unresolved:
        raise ValueError(
            f"{len(unresolved)} base item(s) have no resolvable original "
            f"photo: {', '.join(unresolved)}"
        )
    bases = [enrich_item(item) for item in _items(bases_manifest)]
    source = json.loads(eval_manifest.read_text())
    evals = [enrich_item(item) for item in source["items"]]
    shared = _shared_between(bases, evals)
    kept = [item for item in evals if item["id"] not in shared]
    kept_by_id = {item["id"]: item for item in kept}

    out_dir.mkdir(parents=True, exist_ok=True)
    manifest = {
        key: value for key, value in source.items() if key != "items"
    }
    manifest["items"] = kept
    manifest["photo_disjoint"] = {
        "bases_manifest": str(bases_manifest),
        "source_manifest": str(eval_manifest),
        "photo_hash": "sha256",
        "excluded": shared,
    }
    (out_dir / "manifest.json").write_text(
        json.dumps(manifest, indent=2) + "\n"
    )

    annotations_path = eval_manifest.parent / "annotations.json"
    if annotations_path.is_file():
        annotations = json.loads(annotations_path.read_text())
        annotations["items"] = {
            item_id: annotation
            for item_id, annotation in annotations.get("items", {}).items()
            if item_id in kept_by_id
        }
        (out_dir / "annotations.json").write_text(
            json.dumps(annotations, indent=2) + "\n"
        )
    return kept_by_id, shared


def copy_dart_pack(
    source_dir: Path, out_dir: Path, kept_items: dict[str, dict]
) -> int:
    """Subset a Dart eval pack and group it by original photo.

    Dart packs carry only ``image`` and a display ``group``; the source
    annotation manifest supplies the photo identity. Returns the number
    of copied items.
    """
    source = json.loads((source_dir / "manifest.json").read_text())
    out_dir.mkdir(parents=True, exist_ok=True)
    items = []
    for item in source["items"]:
        source_item = kept_items.get(item["id"])
        if source_item is None:
            continue
        copied = dict(item)
        copied["source_id"] = source_item.get("source_id")
        copied["photo_sha256"] = source_item["photo_sha256"]
        copied["group"] = photo_group(source_item)
        image = source_dir / item["image"]
        if image.is_file():
            shutil.copyfile(image, out_dir / item["image"])
        items.append(copied)
    (out_dir / "manifest.json").write_text(
        json.dumps({"version": 1, "items": items}, indent=1) + "\n"
    )
    return len(items)


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("bases", type=Path)
    parser.add_argument("eval", type=Path)
    parser.add_argument(
        "--out",
        type=Path,
        help="write a photo-disjoint pack here instead of only checking",
    )
    parser.add_argument(
        "--dart-pack",
        type=Path,
        action="append",
        default=[],
        help="Dart pack to subset into --out (repeatable)",
    )
    args = parser.parse_args()
    if args.dart_pack and args.out is None:
        parser.error("--dart-pack requires --out")
    if args.out is None:
        try:
            assert_disjoint(args.bases, args.eval)
        except ValueError as error:
            print(error, file=sys.stderr)
            raise SystemExit(1) from error
        print("disjoint")
        return

    kept, excluded = write_disjoint_pack(args.bases, args.eval, args.out)
    for pack in args.dart_pack:
        count = copy_dart_pack(pack, args.out / pack.name, kept)
        print(f"{pack.name}: {count} items")
    print(
        f"wrote {len(kept)} photo-disjoint items to {args.out} "
        f"({len(excluded)} excluded)"
    )


if __name__ == "__main__":
    main()