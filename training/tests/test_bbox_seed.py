"""Target-bbox seed adapter tests against a synthetic COCO fixture
(never the real pool), plus an env-gated smoke for the real thing.

The fixture paints a 10-zone face with `paint_face` into a
non-square canvas and annotates the face with a single target box —
the square circumscribing the rim, the same geometry the zone-seed
fixture uses — so the dedup/drop gates and the midpoint round-trip
have exact known geometry to check against. Variants exercise every
drop path: a duplicate-stem flip, a two-target photo, a no-target
photo and a zero-width box.
"""

from __future__ import annotations

import json
import os
from pathlib import Path

import pytest
import torch

from data.bbox_seed import BboxSeedRim, load_target_boxes
from data.external import letterbox
from data.synthetic import _to_pil, load_image, paint_face
from data.zone_seed import cross_residuals, rim_midpoints

_FACE = 96  # the painted face's square, embedded off-center below
_CANVAS_W, _CANVAS_H = 112, 128  # non-square photo: letterbox pads
_OFFSET = (8, 16)  # the face's top-left in the canvas
_CENTER = (
    _OFFSET[0] + (_FACE - 1) / 2,
    _OFFSET[1] + (_FACE - 1) / 2,
)
_BOX = (_OFFSET[0], _OFFSET[1], _FACE - 1, _FACE - 1)  # the rim box


def _write_bbox_pool(root: Path) -> Path:
    """Six images across two splits: a good single-target photo, a
    same-stem flip in valid (dedup: train's occurrence wins), a
    second good photo, a two-target photo, a no-target photo and a
    zero-width box. An 'arrow'-named category must be ignored."""
    face = paint_face(_FACE)
    canvas = torch.full((3, _CANVAS_H, _CANVAS_W), 0.5)
    canvas[
        :,
        _OFFSET[1] : _OFFSET[1] + _FACE,
        _OFFSET[0] : _OFFSET[0] + _FACE,
    ] = face
    categories = [
        {"id": 1, "name": "target"},
        {"id": 2, "name": "arrow"},
    ]
    # (split, file_name, target boxes, other-category annotations)
    images_to_write = [
        ("train", "scene_jpg.rf.11111111111111111111111111111111.jpg", [_BOX], []),
        ("train", "other_jpg.rf.22222222222222222222222222222222.jpg", [_BOX], []),
        (
            "train",
            "multi_jpg.rf.33333333333333333333333333333333.jpg",
            [_BOX, (60.0, 30.0, 20.0, 20.0)],
            [],
        ),
        ("train", "none_jpg.rf.44444444444444444444444444444444.jpg", [], []),
        (
            "train",
            "degenerate_jpg.rf.55555555555555555555555555555555.jpg",
            [(_OFFSET[0], _OFFSET[1], 0.0, _FACE - 1)],
            [],
        ),
        (
            # Same stem as the first image, another Roboflow variant
            # hash — a flip in the valid split.
            "valid",
            "scene_jpg.rf.66666666666666666666666666666666.jpg",
            [_BOX],
            [(2, (52.0, 30.0, 6.0, 28.0))],
        ),
    ]
    per_split: dict[str, tuple[list[dict], list[dict]]] = {}
    next_id = 0
    for split, file_name, boxes, others in images_to_write:
        path = root / split / file_name
        path.parent.mkdir(parents=True, exist_ok=True)
        _to_pil(canvas.flip(-1)).save(path, format="JPEG", quality=92)
        image_id = len(per_split.get(split, ([], []))[0])
        images, annotations = per_split.setdefault(split, ([], []))
        images.append(
            {
                "id": image_id,
                "file_name": file_name,
                "width": _CANVAS_W,
                "height": _CANVAS_H,
            }
        )
        for box in boxes:
            annotations.append(
                {"id": next_id, "image_id": image_id, "category_id": 1, "bbox": list(box)}
            )
            next_id += 1
        for category_id, box in others:
            annotations.append(
                {"id": next_id, "image_id": image_id, "category_id": category_id, "bbox": list(box)}
            )
            next_id += 1
    for split, (images, annotations) in per_split.items():
        (root / split / "_annotations.coco.json").write_text(
            json.dumps(
                {
                    "categories": categories,
                    "images": images,
                    "annotations": annotations,
                }
            )
        )
    return root


