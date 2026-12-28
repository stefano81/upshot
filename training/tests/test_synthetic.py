"""Synthetic-generator tests: contracts, label exactness, and
determinism."""

import math

import pytest
import torch

from data.synthetic import (
    ArrowSynthetic,
    RingPointsSynthetic,
    RimSynthetic,
    SheetSynthetic,
    _apply_h,
    _HOLE_DARK,
    _HOLE_LIGHT,
    _ZONE_COLORS,
    paint_face,
    paint_sheet,
    paint_tear,
    warped_rim_extremes,
)

_PAPER = torch.tensor([248, 248, 242]) / 255
_BOSS = torch.tensor([112, 102, 92]) / 255


def _face_zones(image: torch.Tensor) -> int:
    """5 or 10: the image's zone count, classified from the outer
    annulus — 5-zone spots paint blue there (their zone 6), 40 cm
    faces white (zones 2–1)."""
    size = image.shape[-1]
    center = (size - 1) / 2
    ys, xs = torch.meshgrid(
        torch.arange(size, dtype=torch.float32),
        torch.arange(size, dtype=torch.float32),
        indexing="ij",
    )
    radius = torch.sqrt((xs - center) ** 2 + (ys - center) ** 2) / center
    annulus = (radius >= 0.85) & (radius <= 0.95)
    blue = (image[2] > 0.7) & (image[1] < 0.75) & (image[0] < 0.4)
    return 5 if float(blue[annulus].float().mean()) > 0.5 else 10


