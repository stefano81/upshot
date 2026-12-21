"""Synthetic-generator tests: contracts, label exactness, and
determinism."""

import pytest
import torch

from data.synthetic import (
    ArrowSynthetic,
    RimSynthetic,
    SheetSynthetic,
    _apply_h,
    paint_face,
    paint_sheet,
    sheet_spot_centers,
)


def test_paint_face_zone_colors() -> None:
    face = paint_face(256)
    center = (256 - 1) / 2
    # Gold at the center, white at the rim's inner edge, boss corner.
    gold = face[:, int(center), int(center)]
    assert torch.allclose(gold, torch.tensor([255, 214, 10]) / 255, atol=0.01)
    rim = face[:, int(center), int(center + 0.95 * center)]
    assert torch.allclose(rim, torch.tensor([248, 248, 242]) / 255, atol=0.01)
    corner = face[:, 0, 0]
    assert torch.allclose(corner, torch.tensor([112, 102, 92]) / 255, atol=0.01)


def test_arrow_synthetic_contract() -> None:
    # No impulse noise here: the hole-punch check must see the hole
    # pixels, not salt landing on them (impulse application has its
    # own test below).
    dataset = ArrowSynthetic(length=4, size=256)
    for index in range(len(dataset)):
        image, centers = dataset[index]
        assert image.shape == (3, 256, 256)
        assert image.min() >= 0.0 and image.max() <= 1.0
        assert centers.shape[1] == 2
        assert (centers >= 0).all() and (centers <= 255).all()
        # Each hole is punched: it differs from the zone it sits on
        # (dark on light zones, light boss-through on the black zone).
        center = (256 - 1) / 2
        for x, y in centers.tolist():
            radial = ((x - center) ** 2 + (y - center) ** 2) ** 0.5 / center
            value = 10 - min(9, int(radial * 10))
            if 3 <= value <= 4:
                zone_color = torch.tensor([24, 24, 24]) / 255
            else:
                zone = [
                    (255, 214, 10), (255, 214, 10), (227, 28, 35),
                    (227, 28, 35), (0, 158, 224), (0, 158, 224),
                    (24, 24, 24), (24, 24, 24), (248, 248, 242),
                    (248, 248, 242),
                ][10 - value]
                zone_color = torch.tensor(zone) / 255
            hole = image[:, int(y), int(x)]
            assert (hole - zone_color).abs().max() > 0.15


def test_arrow_synthetic_deterministic() -> None:
    dataset = ArrowSynthetic(length=2, size=192)
    image_a, centers_a = dataset[0]
    image_b, centers_b = dataset[0]
    assert torch.equal(image_a, image_b)
    assert torch.equal(centers_a, centers_b)


def test_arrow_synthetic_impulse_applied() -> None:
    clean = ArrowSynthetic(length=2, size=192)
    noisy = ArrowSynthetic(length=2, size=192, impulse_share=0.2)
    assert not torch.equal(clean[0][0], noisy[0][0])


def test_arrow_synthetic_impulse_range_varies_per_image() -> None:
    # The per-image share: deterministic per index, applied on every
    # image in the range, and actually VARYING — the flip fraction
    # (a proxy for the drawn share) differs across indices.
    clean = ArrowSynthetic(length=4, size=192)
    ranged = ArrowSynthetic(length=4, size=192, impulse_share_range=(0.02, 0.2))
    flips = []
    for index in range(len(ranged)):
        image_a, _ = ranged[index]
        image_b, _ = ranged[index]
        assert torch.equal(image_a, image_b)
        assert not torch.equal(clean[index][0], image_a)
        flipped = (image_a != clean[index][0]).any(dim=0).float().mean()
        flips.append(float(flipped))
    assert max(flips) - min(flips) > 0.01


def test_arrow_synthetic_rejects_bad_impulse_range() -> None:
    with pytest.raises(ValueError, match="impulse_share_range"):
        ArrowSynthetic(length=1, size=192, impulse_share_range=(0.2, 0.02))


def test_rim_synthetic_contract() -> None:
    dataset = RimSynthetic(length=6, canvas=256, face_size_range=(120, 200))
    for index in range(len(dataset)):
        scene, keypoints = dataset[index]
        assert scene.shape == (3, 256, 256)
        assert keypoints.shape == (4, 2)
        # Inside the canvas (the quad is fitted) and ordered.
        assert keypoints.min() >= 0.0 and keypoints.max() <= 1.0
        top, right, bottom, left = keypoints
        assert top[1] < bottom[1]
        assert right[0] > left[0]
        # The face is actually in the scene: gold pixels present
        # (a 120 px face's gold zone is ~0.4% of the canvas).
        gold = (
            (scene[0] > 0.75)
            & (scene[1] > 0.7)
            & (scene[2] < 0.25)
        )
        assert gold.float().mean() > 0.002


