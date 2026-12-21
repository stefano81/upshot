"""Zone-seed adapter tests against a synthetic COCO fixture (never
the real pool), plus an env-gated smoke for the real thing.

The fixture paints a 10-zone face with `paint_face` and boxes its
color-ring boundaries analytically — at 0.2/0.4/0.6/0.8/1.0 of the
face radius, exactly the 10-zone table — so the usability gates,
the type check and the midpoint round-trip all have exact known
geometry to check against. Variants nudge the boxes to fail one
gate each: shifted inner centers, a flat nest, three zones only, a
wrong-type nest and a rimless nest.
"""

from __future__ import annotations

import json
import os
from pathlib import Path

import pytest
import torch

from data.external import letterbox
from data.synthetic import _to_pil, load_image, paint_face
from data.zone_seed import (
    ZoneSeedRim,
    cross_residuals,
    drop_reason,
    load_zone_images,
    rim_midpoints,
)

_FACE = 96  # the painted face's square, embedded off-center below
_CANVAS_W, _CANVAS_H = 112, 128  # non-square photo: letterbox pads
_OFFSET = (8, 16)  # the face's top-left in the canvas
_CENTER = (
    _OFFSET[0] + (_FACE - 1) / 2,
    _OFFSET[1] + (_FACE - 1) / 2,
)
_HALF = (_FACE - 1) / 2  # the painted rim's radius in pixels


def _zone_boxes(variant: str) -> list[tuple[str, tuple[float, ...]]]:
    """Analytic zone boxes over the painted face, per variant: each
    box is the square circumscribing the ring boundary at `share`
    of the face radius."""
    shares = {
        "good": [0.2, 0.4, 0.6, 0.8, 1.0],
        "centers": [0.2, 0.4, 0.6, 0.8, 1.0],
        "ratios": [0.8, 0.85, 0.9, 0.95, 1.0],
        "few": [0.2, 0.4, 0.6],
        "type": [0.3, 0.5, 0.7, 0.9, 1.0],
        "rimless": [0.2, 0.4, 0.6, 0.8],
    }[variant]
    boxes = []
    for index, share in enumerate(shares):
        radius = share * _HALF
        box = (
            _CENTER[0] - radius,
            _CENTER[1] - radius,
            2 * radius,
            2 * radius,
        )
        # The centers variant slides the three inner boxes out of
        # agreement (12 px > the 8 px gate) without touching sizes.
        if variant == "centers" and index < 3:
            box = (box[0] + 12.0, box[1], box[2], box[3])
        boxes.append((str(index + 1), box))
    return boxes


def _write_zone_pool(root: Path, variants: list[str]) -> Path:
    """One image per variant: the painted face embedded in the
    non-square canvas, its zone boxes analytic per variant, two
    arrow boxes, and (on the good image) a stray '6' box plus an
    'arrow'-named category the loader must ignore."""
    face = paint_face(_FACE)
    canvas = torch.full((3, _CANVAS_H, _CANVAS_W), 0.5)
    canvas[
        :,
        _OFFSET[1] : _OFFSET[1] + _FACE,
        _OFFSET[0] : _OFFSET[0] + _FACE,
    ] = face
    categories = [
        {"id": i, "name": name}
        for i, name in enumerate(("0", "1", "2", "3", "4", "5", "6", "arrow"))
    ]
    images = []
    annotations = []
    for image_id, variant in enumerate(variants, start=1):
        file_name = f"zone_{image_id}.jpg"
        path = root / "train" / file_name
        path.parent.mkdir(parents=True, exist_ok=True)
        _to_pil(canvas).save(path, format="JPEG", quality=92)
        images.append(
            {
                "id": image_id,
                "file_name": file_name,
                "width": _CANVAS_W,
                "height": _CANVAS_H,
            }
        )
        for name, box in _zone_boxes(variant):
            annotations.append(
                {
                    "image_id": image_id,
                    "category_id": int(name),
                    "bbox": list(box),
                }
            )
        for box in ([52.0, 30.0, 6.0, 28.0], [70.0, 66.0, 6.0, 26.0]):
            annotations.append(
                {"image_id": image_id, "category_id": 0, "bbox": box}
            )
        if variant == "good":
            annotations.append(
                {
                    "image_id": image_id,
                    "category_id": 6,
                    "bbox": [30.0, 20.0, 40.0, 12.0],
                }
            )
            annotations.append(
                {
                    "image_id": image_id,
                    "category_id": 7,
                    "bbox": [90.0, 90.0, 5.0, 5.0],
                }
            )
    (root / "train" / "_annotations.coco.json").write_text(
        json.dumps(
            {
                "categories": categories,
                "images": images,
                "annotations": annotations,
            }
        )
    )
    return root


