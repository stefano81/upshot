from __future__ import annotations

import json
from pathlib import Path

import pytest

from tools.photo_disjoint import (
    assert_disjoint,
    copy_dart_pack,
    enrich_manifest,
    photo_group,
    shared_photos,
    write_disjoint_pack,
)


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


def test_an_unreadable_base_photo_fails_the_guard(tmp_path: Path) -> None:
    bases = _manifest(tmp_path / "bases.json", [_item(tmp_path, "base-a", None)])
    evals = _manifest(tmp_path / "eval.json", [_item(tmp_path, "eval-a", b"photo-2")])

    with pytest.raises(ValueError, match="base item"):
        assert_disjoint(bases, evals)


def test_manifest_items_carry_photo_identity_and_group_by_it(tmp_path: Path) -> None:
    item = _item(tmp_path, "eval-a-baseleft", b"photo-1")
    manifest = enrich_manifest({"items": [item]})
    enriched = manifest["items"][0]

    assert enriched["photo_path"].endswith("01_photo.png")
    assert len(enriched["photo_sha256"]) == 64
    assert photo_group(enriched) == f"photo:{enriched['photo_sha256']}"


def test_write_disjoint_pack_filters_items_and_annotations(tmp_path: Path) -> None:
    bases = _manifest(tmp_path / "bases.json", [_item(tmp_path, "base-a", b"photo-1")])
    eval_dir = tmp_path / "eval"
    eval_dir.mkdir()
    evals = _manifest(
        eval_dir / "manifest.json",
        [
            _item(tmp_path, "eval-shared", b"photo-1"),
            _item(tmp_path, "eval-clean", b"photo-2"),
        ],
    )
    (eval_dir / "annotations.json").write_text(
        json.dumps(
            {
                "version": 1,
                "kind": "hole-eval",
                "items": {
                    "eval-shared": {"status": "ok", "holes": [[0, 1, 2]]},
                    "eval-clean": {"status": "ok", "holes": [[0, 3, 4]]},
                },
            }
        )
    )

    kept, excluded = write_disjoint_pack(bases, evals, tmp_path / "out")

    assert set(kept) == {"eval-clean"}
    assert excluded == {"eval-shared": ["base-a"]}
    out = json.loads((tmp_path / "out" / "manifest.json").read_text())
    assert [item["id"] for item in out["items"]] == ["eval-clean"]
    assert out["items"][0]["photo_sha256"]
    assert out["photo_disjoint"]["excluded"] == excluded
    annotations = json.loads((tmp_path / "out" / "annotations.json").read_text())
    assert set(annotations["items"]) == {"eval-clean"}


def test_dart_pack_subset_uses_the_original_photo_group(tmp_path: Path) -> None:
    source = tmp_path / "dart-pack"
    source.mkdir()
    (source / "keep.png").write_bytes(b"image")
    (source / "drop.png").write_bytes(b"image")
    (source / "manifest.json").write_text(
        json.dumps(
            {
                "version": 1,
                "items": [
                    {"id": "keep", "image": "keep.png", "group": "old"},
                    {"id": "drop", "image": "drop.png", "group": "old"},
                ],
            }
        )
    )
    kept = {
        "keep": {
            "id": "keep",
            "source_id": "photo-top",
            "photo_sha256": "abc123",
        }
    }

    count = copy_dart_pack(source, tmp_path / "out", kept)

    assert count == 1
    out = json.loads((tmp_path / "out" / "manifest.json").read_text())
    assert out["items"] == [
        {
            "id": "keep",
            "image": "keep.png",
            "group": "photo:abc123",
            "source_id": "photo-top",
            "photo_sha256": "abc123",
        }
    ]
    assert (tmp_path / "out" / "keep.png").read_bytes() == b"image"
    assert not (tmp_path / "out" / "drop.png").exists()