def test_rim_synthetic_deterministic() -> None:
    dataset = RimSynthetic(length=2, canvas=192, face_size_range=(100, 140))
    scene_a, keypoints_a = dataset[1]
    scene_b, keypoints_b = dataset[1]
    assert torch.equal(scene_a, scene_b)
    assert torch.equal(keypoints_a, keypoints_b)


def _fit_homography(src: torch.Tensor, dst: torch.Tensor) -> torch.Tensor:
    """Least-squares homography (h[2, 2] = 1) from N ≥ 4 pairs —
    the exactness probe: if the labels are truly ONE homography of
    the known template, the fit leaves no residual."""
    rows, values = [], []
    for (x, y), (u, v) in zip(src.tolist(), dst.tolist()):
        rows.append([x, y, 1, 0, 0, 0, -u * x, -u * y])
        values.append(u)
        rows.append([0, 0, 0, x, y, 1, -v * x, -v * y])
        values.append(v)
    solution = torch.linalg.lstsq(
        torch.tensor(rows), torch.tensor(values)
    ).solution
    return torch.cat([solution, torch.tensor([1.0])]).reshape(3, 3)


def _sheet_template(arrangement: str) -> torch.Tensor:
    """The printed layout's twelve rim points at rim radius 1 —
    spot-major, top/right/bottom/left within each spot."""
    template = []
    for cx, cy in sheet_spot_centers(arrangement):
        template += [
            [cx, cy - 1],
            [cx + 1, cy],
            [cx, cy + 1],
            [cx - 1, cy],
        ]
    return torch.tensor(template)


def test_paint_sheet_zone_colors() -> None:
    gold = torch.tensor([255, 214, 10]) / 255
    red = torch.tensor([227, 28, 35]) / 255
    blue = torch.tensor([0, 158, 224]) / 255
    for arrangement in ("vertical", "triangular"):
        sheet, centers = paint_sheet(121, arrangement)
        height, width = sheet.shape[-2:]
        rim = (121 - 1) / 2
        # Paper in the corners — the margin keeps the spots clear.
        assert torch.allclose(
            sheet[:, 0, 0], torch.tensor([248, 248, 242]) / 255, atol=0.01
        )
        # The printed spacing: centers 2.1 rim radii apart (the
        # vertical sheet's outer pair 4.2), rims nearly touching.
        for i, j in ((0, 1), (1, 2), (0, 2)):
            distance = float((centers[i] - centers[j]).norm())
            if arrangement == "vertical" and (i, j) == (0, 2):
                assert abs(distance - 4.2 * rim) < 0.01
            else:
                assert abs(distance - 2.1 * rim) < 0.01
        ys, xs = torch.meshgrid(
            torch.arange(height, dtype=torch.float32),
            torch.arange(width, dtype=torch.float32),
            indexing="ij",
        )
        for cx, cy in centers.tolist():
            # Zone samples along +x: gold center, red mid-band,
            # blue rim — the 5-zone layout.
            assert torch.allclose(sheet[:, int(cy), int(cx)], gold, atol=0.01)
            assert torch.allclose(
                sheet[:, int(cy), int(cx + 0.6 * rim)], red, atol=0.01
            )
            assert torch.allclose(
                sheet[:, int(cy), int(cx + 0.9 * rim)], blue, atol=0.01
            )
            # Per-spot zone shares of the disc: the 5-zone layout's
            # area fractions (0.4² gold, 0.8²−0.4² red, rest blue).
            dist = torch.sqrt((xs - cx) ** 2 + (ys - cy) ** 2)
            disc = dist <= rim
            for color, expected in ((gold, 0.16), (red, 0.48), (blue, 0.36)):
                match = (
                    (sheet - color.reshape(3, 1, 1)).abs().max(dim=0).values
                    < 0.01
                )
                share = (match & disc).float().sum() / disc.float().sum()
                assert abs(float(share) - expected) < 0.04