def test_load_zone_images_collects_nest_and_arrows(tmp_path: Path) -> None:
    _write_zone_pool(tmp_path, ["good"])
    records = load_zone_images(tmp_path)
    assert len(records) == 1
    record = records[0]
    assert record.split == "train"
    assert (record.width, record.height) == (_CANVAS_W, _CANVAS_H)
    assert record.path == tmp_path / "train" / "zone_1.jpg"
    assert [name for name, _ in record.zones] == ["1", "2", "3", "4", "5"]
    # Only the two '0' boxes are arrows — the '6' and 'arrow'
    # annotations are ignored.
    assert len(record.arrows) == 2
    # The biggest box is the rim: the square circumscribing the
    # painted rim circle.
    assert record.outermost == (
        _OFFSET[0],
        _OFFSET[1],
        _FACE - 1,
        _FACE - 1,
    )
    assert record.center == pytest.approx(_CENTER)


def test_drop_reason_gates(tmp_path: Path) -> None:
    _write_zone_pool(tmp_path, ["good", "centers", "ratios", "few"])
    records = {
        record.path.name: record
        for record in load_zone_images(tmp_path)
    }
    assert drop_reason(records["zone_1.jpg"]) is None
    assert drop_reason(records["zone_2.jpg"]) == "centers"
    assert drop_reason(records["zone_3.jpg"]) == "ratios"
    assert drop_reason(records["zone_4.jpg"]) == "few-zones"
    # The wrong-type and rimless nests pass usability — the type
    # check, not the gates, must drop them.
    _write_zone_pool(tmp_path, ["type", "rimless"])
    for record in load_zone_images(tmp_path):
        assert drop_reason(record) is None


def test_type_check_drops_wrong_and_rimless_nests(tmp_path: Path) -> None:
    _write_zone_pool(tmp_path, ["good", "type", "rimless"])
    dataset = ZoneSeedRim(tmp_path)
    assert len(dataset) == 1
    assert dataset.skipped == 2
    assert dataset.skipped_by_reason == {"type": 2}


def test_zone_seed_rim_surfaces_drop_histogram(tmp_path: Path) -> None:
    _write_zone_pool(
        tmp_path, ["good", "centers", "ratios", "few", "type", "rimless"]
    )
    dataset = ZoneSeedRim(tmp_path)
    assert len(dataset) == 1
    assert dataset.skipped_by_reason == {
        "centers": 1,
        "ratios": 1,
        "few-zones": 1,
        "type": 2,
    }
    assert dataset.skipped == 5


def test_zone_seed_rim_labels_round_trip(tmp_path: Path) -> None:
    _write_zone_pool(tmp_path, ["good"])
    dataset = ZoneSeedRim(tmp_path, size=64)
    assert len(dataset) == 1
    boxed, keypoints, provenance = dataset[0]
    assert boxed.shape == (3, 64, 64)
    assert provenance == "zones"
    assert keypoints.shape == (4, 2)
    assert keypoints.min() >= 0.0 and keypoints.max() <= 1.0

    record = dataset.records[0]
    # Letterbox consistency with external.py: the image tensor and
    # the forward transform are the external adapter's own.
    expected_boxed, scale, pad_x, pad_y = letterbox(
        load_image(record.path), 64
    )
    assert torch.equal(boxed, expected_boxed)

    # Round-trip: labels → letterbox inverse → the outermost box's
    # edge midpoints in photo pixels.
    midpoints = rim_midpoints(record.outermost)
    recovered = [
        (
            (kp[0] * (64 - 1) - pad_x) / scale,
            (kp[1] * (64 - 1) - pad_y) / scale,
        )
        for kp in keypoints.tolist()
    ]
    # The labels are float32 (like RimExternal's), so the
    # round-trip lands within float32 quantization, not exactly.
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


def test_cross_residuals_flag_a_scrambled_cross() -> None:
    # A box's edge midpoints form an exact cross...
    midpoints = rim_midpoints((_OFFSET[0], _OFFSET[1], _FACE - 1, _FACE - 1))
    cosine, gap = cross_residuals(midpoints)
    assert cosine == pytest.approx(0.0, abs=1e-12)
    assert gap == pytest.approx(0.0, abs=1e-12)
    # ...a swapped pair breaks perpendicularity...
    swapped = [midpoints[1], midpoints[0], midpoints[2], midpoints[3]]
    cosine, _ = cross_residuals(swapped)
    assert cosine > 0.1
    # ...and a dragged point (a corner standing in for the top
    # midpoint) breaks the opposite-arm equality.
    dragged = [(_OFFSET[0], _OFFSET[1])] + midpoints[1:]
    _, gap = cross_residuals(dragged)
    assert gap > 1.0


@pytest.mark.skipif(
    not os.environ.get("UPSHOT_ZONE_COCO"),
    reason="zone pool path not provided",
)
def test_real_zone_pool_smoke() -> None:
    root = Path(os.environ["UPSHOT_ZONE_COCO"])
    dataset = ZoneSeedRim(root)
    assert len(dataset) > 500
    assert dataset.skipped == sum(dataset.skipped_by_reason.values())
    boxed, keypoints, provenance = dataset[0]
    assert boxed.shape == (3, 512, 512)
    assert provenance == "zones"
    assert keypoints.shape == (4, 2)
    assert keypoints.min() >= 0.0 and keypoints.max() <= 1.0
    for record in dataset.records[:20]:
        cosine, gap = cross_residuals(rim_midpoints(record.outermost))
        assert cosine == pytest.approx(0.0, abs=1e-9)
        assert gap == pytest.approx(0.0, abs=1e-9)
