"""External-adapter tests against a synthetic COCO fixture (never
the real pool), plus an env-gated smoke for the real thing.

The fixture builds faces with `paint_face`, places arrow boxes at
their expected radii (ring midpoint + fletching displacement) so
the arrow-anchored fit recovers the radius exactly, and writes a
minimal COCO — the adapter must be indifferent to which pool it
reads.
"""

from __future__ import annotations

import json
import math
import os
from pathlib import Path

import pytest
import torch

from data.external import (
    FLETCHING_SHIFT,
    ArrowExternal,
    RimExternal,
    arrow_anchored_radius,
    fletching_shift,
    load_coco,
)
from data.synthetic import _to_pil, paint_face

_FACE = 96  # the painted face's square, embedded in a 128² photo
_CANVAS = 128
_OFFSET = 16  # top-left of the face in the canvas


def _expected_radius(value: int) -> float:
    return ((10 - value) + 0.5) / 10 + FLETCHING_SHIFT


def _write_pool(root: Path, elongated: bool = False) -> Path:
    """One image: a 96² face at offset (16, 16) in a 128² photo (or
    256×96 in the elongated variant), five arrow boxes at exact
    expected radii, plus target/digit categories."""
    face = paint_face(_FACE)
    canvas = torch.full((3, _CANVAS, _CANVAS), 0.5)
    if elongated:
        canvas = torch.full((3, _CANVAS, 256), 0.5)
    canvas[
        :, _OFFSET : _OFFSET + _FACE, _OFFSET : _OFFSET + _FACE
    ] = face
    image_path = root / "train" / "pool_1.jpg"
    image_path.parent.mkdir(parents=True)
    _to_pil(canvas).save(image_path, format="JPEG", quality=92)

    center = (_OFFSET + _FACE / 2, _OFFSET + _FACE / 2)
    face_radius = _FACE / 2
    # An elongated bbox around the same face trips the aspect gate.
    box = (
        float(_OFFSET),
        float(_OFFSET),
        float(_FACE),
        float(_FACE if not elongated else _FACE * 1.6),
    )
    categories = [{"id": 1, "name": "target"}] + [
        {"id": 10 + value, "name": str(value)} for value in range(3, 11)
    ]
    annotations = [{"image_id": 1, "category_id": 1, "bbox": list(box)}]
    values = [5, 6, 7, 8, 9]
    for index, value in enumerate(values):
        angle = 2 * math.pi * index / len(values)
        distance = _expected_radius(value) * face_radius
        x = center[0] + math.cos(angle) * distance
        y = center[1] + math.sin(angle) * distance
        annotations.append(
            {
                "image_id": 1,
                "category_id": 10 + value,
                "bbox": [x - 5, y - 5, 10.0, 10.0],
            }
        )
    width = _CANVAS if not elongated else 256
    coco = {
        "categories": categories,
        "images": [
            {"id": 1, "file_name": "pool_1.jpg", "width": width, "height": _CANVAS}
        ],
        "annotations": annotations,
    }
    (root / "train" / "_annotations.coco.json").write_text(json.dumps(coco))
    return root


def test_load_coco_parses_and_dedupes(tmp_path: Path) -> None:
    _write_pool(tmp_path)
    records = load_coco(tmp_path)
    assert len(records) == 1
    record = records[0]
    assert record.source == "pool_1"
    assert record.center == (_OFFSET + _FACE / 2, _OFFSET + _FACE / 2)
    assert len(record.arrows) == 5
    assert not record.clipped


def test_arrow_anchored_radius_recovers_fixture_radius(tmp_path: Path) -> None:
    _write_pool(tmp_path)
    record = load_coco(tmp_path)[0]
    fitted = arrow_anchored_radius(record.center, record.arrows, record.bbox_radius)
    # Boxes sit at expected(value)·R from the center, so the fit
    # recovers the true face radius (48) — not the bbox radius.
    assert fitted == pytest.approx(_FACE / 2, rel=0.02)


def test_fletching_shift_moves_centers_inward() -> None:
    center = (100.0, 100.0)
    radius = 50.0
    shifted = fletching_shift([(130.0, 100.0)], center, radius)
    assert shifted[0][0] == pytest.approx(130.0 - FLETCHING_SHIFT * radius)
    assert shifted[0][1] == pytest.approx(100.0)


def test_arrow_external_shifts_and_rectifies(tmp_path: Path) -> None:
    _write_pool(tmp_path)
    dataset = ArrowExternal(tmp_path, size=128)
    assert len(dataset) == 1
    rectified, centers, provenance = dataset[0]
    assert rectified.shape == (3, 128, 128)
    assert provenance == "external"
    assert centers.min() >= 0.0 and centers.max() <= 127.0
    # The fletching shift: each label sits INSIDE its raw radius,
    # compared in the SAME (rectified) coordinate system.
    record = load_coco(tmp_path)[0]
    fitted = arrow_anchored_radius(record.center, record.arrows, record.bbox_radius)
    half = (128 - 1) / 2
    for (raw_x, raw_y, _, _), (px, py) in zip(record.arrows, centers.tolist()):
        raw_r_photo = math.hypot(raw_x - record.center[0], raw_y - record.center[1])
        raw_r_rectified = raw_r_photo / fitted * half
        shifted_r = math.hypot(px - half, py - half)
        assert shifted_r < raw_r_rectified


def test_rim_external_gates_and_labels(tmp_path: Path) -> None:
    _write_pool(tmp_path)
    dataset = RimExternal(tmp_path, size=128)
    assert len(dataset) == 1
    assert dataset.skipped == 0
    boxed, keypoints, provenance = dataset[0]
    assert boxed.shape == (3, 128, 128)
    assert provenance == "external"
    assert keypoints.shape == (4, 2)
    assert keypoints.min() >= 0.0 and keypoints.max() <= 1.0
    top, right, bottom, left = keypoints
    assert top[1] < bottom[1]
    assert right[0] > left[0]


def test_rim_external_aspect_gate_skips(tmp_path: Path) -> None:
    _write_pool(tmp_path, elongated=True)
    dataset = RimExternal(tmp_path, size=128)
    assert len(dataset) == 0
    assert dataset.skipped == 1


@pytest.mark.skipif(
    not os.environ.get("UPSHOT_EXTERNAL_COCO"),
    reason="external pool path not provided",
)
def test_real_pool_smoke() -> None:
    root = Path(os.environ["UPSHOT_EXTERNAL_COCO"])
    records = load_coco(root)
    assert len(records) > 100
    rim = RimExternal(root, size=256)
    assert len(rim) > 50
    boxed, keypoints, provenance = rim[0]
    assert boxed.shape == (3, 256, 256)
    assert provenance == "external"
    assert keypoints.min() >= 0.0 and keypoints.max() <= 1.0
    arrow = ArrowExternal(root, size=256)
    assert len(arrow) > 50
    rectified, centers, _ = arrow[0]
    assert rectified.shape == (3, 256, 256)
    assert centers.min() >= 0.0
