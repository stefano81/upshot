from __future__ import annotations

import json
from pathlib import Path

import pytest

from tools.photo_disjoint import assert_disjoint, shared_photos


def _item(root: Path, name: str, photo: bytes | None, *, per_spot: bool = False):
    """An item rectified into ``root/name`` (or ``root/name/spot0``)."""
    directory = root / name
    output = directory / "spot0" if per_spot else directory
    output.mkdir(parents=True)
    if photo is not None:
        (directory / "01_photo.png").write_bytes(photo)
    rectified = output / "02_rectified.png"
    rectified.write_bytes(b"rectified")
    return {"id": name, "path": str(rectified)}


def _manifest(path: Path, items: list[dict]) -> Path:
    path.write_text(json.dumps({"items": items}))
    return path


def test_the_same_photo_under_two_ids_is_shared(tmp_path: Path) -> None:
    bases = _manifest(tmp_path / "bases.json", [_item(tmp_path, "base-a", b"photo-1")])
    evals = _manifest(
        tmp_path / "eval.json",
        [
            _item(tmp_path, "eval-a-baseleft", b"photo-1"),
            _item(tmp_path, "eval-b", b"photo-2"),
        ],
    )

    assert shared_photos(bases, evals) == {"eval-a-baseleft": ["base-a"]}
    with pytest.raises(ValueError, match="eval-a-baseleft <- base-a"):
        assert_disjoint(bases, evals)


def test_a_per_spot_item_is_matched_through_its_parent_photo(
    tmp_path: Path,
) -> None:
    bases = _manifest(tmp_path / "bases.json", [_item(tmp_path, "sheet", b"photo-1")])
    evals = _manifest(
        tmp_path / "eval.json",
        [_item(tmp_path, "reassess", b"photo-1", per_spot=True)],
    )

    assert shared_photos(bases, evals) == {"reassess": ["sheet"]}


def test_disjoint_packs_pass(tmp_path: Path) -> None:
    bases = _manifest(tmp_path / "bases.json", [_item(tmp_path, "base-a", b"photo-1")])
    evals = _manifest(tmp_path / "eval.json", [_item(tmp_path, "eval-a", b"photo-2")])

    assert_disjoint(bases, evals)


def test_an_unreadable_eval_photo_is_reported_not_passed(
    tmp_path: Path,
) -> None:
    bases = _manifest(tmp_path / "bases.json", [_item(tmp_path, "base-a", b"photo-1")])
    evals = _manifest(tmp_path / "eval.json", [_item(tmp_path, "eval-a", None)])

    assert shared_photos(bases, evals) == {"eval-a": ["<unresolved>"]}
