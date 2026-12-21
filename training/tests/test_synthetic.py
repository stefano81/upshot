"""Synthetic-generator tests: contracts, label exactness, and
determinism."""

import math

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
    warped_rim_extremes,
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


def _map_points(h: torch.Tensor, points: torch.Tensor) -> torch.Tensor:
    """(N, 2) float64 points through h, float64 end to end — the
    exactness probes need better than label float32."""
    hom = torch.cat(
        [points, torch.ones(len(points), 1, dtype=torch.float64)], dim=1
    ) @ h.double().T
    return hom[:, :2] / hom[:, 2:3]


def _similarity(scale: float, tx: float, ty: float) -> torch.Tensor:
    return torch.tensor(
        [[scale, 0.0, tx], [0.0, scale, ty], [0.0, 0.0, 1.0]]
    )


def _rotation_about(
    angle_deg: float, center: tuple[float, float], scale: float = 1.0
) -> torch.Tensor:
    """Rotation by ``angle_deg`` about ``center`` (source pixels),
    then a uniform scale — a similarity with no translation."""
    angle = math.radians(angle_deg)
    cos, sin = math.cos(angle), math.sin(angle)
    cx, cy = center
    return torch.tensor(
        [
            [scale * cos, -scale * sin, cx - scale * (cos * cx - sin * cy)],
            [scale * sin, scale * cos, cy - scale * (sin * cx + cos * cy)],
            [0.0, 0.0, 1.0],
        ]
    )


def _canonical_rim(center: float) -> torch.Tensor:
    """The face-frame rim points (top, right, bottom, left) for a
    face of size 2·center + 1."""
    return torch.tensor(
        [
            [center, 0.0],
            [2 * center, center],
            [center, 2 * center],
            [0.0, center],
        ]
    )


def test_warped_rim_extremes_no_warp_matches_canonical() -> None:
    # A pure scale+translate warp: the photo-frame extremes ARE the
    # canonical rim points mapped through h — the conventions
    # coincide exactly when nothing rotates.
    center = 127.5
    h = _similarity(1.7, 40.0, 65.0)
    extremes = warped_rim_extremes(h, (center, center), center)
    assert torch.allclose(
        extremes, _apply_h(h, _canonical_rim(center)), atol=1e-3
    )


def test_warped_rim_extremes_quarter_turns_relabel_canonical() -> None:
    # Pure rotations permute the canonical cross into photo order:
    # the points are the rotated canonical points, only the labeling
    # follows the photo frame. At +90° the old left becomes the new
    # top; at 180° top and bottom swap; at −90° the old right does.
    center = 99.5
    canonical = _canonical_rim(center)
    for angle, permutation in (
        (90.0, (3, 0, 1, 2)),
        (180.0, (2, 3, 0, 1)),
        (-90.0, (1, 2, 3, 0)),
    ):
        h = _rotation_about(angle, (center, center), scale=1.3)
        extremes = warped_rim_extremes(h, (center, center), center)
        rotated = _apply_h(h, canonical)
        assert torch.allclose(
            extremes, rotated[list(permutation)], atol=1e-3
        ), f"angle {angle}"


def _jittered_homography(
    generator: torch.Generator,
    face_size: int,
    canvas: int,
    rotation_deg: float,
    keystone: float,
) -> torch.Tensor:
    """The RimSynthetic dst-quad construction, verbatim, for warps
    the exactness probe can draw repeatedly."""
    from data.synthetic import _fit_quad, _homography_from_pairs

    cx = 0.3 * canvas + float(torch.rand(1, generator=generator)) * 0.4 * canvas
    cy = 0.3 * canvas + float(torch.rand(1, generator=generator)) * 0.4 * canvas
    half = face_size / 2
    angle = math.radians(
        -rotation_deg + float(torch.rand(1, generator=generator)) * 2 * rotation_deg
    )
    cos, sin = math.cos(angle), math.sin(angle)
    dst = []
    for dx, dy in [(-half, -half), (half, -half), (half, half), (-half, half)]:
        jx = (
            -keystone + float(torch.rand(1, generator=generator)) * 2 * keystone
        ) * face_size
        jy = (
            -keystone + float(torch.rand(1, generator=generator)) * 2 * keystone
        ) * face_size
        dst.append([cx + cos * dx - sin * dy + jx, cy + sin * dx + cos * dy + jy])
    src = torch.tensor(
        [
            [0.0, 0.0],
            [float(face_size - 1), 0.0],
            [float(face_size - 1), float(face_size - 1)],
            [0.0, float(face_size - 1)],
        ]
    )
    return _homography_from_pairs(
        src, _fit_quad(torch.tensor(dst), canvas)
    )


