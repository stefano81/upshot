"""Hole paste and arrow overlay: labels stay exact and seams stay out."""

import json
import math

import pytest
import torch

from data.arrow_overlay import paint_arrows
from data.hole_paste import (
    CROP_SIZE,
    HoleCrop,
    build_crop_library,
    extract_hole_crops,
    hole_diameter_for_pack_item,
    paste_holes,
)
from data.synthetic import ArrowScaleSynthetic

SIZE = 128
DIAMETER = 10.0


def _paper(value: float = 0.9) -> torch.Tensor:
    return torch.full((3, SIZE, SIZE), value)


def _holed(centers, value=0.9, core=0.1):
    image = _paper(value)
    ys, xs = torch.meshgrid(
        torch.arange(SIZE, dtype=torch.float32),
        torch.arange(SIZE, dtype=torch.float32),
        indexing="ij",
    )
    for x, y in centers:
        mask = (xs - x) ** 2 + (ys - y) ** 2 <= (DIAMETER / 2) ** 2
        image[:, mask] = core
    return image


def _crops(centers=((40.0, 40.0),)):
    return extract_hole_crops(_holed(centers), list(centers), DIAMETER)


def test_extract_keeps_a_clean_hole_with_its_paper_luminance():
    (crop,) = _crops()
    assert crop.patch.shape == (3, CROP_SIZE, CROP_SIZE)
    assert crop.alpha.shape == (CROP_SIZE, CROP_SIZE)
    assert crop.background == pytest.approx(0.9, abs=0.01)
    middle = CROP_SIZE // 2
    assert crop.alpha[middle, middle] > 0.9  # the core is opaque
    assert crop.alpha[0, 0] == 0 and crop.alpha[-1, -1] == 0  # no seam


def test_extract_skips_edge_neighbours_and_clutter():
    near_edge = extract_hole_crops(_holed([(3.0, 40.0)]), [[3.0, 40.0]], DIAMETER)
    assert near_edge == []
    pair = [(40.0, 40.0), (50.0, 40.0)]
    assert extract_hole_crops(_holed(pair), [list(c) for c in pair], DIAMETER) == []
    striped = _paper()
    striped[:, :, 30:50] = 0.2  # a band through the surrounding ring
    assert extract_hole_crops(striped, [[40.0, 40.0]], DIAMETER) == []


def test_paste_reproduces_the_hole_and_reports_the_painted_centre():
    crops = _crops()
    target = _paper()
    generator = torch.Generator().manual_seed(0)
    out, kept = paste_holes(
        target, torch.tensor([[70.0, 60.0]]), crops, DIAMETER, generator
    )
    assert kept.shape == (1, 2)
    x, y = kept[0].tolist()
    assert abs(x - 70) <= 1 and abs(y - 60) <= 1
    assert out[:, round(y), round(x)].max() < 0.3  # dark core landed there
    assert torch.equal(out[:, :20, :20], _paper()[:, :20, :20])  # elsewhere untouched


def test_paste_leaves_no_seam_at_the_window_edge():
    crops = _crops()
    out, kept = paste_holes(
        _paper(),
        torch.tensor([[70.0, 60.0]]),
        crops,
        DIAMETER,
        torch.Generator().manual_seed(1),
    )
    x, y = (round(v) for v in kept[0].tolist())
    edge = int(1.5 * DIAMETER)
    ring = out[:, y - edge, x - edge : x + edge + 1]
    assert (ring - 0.9).abs().max() < 0.02


def test_paste_drops_sites_without_a_matching_background():
    crops = _crops()  # paper luminance 0.9
    dark = _paper(0.05)
    out, kept = paste_holes(
        dark,
        torch.tensor([[70.0, 60.0]]),
        crops,
        DIAMETER,
        torch.Generator().manual_seed(2),
    )
    assert kept.shape == (0, 2)
    assert torch.equal(out, _paper(0.05))


def test_paste_drops_a_centre_too_close_to_one_already_painted():
    crops = _crops()
    close = torch.tensor([[70.0, 60.0], [70.0 + 0.6 * DIAMETER, 60.0]])
    both, kept_both = paste_holes(
        _paper(), close, crops, DIAMETER, torch.Generator().manual_seed(4)
    )
    one, kept_one = paste_holes(
        _paper(), close[:1], crops, DIAMETER, torch.Generator().manual_seed(4)
    )
    assert kept_both.shape == (1, 2)
    assert kept_one.shape == (1, 2)
    assert torch.equal(kept_both, kept_one)
    assert torch.equal(both, one)  # the skipped site was never painted