def test_load_target_boxes_dedups_and_drops(tmp_path: Path) -> None:
    _write_bbox_pool(tmp_path)
    records, dropped = load_target_boxes(tmp_path)
    # Usable: the train scene (first occurrence wins over the valid
    # flip) and the second photo — in walk order.
    assert [record.stem for record in records] == ["scene", "other"]
    assert records[0].path == (
        tmp_path / "train" / "scene_jpg.rf.11111111111111111111111111111111.jpg"
    )
    assert records[0].split == "train"
    assert (records[0].width, records[0].height) == (_CANVAS_W, _CANVAS_H)
    assert records[0].box == _BOX
    assert records[0].aspect == pytest.approx(1.0)
    assert dropped == {
        "duplicate-stem": 1,
        "multi-target": 1,
        "zero-target": 1,
        "degenerate": 1,
    }


def test_load_target_boxes_can_keep_augmented_variants(tmp_path: Path) -> None:
    _write_bbox_pool(tmp_path)
    records, dropped = load_target_boxes(tmp_path, dedup=False)
    # The valid split's same-stem flip is now a training example too.
    assert [record.stem for record in records] == ["scene", "other", "scene"]
    assert "duplicate-stem" not in dropped


def test_bbox_seed_rim_labels_round_trip(tmp_path: Path) -> None:
    _write_bbox_pool(tmp_path)
    dataset = BboxSeedRim(tmp_path, size=64)
    assert len(dataset) == 2
    assert dataset.dropped == 4
    boxed, keypoints, provenance = dataset[0]
    assert boxed.shape == (3, 64, 64)
    assert provenance == "bbox"
    assert keypoints.shape == (4, 2)
    assert keypoints.min() >= 0.0 and keypoints.max() <= 1.0

    record = dataset.records[0]
    # Letterbox consistency with the other adapters: the image
    # tensor and the forward transform are external.py's own.
    expected_boxed, scale, pad_x, pad_y = letterbox(
        load_image(record.path), 64
    )
    assert torch.equal(boxed, expected_boxed)

    # Round-trip: labels → letterbox inverse → the target box's edge
    # midpoints in photo pixels.
    midpoints = rim_midpoints(record.box)
    recovered = [
        (
            (kp[0] * (64 - 1) - pad_x) / scale,
            (kp[1] * (64 - 1) - pad_y) / scale,
        )
        for kp in keypoints.tolist()
    ]
    for (px, py), (mx, my) in zip(recovered, midpoints):
        assert px == pytest.approx(mx, abs=1e-4)
        assert py == pytest.approx(my, abs=1e-4)

    # Order and geometry: a cross, not a scramble.
    top, right, bottom, left = keypoints
    assert top[1] < bottom[1]
    assert right[0] > left[0]
    cosine, gap = cross_residuals(recovered)
    assert cosine == pytest.approx(0.0, abs=1e-6)
    assert gap == pytest.approx(0.0, abs=1e-3)


def test_bbox_seed_rim_rejects_unknown_category(tmp_path: Path) -> None:
    # A pool whose target category has another name: naming it is
    # the caller's job, and a miss is a loud error, not an empty
    # dataset.
    _write_bbox_pool(tmp_path)
    with pytest.raises(StopIteration):
        load_target_boxes(tmp_path, category="face")


@pytest.mark.skipif(
    not os.environ.get("UPSHOT_BBOX_COCO"),
    reason="bbox pool path not provided",
)
def test_real_bbox_pool_smoke() -> None:
    root = Path(os.environ["UPSHOT_BBOX_COCO"])
    dataset = BboxSeedRim(root)
    assert len(dataset) > 400
    assert dataset.dropped == sum(dataset.dropped_by_reason.values())
    boxed, keypoints, provenance = dataset[0]
    assert boxed.shape == (3, 512, 512)
    assert provenance == "bbox"
    assert keypoints.shape == (4, 2)
    assert keypoints.min() >= 0.0 and keypoints.max() <= 1.0
    for record in dataset.records[:20]:
        cosine, gap = cross_residuals(rim_midpoints(record.box))
        assert cosine == pytest.approx(0.0, abs=1e-9)
        assert gap == pytest.approx(0.0, abs=1e-9)