def test_warped_rim_extremes_exact_under_projective_warp() -> None:
    # Generator-like warps (rotation + keystone): each extreme
    # back-maps ONTO the rim circle (they are rim points), and a
    # dense sampling of the warped circle never crosses their
    # bounds and lands within a whisker of them — they are THE
    # extremes, not merely nearby points.
    generator = torch.Generator().manual_seed(7)
    face_size, canvas = 320, 512
    center = (face_size - 1) / 2
    for _ in range(4):
        h = _jittered_homography(generator, face_size, canvas, 20.0, 0.15)
        extremes = warped_rim_extremes(h, (center, center), center).double()
        # On the rim: the radial error after mapping back.
        back = _map_points(torch.linalg.inv(h.double()), extremes)
        radial = (back - torch.tensor([center, center])).norm(dim=1) - center
        assert float(radial.abs().max()) < 1e-3
        # Bounding: a million-point sampling of the warped rim.
        theta = torch.linspace(0, 2 * math.pi, 1_000_001, dtype=torch.float64)[:-1]
        rim = torch.stack(
            [
                center + center * torch.cos(theta),
                center + center * torch.sin(theta),
            ],
            dim=1,
        )
        mapped = _map_points(h, rim)
        top, right, bottom, left = extremes
        assert float(mapped[:, 1].min() - top[1]) < 1e-3
        assert float(mapped[:, 1].min() - top[1]) > -1e-3
        assert float(mapped[:, 0].max() - right[0]) > -1e-3
        assert float(mapped[:, 0].max() - right[0]) < 1e-3
        assert float(mapped[:, 1].max() - bottom[1]) < 1e-3
        assert float(mapped[:, 1].max() - bottom[1]) > -1e-3
        assert float(mapped[:, 0].min() - left[0]) > -1e-3
        assert float(mapped[:, 0].min() - left[0]) < 1e-3
        # The sampled extremes sit within a whisker of the analytic
        # points (the sampling's angular resolution is ~6e-6 rad).
        nearest = {
            "top": mapped[int(mapped[:, 1].argmin())],
            "right": mapped[int(mapped[:, 0].argmax())],
            "bottom": mapped[int(mapped[:, 1].argmax())],
            "left": mapped[int(mapped[:, 0].argmin())],
        }
        for point, name in zip(extremes, ("top", "right", "bottom", "left")):
            assert float((nearest[name] - point).norm()) < 0.05


def test_warped_rim_extremes_rejects_horizon_crossing() -> None:
    # A warp whose vanishing line (x = 110 here) cuts the rim circle
    # (center 100, radius 50) bends it past a horizon: no photo-frame
    # extremes exist, and the solver must say so instead of
    # inventing labels.
    center, radius = 100.0, 50.0
    crossed = torch.tensor(
        [[1.0, 0.0, 0.0], [0.0, 1.0, 0.0], [-1.0 / 110.0, 0.0, 1.0]]
    )
    with pytest.raises(ValueError, match="horizon"):
        warped_rim_extremes(crossed, (center, center), radius)
    # Just clear of the circle (vanishing line at x = 200): the rim
    # stays a proper, if strongly eccentric, ellipse.
    clear = torch.tensor(
        [[1.0, 0.0, 0.0], [0.0, 1.0, 0.0], [-1.0 / 200.0, 0.0, 1.0]]
    )
    extremes = warped_rim_extremes(clear, (center, center), radius)
    top, right, bottom, left = extremes
    assert top[1] < bottom[1]
    assert left[0] < right[0]


@pytest.mark.parametrize(
    "rotation_deg", [0.0, 30.0], ids=["zero-warp", "rotated"]
)
def test_rim_synthetic_labels_photo_frame(rotation_deg: float) -> None:
    # Keystone off: the warped rim is a CIRCLE, so the photo-frame
    # extremes form an exactly axis-aligned, equal-arm cross. The
    # old convention (canonical points through h) would tilt the
    # cross by the drawn rotation — at zero warp the two coincide,
    # which is why the existing label checks survive the relabel.
    dataset = RimSynthetic(
        length=6,
        canvas=256,
        face_size_range=(120, 180),
        rotation_deg=rotation_deg,
        keystone=0.0,
    )
    for index in range(len(dataset)):
        scene, keypoints = dataset[index]
        top, right, bottom, left = keypoints * 255
        assert float((top[0] - bottom[0]).abs()) < 1e-2
        assert float((right[1] - left[1]).abs()) < 1e-2
        center = (top + bottom) / 2
        assert float(((right + left) / 2 - center).abs().max()) < 1e-2
        arms = torch.stack(
            [
                (top - center).norm(),
                (right - center).norm(),
                (bottom - center).norm(),
                (left - center).norm(),
            ]
        )
        assert float(arms.max() - arms.min()) < 1e-2
        # The label center lands on the face's gold: labels and
        # pixels agree.
        x, y = int(center[0]), int(center[1])
        k = max(2, int(0.2 * float(arms.mean())))
        window = scene[:, y - k : y + k + 1, x - k : x + k + 1]
        gold = (window[0] > 0.75) & (window[1] > 0.7) & (window[2] < 0.25)
        assert float(gold.float().mean()) > 0.3


def test_rim_synthetic_labels_track_keystone_extremes() -> None:
    # With keystone on, the warped rim is an ellipse: the extremes
    # still bound it (top is the topmost rim point), the cross stays
    # photo-ordered, and the label center still lands on the gold.
    dataset = RimSynthetic(
        length=4,
        canvas=256,
        face_size_range=(120, 180),
        rotation_deg=20.0,
        keystone=0.15,
    )
    for index in range(len(dataset)):
        scene, keypoints = dataset[index]
        top, right, bottom, left = keypoints * 255
        assert top[1] < bottom[1]
        assert left[0] < right[0]
        center = (top + bottom) / 2
        x, y = int(center[0]), int(center[1])
        radius = float((top - bottom).norm()) / 2
        k = max(2, int(0.2 * radius))
        window = scene[:, y - k : y + k + 1, x - k : x + k + 1]
        gold = (window[0] > 0.75) & (window[1] > 0.7) & (window[2] < 0.25)
        assert float(gold.float().mean()) > 0.3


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
