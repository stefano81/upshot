"""Annotation pack construction, using synthetic stand-ins."""

import json

import numpy as np
from PIL import Image

from tools.annotation_pack import (
    build_base_manifest,
    build_eval_manifest,
    build_images_manifest,
    build_taskb_manifest,
    source_id_for,
    write_pack,
)


def _image(path, color=(100, 120, 140), size=32) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    array = np.zeros((size, size, 3), dtype=np.uint8)
    array[:, :] = color
    Image.fromarray(array).save(path)


def test_base_pack_includes_singles_and_every_sheet_spot(tmp_path) -> None:
    single = tmp_path / "single_a" / "02_rectified.png"
    _image(single)
    (tmp_path / "single_a" / "03_run.txt").write_text(
        "hole diameter: 11.9 px\n"
    )
    for spot in range(3):
        _image(tmp_path / "sheet_a" / f"spot{spot}" / "02_rectified.png")

    manifest = build_base_manifest(tmp_path)
    assert manifest["kind"] == "base-audit"
    assert len(manifest["items"]) == 4
    assert {item["face_type"] for item in manifest["items"]} == {
        "single",
        "spot",
    }
    assert all(item["width"] == 32 for item in manifest["items"])


def test_eval_pack_excludes_base_sources_and_preloads_labels(tmp_path) -> None:
    _image(tmp_path / "single_a" / "02_rectified.png")
    (tmp_path / "single_a" / "03_run.txt").write_text(
        "hole diameter: 11.9 px\n"
    )
    _image(tmp_path / "other" / "02_rectified.png")
    _image(tmp_path / "sheet_b" / "spot1" / "02_rectified.png")

    precise = [
        {"canonical": "single_a/02_rectified.png", "positions": [[1, 2]]},
        {"canonical": "other/02_rectified.png", "positions": [[10, 11]]},
        {
            "canonical": "sheet_b/spot1/02_rectified.png",
            "positions": [[12, 13]],
        },
    ]
    dense = [
        {"canonical": "single_a/02_rectified.png", "positions": [[1, 2]]},
        {
            "canonical": "other/02_rectified.png",
            "positions": [[10, 11], [20, 21]],
        },
        {
            "canonical": "sheet_b/spot1/02_rectified.png",
            "positions": [[12, 13], [22, 23]],
        },
    ]
    for name, payload in (
        ("taska3-real-eval", precise),
        ("taska-real-eval", dense),
    ):
        directory = tmp_path / name
        directory.mkdir()
        (directory / "manifest.json").write_text(json.dumps(payload))

    assert source_id_for("sheet_b/spot1/02_rectified.png") == "sheet_b"
    manifest = build_eval_manifest(tmp_path)
    assert manifest["kind"] == "hole-eval"
    assert len(manifest["items"]) == 2
    other = next(
        item for item in manifest["items"] if item["source_id"] == "other"
    )
    assert other["initial"]["holes"] == [[0, 10.0, 11.0]]
    assert other["suggestions"] == [[0, 10.0, 11.0], [0, 20.0, 21.0]]
    sheet = next(
        item for item in manifest["items"] if item["source_id"] == "sheet_b"
    )
    assert sheet["spot"] == 1
    assert sheet["initial"]["holes"] == [[1, 12.0, 13.0]]


def test_write_pack_creates_manifest_and_empty_annotations(tmp_path) -> None:
    manifest = {"version": 1, "kind": "hole-eval", "items": []}
    path = write_pack(manifest, tmp_path / "pack")
    assert path.is_file()
    assert json.loads(path.read_text())["kind"] == "hole-eval"
    assert (tmp_path / "pack" / "annotations.json").is_file()


def test_taskb_pack_orders_rim_in_photo_frame(tmp_path) -> None:
    debug_root = tmp_path / "debug_out"
    (debug_root / "face-sweep").mkdir(parents=True)
    photo = tmp_path / "debug_photos" / "photo.jpg"
    photo.parent.mkdir(parents=True)
    _image(photo, size=64)
    row = {
        "path": "photo.jpg",
        "processed_width": 100,
        "processed_height": 100,
        "selection": {"candidate_count": 1},
        # bottom, left, top, right — as a reflected calibration can store.
        "keypoints": [[50, 90], [10, 50], [50, 10], [90, 50]],
    }
    (debug_root / "face-sweep" / "results.jsonl").write_text(
        json.dumps(row) + "\n"
    )

    manifest = build_taskb_manifest(debug_root, limit=10)
    assert manifest["kind"] == "rim-eval"
    assert len(manifest["items"]) == 1
    rim = manifest["items"][0]["initial"]["rim"]
    # Original image is 64×64; processed was 100×100.
    assert rim == [
        [50 * 0.64, 10 * 0.64],
        [90 * 0.64, 50 * 0.64],
        [50 * 0.64, 90 * 0.64],
        [10 * 0.64, 50 * 0.64],
    ]


def test_images_pack_uses_given_paths(tmp_path) -> None:
    first = tmp_path / "first.jpg"
    second = tmp_path / "second.jpg"
    _image(first)
    _image(second)
    manifest = build_images_manifest([first, second])
    assert manifest["kind"] == "image-annotation"
    assert len(manifest["items"]) == 2
    assert manifest["items"][0]["face_type"] == "single"
    assert manifest["items"][0]["initial"]["rim"] == []


def test_write_pack_remaps_annotations_by_image_path(tmp_path) -> None:
    pack = tmp_path / "pack"
    pack.mkdir()
    (pack / "manifest.json").write_text(
        json.dumps(
            {
                "version": 1,
                "kind": "base-audit",
                "items": [{"id": "old-id", "path": "/images/a.png"}],
            }
        )
    )
    (pack / "annotations.json").write_text(
        json.dumps(
            {
                "version": 1,
                "kind": "base-audit",
                "items": {
                    "old-id": {
                        "status": "clean",
                        "holes": [[0, 1, 2]],
                        "damage": [],
                        "note": "",
                    }
                },
            }
        )
    )
    write_pack(
        {
            "version": 1,
            "kind": "base-audit",
            "items": [{"id": "new-id", "path": "/images/a.png"}],
        },
        pack,
    )
    state = json.loads((pack / "annotations.json").read_text())
    assert state["items"]["new-id"]["holes"] == [[0, 1, 2]]