def test_sheet_synthetic_contract() -> None:
    # Both arrangements (forced) plus the default mixed pick, at
    # varied scales, rotations and warps.
    shared = dict(
        length=4, canvas=256, spot_size_range=(70, 130),
        rotation_deg=30.0, keystone=0.2,
    )
    configs = [
        SheetSynthetic(arrangements=("vertical",), **shared),
        SheetSynthetic(arrangements=("triangular",), **shared),
        SheetSynthetic(**shared),
    ]
    for dataset in configs:
        for index in range(len(dataset)):
            scene, keypoints = dataset[index]
            assert scene.shape == (3, 256, 256)
            assert scene.min() >= 0.0 and scene.max() <= 1.0
            assert keypoints.shape == (3, 4, 2)
            assert keypoints.min() >= 0.0 and keypoints.max() <= 1.0
            for top, right, bottom, left in keypoints:
                assert top[1] < bottom[1]
                assert right[0] > left[0]
                # The label center lands on the spot's gold: labels
                # and pixels agree, all three spots present.
                center_x = (top[0] + bottom[0]) / 2
                center_y = (top[1] + bottom[1]) / 2
                radius_px = float((top - bottom).norm()) / 2 * 255
                k = max(2, int(0.25 * radius_px))
                x, y = int(center_x * 255), int(center_y * 255)
                window = scene[:, y - k : y + k + 1, x - k : x + k + 1]
                gold = (
                    (window[0] > 0.75)
                    & (window[1] > 0.7)
                    & (window[2] < 0.25)
                )
                assert float(gold.float().mean()) > 0.3
            # The sheet is actually in the scene: gold pixels.
            gold = (scene[0] > 0.75) & (scene[1] > 0.7) & (scene[2] < 0.25)
            assert float(gold.float().mean()) > 0.002


def test_sheet_synthetic_labels_exact_under_keystone() -> None:
    # The construction's claim: all twelve labels are ONE
    # homography of the printed template, so a least-squares fit
    # over them leaves no residual — keystone included, where no
    # bbox-derived label could be.
    for arrangement in ("vertical", "triangular"):
        template = _sheet_template(arrangement)
        dataset = SheetSynthetic(
            length=3,
            canvas=192,
            spot_size_range=(90, 120),
            arrangements=(arrangement,),
        )
        for index in range(len(dataset)):
            _, keypoints = dataset[index]
            fitted = _fit_homography(template, keypoints.reshape(12, 2))
            mapped = _apply_h(fitted, template)
            error = (mapped - keypoints.reshape(12, 2)).abs().max()
            assert float(error) < 1e-4


def test_sheet_synthetic_no_warp_geometry() -> None:
    # Rotation and keystone off → the scene map is a similarity, so
    # the printed geometry survives verbatim in the labels: equal
    # spot radii, 2.1-radii spacing, the column straight, the
    # triangle equilateral and apex-up.
    for arrangement in ("vertical", "triangular"):
        dataset = SheetSynthetic(
            length=2,
            canvas=256,
            spot_size_range=(80, 100),
            rotation_deg=0.0,
            keystone=0.0,
            arrangements=(arrangement,),
        )
        for index in range(len(dataset)):
            _, keypoints = dataset[index]
            centers = (keypoints[:, 0] + keypoints[:, 2]) / 2
            radius = (keypoints[:, 0] - keypoints[:, 2]).norm(dim=-1) / 2
            assert float(radius.min()) > 0.05
            assert torch.allclose(radius, radius[0], atol=1e-4)
            for i, j in ((0, 1), (1, 2), (0, 2)):
                distance = float((centers[i] - centers[j]).norm())
                if arrangement == "vertical" and (i, j) == (0, 2):
                    assert abs(distance / float(radius[i]) - 4.2) < 1e-3
                else:
                    assert abs(distance / float(radius[i]) - 2.1) < 1e-3
            if arrangement == "vertical":
                along = centers[1] - centers[0]
                across = centers[2] - centers[0]
                cross = along[0] * across[1] - along[1] * across[0]
                assert abs(float(cross)) < 1e-3
                assert centers[0][1] < centers[1][1] < centers[2][1]
            else:
                assert centers[0][1] < centers[1][1]  # apex topmost
                assert centers[0][1] < centers[2][1]
                assert centers[1][0] < centers[2][0]  # base left → right


def test_sheet_synthetic_deterministic() -> None:
    dataset = SheetSynthetic(length=2, canvas=192, spot_size_range=(80, 100))
    scene_a, keypoints_a = dataset[1]
    scene_b, keypoints_b = dataset[1]
    assert torch.equal(scene_a, scene_b)
    assert torch.equal(keypoints_a, keypoints_b)


def test_sheet_synthetic_rejects_unknown_arrangement() -> None:
    with pytest.raises(ValueError, match="unknown spot arrangement"):
        SheetSynthetic(length=1, arrangements=("diagonal",))
