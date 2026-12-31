"""Check that an eval pack shares no source photograph with the real bases.

``source_id`` names alone do not keep a split honest: one physical photo
reaches the packs under several ids (``-baseleft``, ``-spot2``, a sheet
and its derived spots), and the suffix list in ``source_group`` only
knows the ones it has seen. This compares the original photograph each
item was rectified from (the ``01_photo.png`` the rectifier wrote next to
the item's rectified image, or one directory up for per-spot output) by
content hash.

It catches the same file under different ids, not a re-encoded or
re-cropped copy: a different byte stream hashes differently.

Usage (from training/):
  uv run python -m tools.photo_disjoint BASES_MANIFEST EVAL_MANIFEST
"""

from __future__ import annotations

import argparse
import hashlib
import json
import sys
from pathlib import Path


def photo_hash(item: dict) -> str | None:
    """The content hash of the item's original photo, or None when the
    rectifier's output directory holds no ``01_photo.png``."""
    directory = Path(item["path"]).parent
    for candidate in (directory, directory.parent):
        photo = candidate / "01_photo.png"
        if photo.is_file():
            return hashlib.sha256(photo.read_bytes()).hexdigest()
    return None


def _items(manifest: Path) -> list[dict]:
    return json.loads(manifest.read_text())["items"]


def shared_photos(bases_manifest: Path, eval_manifest: Path) -> dict[str, list[str]]:
    """Eval item id -> ids of the base items rectified from the same photo.

    An item whose photo cannot be found is reported against the id
    ``"<unresolved>"`` rather than skipped: a check that silently passes
    what it could not read proves nothing.
    """
    bases: dict[str, list[str]] = {}
    for item in _items(bases_manifest):
        digest = photo_hash(item)
        bases.setdefault(digest or "", []).append(item["id"])
    shared: dict[str, list[str]] = {}
    for item in _items(eval_manifest):
        digest = photo_hash(item)
        if digest is None:
            shared[item["id"]] = ["<unresolved>"]
        elif digest in bases:
            shared[item["id"]] = bases[digest]
    return shared


def assert_disjoint(bases_manifest: Path, eval_manifest: Path) -> None:
    """Raise when any eval item shares a photo with a base item."""
    shared = shared_photos(bases_manifest, eval_manifest)
    if not shared:
        return
    lines = [f"  {e} <- {', '.join(b)}" for e, b in sorted(shared.items())]
    raise ValueError(
        f"{len(shared)} eval item(s) share a photograph with the bases "
        f"({eval_manifest} vs {bases_manifest}):\n" + "\n".join(lines)
    )


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("bases", type=Path)
    parser.add_argument("eval", type=Path)
    args = parser.parse_args()
    try:
        assert_disjoint(args.bases, args.eval)
    except ValueError as error:
        print(error, file=sys.stderr)
        raise SystemExit(1) from error
    print("disjoint")


if __name__ == "__main__":
    main()