def _assert_hole_visible(image: torch.Tensor, x: float, y: float) -> None:
    """The contract every negative must respect: a labeled hole is
    punched — some pixel in the 5×5 window around its center sits
    within tolerance of the hole color its zone dictates (dark, or
    light boss-through on a black zone)."""
    size = image.shape[-1]
    zones = _face_zones(image)
    center = (size - 1) / 2
    radial = math.hypot(x - center, y - center) / center
    ring = min(zones - 1, int(radial * zones))
    if _ZONE_COLORS[ring] == (24, 24, 24):
        hole_color = _HOLE_LIGHT
    else:
        hole_color = _HOLE_DARK
    expected = torch.tensor(hole_color) / 255
    xi, yi = int(x), int(y)
    x0, x1 = max(0, xi - 2), min(size, xi + 3)
    y0, y1 = max(0, yi - 2), min(size, yi + 3)
    window = image[:, y0:y1, x0:x1]
    closest = (window - expected.reshape(3, 1, 1)).abs().amax(dim=0).min()
    assert float(closest) < 0.15, (
        f"hole at ({x:.1f}, {y:.1f}) not punched: no pixel in its 5×5 "
        f"window within 0.15 of the hole color {hole_color}"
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
    # own test below). The default mix spans both face types.
    dataset = ArrowSynthetic(length=8, size=256)
    for index in range(len(dataset)):
        image, centers = dataset[index]
        assert image.shape == (3, 256, 256)
        assert image.min() >= 0.0 and image.max() <= 1.0
        assert centers.shape[1] == 2
        assert (centers >= 0).all() and (centers <= 255).all()
        # Each hole is punched: dark on the light zones, light
        # boss-through on the black zone — at either face type's
        # zone table.
        for x, y in centers.tolist():
            _assert_hole_visible(image, x, y)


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


@pytest.mark.parametrize(
    "share_name", ["spot_share", "tear_share", "linebreaker_share"]
)
def test_arrow_synthetic_rejects_bad_share(share_name: str) -> None:
    with pytest.raises(ValueError, match=share_name):
        ArrowSynthetic(length=1, size=192, **{share_name: 1.5})


def test_arrow_synthetic_spot_variant_painting() -> None:
    # The 5-zone spot face: paint_face's rule at zones=5 — gold to
    # 0.4, red to 0.8, blue to the rim — with the SHEET'S PAPER
    # beyond the rim, not the 40 cm face's boss.
    dataset = ArrowSynthetic(
        length=4,
        size=256,
        spot_share=1.0,
        crease_share=0.0,
        tear_share=0.0,
        linebreaker_share=0.0,
    )
    gold = torch.tensor([255, 214, 10]) / 255
    blue = torch.tensor([0, 158, 224]) / 255
    center = (256 - 1) / 2
    for index in range(len(dataset)):
        image, _ = dataset[index]
        # atol 0.02 on the ring sample: the JPEG round-trip's block
        # ringing near the red/blue boundary shifts it a few 1/255s.
        assert torch.allclose(image[:, int(center), int(center)], gold, atol=0.01)
        assert torch.allclose(
            image[:, int(center), int(center + 0.9 * center)], blue, atol=0.02
        )
        assert torch.allclose(image[:, 0, 0], _PAPER, atol=0.01)


def test_arrow_synthetic_spot_hole_scale() -> None:
    # Holes at the spot-face scale: the 9.3 mm shaft against the
    # 20 cm spot (~24 px at 512, ~12 at 256) — twice the 40 cm
    # face's scale. The dark run through each hole's center must
    # clear the 40 cm scale by a wide margin.
    dataset = ArrowSynthetic(
        length=6,
        size=256,
        spot_share=1.0,
        crease_share=0.0,
        tear_share=0.0,
        linebreaker_share=0.0,
    )
    expected = 256 * 9.3 / 200
    for index in range(len(dataset)):
        image, centers = dataset[index]
        gray = image.mean(dim=0)
        for x, y in centers.tolist():
            xi = int(x)
            row = gray[int(y)]
            dark = row < 0.3
            assert bool(dark[xi]), f"hole center not dark at ({x:.1f}, {y:.1f})"
            left = xi
            while left > 0 and bool(dark[left - 1]):
                left -= 1
            right = xi
            while right < 255 and bool(dark[right + 1]):
                right += 1
            assert right - left + 1 >= 0.6 * expected, (
                f"hole at ({x:.1f}, {y:.1f}) runs {right - left + 1} px dark,"
                f" spot scale expects ~{expected:.1f}"
            )


def test_arrow_synthetic_mixes_face_types() -> None:
    # spot_share=0.5 mirrors the real photo mix (~half 3-spots):
    # both face types must appear, corners telling them apart
    # (paper beyond the spot rim, boss beyond the 40 cm rim).
    dataset = ArrowSynthetic(
        length=64,
        size=192,
        spot_share=0.5,
        crease_share=0.0,
        tear_share=0.0,
        linebreaker_share=0.0,
    )
    is_spot = set()
    for index in range(len(dataset)):
        image, _ = dataset[index]
        corner = image[:, 0, 0]
        to_paper = float((corner - _PAPER).abs().max())
        to_boss = float((corner - _BOSS).abs().max())
        assert min(to_paper, to_boss) < 0.05
        is_spot.add(to_paper < to_boss)
    assert is_spot == {True, False}


@pytest.mark.parametrize("spot_share, zones", [(0.0, 10), (1.0, 5)])
def test_arrow_synthetic_linebreaker_on_ring_boundaries(
    spot_share: float, zones: int
) -> None:
    # Every hole straddles a painted ring boundary: its center sits
    # within a jitter of k/zones of the face radius, the rim
    # (k = zones) included — on either face type's ring layout.
    dataset = ArrowSynthetic(
        length=6,
        size=256,
        spot_share=spot_share,
        crease_share=0.0,
        tear_share=0.0,
        linebreaker_share=1.0,
    )
    center = (256 - 1) / 2
    radii = [k * center / zones for k in range(1, zones + 1)]
    holes = 0
    for index in range(len(dataset)):
        _, centers = dataset[index]
        for x, y in centers.tolist():
            distance = math.hypot(x - center, y - center)
            assert min(abs(distance - r) for r in radii) <= 3.0, (
                f"hole at ({x:.1f}, {y:.1f}) is {distance:.1f} px from center,"
                f" on no {zones}-zone ring boundary"
            )
            holes += 1
    assert holes >= 6


def test_arrow_synthetic_holes_visible_under_negatives() -> None:
    # The worst-case stack — every image torn AND creased, every
    # hole a linebreaker — must still punch visible holes: the
    # negatives never eat the positive labels.
    dataset = ArrowSynthetic(
        length=8,
        size=256,
        crease_share=1.0,
        tear_share=1.0,
        linebreaker_share=1.0,
    )
    for index in range(len(dataset)):
        image, centers = dataset[index]
        assert centers.shape[0] >= 2
        for x, y in centers.tolist():
            _assert_hole_visible(image, x, y)


def test_paint_tear_geometry() -> None:
    # On a flat mid-gray canvas the tear's pixels are the only
    # change: an elongated gash — mid-9-to-mid-9 long, X-circle
    # wide — with high-contrast content (a dark core AND a light
    # torn-paper flap).
    size = 256
    for seed in range(6):
        generator = torch.Generator().manual_seed(seed)
        base = torch.full((3, size, size), 0.5)
        torn = paint_tear(base.clone(), generator)
        delta = (torn - base).mean(dim=0)
        mask = (torn - base).abs().amax(dim=0) > 0.08
        assert bool(mask.any())
        assert bool((delta[mask] < -0.15).any()), "no dark core"
        assert bool((delta[mask] > 0.15).any()), "no light flap"
        coords = torch.nonzero(mask).float()
        centered = coords - coords.mean(dim=0)
        _, _, vh = torch.linalg.svd(centered, full_matrices=False)
        along = centered @ vh[0]
        across = centered @ vh[1]

        def span(values: torch.Tensor) -> float:
            return float(values.max() - values.min())

        radius = (size - 1) / 2
        assert span(along) >= 0.5 * radius, "tear too short"
        assert span(across) <= 0.5 * radius, "tear too wide"
        assert span(along) >= 1.8 * span(across), "tear not elongated"
        assert span(across) >= 0.05 * size, "tear degenerately thin"


def test_paint_tear_rim_crossing_share() -> None:
    # A share of tears crosses the face rim (changed pixels beyond
    # the rim radius): rim-adjacent suppression evidence, not just
    # central tears.
    size = 256
    center = (size - 1) / 2
    crossed = 0
    trials = 40
    for seed in range(trials):
        generator = torch.Generator().manual_seed(1000 + seed)
        base = paint_face(size)
        torn = paint_tear(base.clone(), generator)
        mask = (torn - base).abs().amax(dim=0) > 0.08
        coords = torch.nonzero(mask).float()
        radii = torch.hypot(coords[:, 1] - center, coords[:, 0] - center)
        if bool((radii > center).any()):
            crossed += 1
    share = crossed / trials
    assert 0.1 < share < 0.6, f"rim-crossing share {share:.2f} out of range"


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


def test_sheet_synthetic_labels_photo_frame() -> None:
    # The convention detector (#64's relabel): keystone off, so
    # each warped rim is a CIRCLE — its photo-frame extremes form
    # an exactly axis-aligned, equal-arm cross, whatever the drawn
    # rotation. The OLD convention (canonical rim points through
    # the homography) tilts the cross by the rotation angle, so
    # this test fails on it — at zero warp the two conventions
    # coincide, which is why the no-warp geometry test survives
    # both.
    for arrangement in ("vertical", "triangular"):
        dataset = SheetSynthetic(
            length=4,
            canvas=256,
            spot_size_range=(80, 130),
            rotation_deg=30.0,
            keystone=0.0,
            arrangements=(arrangement,),
        )
        for index in range(len(dataset)):
            scene, keypoints = dataset[index]
            for spot in range(3):
                top, right, bottom, left = keypoints[spot] * 255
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
                # The label center lands on the spot's gold: labels
                # and pixels agree.
                x, y = int(center[0]), int(center[1])
                k = max(2, int(0.2 * float(arms.mean())))
                window = scene[:, y - k : y + k + 1, x - k : x + k + 1]
                gold = (
                    (window[0] > 0.75) & (window[1] > 0.7) & (window[2] < 0.25)
                )
                assert float(gold.float().mean()) > 0.3


def test_sheet_synthetic_labels_exact_under_keystone() -> None:
    # The construction's claim under the photo-frame convention:
    # each spot's four labels are the warped rim's tangent-point
    # extremes (`warped_rim_extremes` — unit-tested exhaustively,
    # shared with RimSynthetic), computed from the same homography
    # the pixels went through. At the dataset level the observable
    # consequences: photo order holds under warp (top above
    # bottom, right right of left), the label center stays on the
    # spot's gold, and the cross is NOT axis-aligned — keystone
    # genuinely tilts the warped rims, and the labels track it.
    for arrangement in ("vertical", "triangular"):
        dataset = SheetSynthetic(
            length=3,
            canvas=256,
            spot_size_range=(90, 130),
            rotation_deg=20.0,
            keystone=0.15,
            arrangements=(arrangement,),
        )
        aligned = 0
        for index in range(len(dataset)):
            scene, keypoints = dataset[index]
            for spot in range(3):
                top, right, bottom, left = keypoints[spot] * 255
                assert top[1] < bottom[1]
                assert right[0] > left[0]
                center = (top + bottom) / 2
                x, y = int(center[0]), int(center[1])
                radius = float((top - bottom).norm()) / 2
                k = max(2, int(0.2 * radius))
                window = scene[:, y - k : y + k + 1, x - k : x + k + 1]
                gold = (
                    (window[0] > 0.75) & (window[1] > 0.7) & (window[2] < 0.25)
                )
                assert float(gold.float().mean()) > 0.3
                if float((top[0] - bottom[0]).abs()) < 1e-2:
                    aligned += 1
        # Keystone tilts: the overwhelming majority of spot crosses
        # are NOT axis-aligned (a canonical-through-h label would
        # keep them tilted differently, a bbox-derived one would
        # not exist at all).
        assert aligned < 3 * 3 * len(dataset)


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


class TestRingPointsSynthetic:
    """#183's M-point ring labels: exact, spread, photo-observable,
    and paired with RimSynthetic's scenes index-for-index."""

    def test_paired_scenes_match_rim_synthetic(self) -> None:
        rim = RimSynthetic(4, seed=3)
        rings = RingPointsSynthetic(4, seed=3)
        for index in range(4):
            scene_rim, _ = rim[index]
            scene_rings, _, _ = rings[index]
            assert torch.equal(scene_rim, scene_rings)

    def test_labels_shape_and_range(self) -> None:
        rings = RingPointsSynthetic(3, seed=0, points_per_ring=6,
                                    inner_radius=0.8)
        scene, points, h = rings[1]
        assert points.shape == (2, 6, 2)
        assert points.dtype == torch.float32
        assert float(points.min()) >= 0.0
        assert float(points.max()) <= 1.0
        assert h.shape == (3, 3)

    def test_labels_are_exactly_on_the_rings(self) -> None:
        # Back-mapped through the unit-normalized ground truth, the
        # rim ring sits at radius 1.0 and the inner ring at
        # inner_radius — to label precision, not approximation.
        rings = RingPointsSynthetic(4, seed=5)
        for index in range(4):
            scene, points, h = rings[index]
            canvas = scene.shape[-1] - 1
            pixels = points.reshape(-1, 2).double() * canvas
            hom = torch.cat(
                [pixels, torch.ones(len(pixels), 1, dtype=torch.float64)],
                dim=1,
            )
            inverse = torch.linalg.inv(h.double())
            back = hom @ inverse.T
            back = back[:, :2] / back[:, 2:3]
            radii = back.norm(dim=1).reshape(2, -1)
            assert float((radii[0] - 1.0).abs().max()) < 1e-4
            assert float((radii[1] - 0.8).abs().max()) < 1e-4

    def test_labels_spread_over_the_ring(self) -> None:
        # Equal photo angles from the conic center: the largest
        # angular gap stays near the even spacing 2π/M (keystone
        # perturbs it, but not by much at the default range).
        rings = RingPointsSynthetic(4, seed=7, points_per_ring=8)
        for index in range(4):
            scene, points, h = rings[index]
            canvas = scene.shape[-1] - 1
            ring = points[0].double() * canvas
            center = ring.mean(dim=0)
            angles = torch.sort(
                torch.atan2(ring[:, 1] - center[1], ring[:, 0] - center[0])
            ).values
            gaps = torch.diff(
                torch.cat([angles, angles[:1] + 2 * math.pi])
            )
            assert float(gaps.max()) < 2.5 * 2 * math.pi / 8

    def test_frontal_scenes_degenerate_to_the_extremes(self) -> None:
        # No rotation, no keystone: the anchor-up ray points ARE
        # the top/right/bottom/left points of the (circular) rim —
        # the convention collapses to the production one.
        rings = RingPointsSynthetic(
            4, seed=9, rotation_deg=0.0, keystone=0.0, points_per_ring=4
        )
        scene, points, h = rings[0]
        scene, h_pixels, face_size = rings._scene_and_warp(0)
        center = (face_size - 1) / 2
        canonical = torch.tensor(
            [[center, 0.0], [2 * center, center],
             [center, 2 * center], [0.0, center]],
            dtype=torch.float32,
        )
        hom = torch.cat([canonical, torch.ones(4, 1)], dim=1) @ h_pixels.T
        mapped = hom[:, :2] / hom[:, 2:3]
        ray = points[0] * (rings.canvas - 1)
        assert float((mapped - ray).abs().max()) < 1e-3

    def test_deterministic_per_index(self) -> None:
        rings = RingPointsSynthetic(2, seed=11)
        scene_a, points_a, h_a = rings[0]
        scene_b, points_b, h_b = rings[0]
        assert torch.equal(scene_a, scene_b)
        assert torch.equal(points_a, points_b)
        assert torch.equal(h_a, h_b)