def test_paste_is_deterministic_for_a_seed():
    crops = _crops()
    centers = torch.tensor([[30.0, 90.0], [80.0, 40.0]])
    runs = [
        paste_holes(
            _paper(), centers, crops, DIAMETER, torch.Generator().manual_seed(7)
        )
        for _ in range(2)
    ]
    assert torch.equal(runs[0][0], runs[1][0])
    assert torch.equal(runs[0][1], runs[1][1])


def test_build_crop_library_reads_pack_manifests(tmp_path):
    from PIL import Image

    pack = tmp_path / "pack"
    pack.mkdir()
    image = _holed([(60.0, 60.0)])
    Image.fromarray((image * 255).byte().permute(1, 2, 0).numpy()).save(pack / "a.png")
    (pack / "manifest.json").write_text(
        json.dumps(
            {
                "items": [
                    {
                        "id": "a",
                        "group": "g",
                        "face_type": "real-single",
                        "image": "a.png",
                        "holes_px": [[60.0, 60.0]],
                    }
                ]
            }
        )
    )
    # 512-px items have 11.9-px holes; this 128-px stand-in scales down.
    assert hole_diameter_for_pack_item(
        {"face_type": "real-single"}, 512
    ) == pytest.approx(11.9, abs=0.05)
    assert hole_diameter_for_pack_item(
        {"face_type": "real-spot"}, 512
    ) == pytest.approx(23.8, abs=0.05)
    library = build_crop_library([pack / "manifest.json"])
    assert all(isinstance(c, HoleCrop) and c.source == "g" for c in library)


def test_arrows_cover_other_holes_and_keep_entries_visible():
    image = _paper()
    entries = torch.tensor([[30.0, 64.0]])
    others = torch.tensor([[30.0, 64.0 + 0.0], [100.0, 10.0]])
    generator = torch.Generator().manual_seed(3)
    out, kept, kept_entries = paint_arrows(
        image, entries, others, DIAMETER, generator
    )
    assert out.shape == image.shape
    assert not torch.equal(out, _paper())
    assert out.min() >= 0 and out.max() <= 1
    assert [100.0, 10.0] in kept.tolist()  # far from any shaft
    assert [30.0, 64.0] not in kept.tolist()  # under the shaft's root
    assert kept_entries.tolist() == [[30.0, 64.0]]  # own arrow is fine


def test_arrows_drop_entry_points_covered_by_a_different_arrow():
    entries = torch.tensor(
        [[40.0, 64.0], [70.0, 64.0], [100.0, 64.0], [55.0, 90.0], [55.0, 40.0]]
    )
    _, _, kept_entries = paint_arrows(
        _paper(),
        entries,
        torch.empty(0, 2),
        DIAMETER,
        torch.Generator().manual_seed(0),
    )
    # Later shafts/fletching cover the first two entries. The entries
    # are not re-added just because each has an arrow of its own.
    assert [40.0, 64.0] not in kept_entries.tolist()
    assert [70.0, 64.0] not in kept_entries.tolist()
    assert [100.0, 64.0] in kept_entries.tolist()


def test_arrows_are_deterministic_for_a_seed():
    entries = torch.tensor([[40.0, 40.0], [80.0, 70.0]])
    runs = [
        paint_arrows(
            _paper(),
            entries,
            torch.empty(0, 2),
            DIAMETER,
            torch.Generator().manual_seed(5),
        )[0]
        for _ in range(2)
    ]
    assert torch.equal(runs[0], runs[1])


def test_scale_synthetic_keeps_centres_three_diameters_apart():
    dataset = ArrowScaleSynthetic(
        24, faces=("40",), holes_range=(2, 16), seed=11
    )
    diameter = 512 * 9.3 / (40 * 10)
    for index in range(len(dataset)):
        _, centers, _ = dataset[index]
        points = centers.tolist()
        for i, (x, y) in enumerate(points):
            for other_x, other_y in points[i + 1 :]:
                assert math.hypot(x - other_x, y - other_y) >= 3 * diameter - 1e-4


def test_scale_synthetic_uses_pasted_holes_and_arrows_with_exact_labels():
    crops = extract_hole_crops(
        _holed([(40.0, 40.0)], value=0.95), [[40.0, 40.0]], DIAMETER
    )
    plain = ArrowScaleSynthetic(4, faces=("40",), seed=1)
    pasted = ArrowScaleSynthetic(
        4,
        faces=("40",),
        seed=1,
        hole_crops=crops,
        hole_crop_tolerance=1.0,
        arrows_share=1.0,
    )
    for index in range(4):
        image, centers, label = pasted[index]
        assert image.shape == (3, 512, 512)
        assert centers.ndim == 2 and centers.shape[1] == 2
        assert label == "synthetic-40cm"
        assert (centers >= 0).all() and (centers <= 511).all()
        again, same, _ = pasted[index]
        assert torch.equal(image, again) and torch.equal(centers, same)
        assert not torch.equal(image, plain[index][0])
