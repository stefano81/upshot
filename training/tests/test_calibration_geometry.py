"""The synthetic geometry gate (#182's first deliverable,
docs/CALIBRATION_GEOMETRY.md §8): exact perspective projections of
concentric rings over a tilt/azimuth/distance grid, judging the
cardinal-correspondence convention every current single-face path
uses and the two-ring incidence construction meant to replace it.

What the gate pins:

- The cardinal DLT maps the rim onto the unit circle *exactly* (a
  projectivity between conics is determined by three point-pairs),
  so rim-only evidence is structurally blind to the error it
  causes — while the interior is displaced by up to ~18% of the
  face radius at 45° tilt, the magnitude #66 measured in the field.
- The displacement moves zone assignments over a large share of
  the face disc: the convention's scoring impact, not a cosmetic
  overlay artifact.
- The incidence construction recovers the true transform to solver
  precision from ≥6 ring observations per ring, with exactly one
  unobservable direction (the rotational gauge), which is harmless
  to radial scoring.
- With only the four photo-frame extremes per ring (the current
  label convention), the incidence system admits spurious
  exact-fit branches — solutions that fit the sampled points and
  miss the ring between them — and held-out ring points detect
  them. Design consequence for #183: predict ≥6 points per ring,
  and verify at unsampled angles.
"""

import math

import pytest
import torch

from common.calibration_geometry import (
    CARDINAL,
    cardinal_dlt,
    cardinal_from_points,
    conic_distance,
    conic_pair_rectify,
    fit_conic,
    fit_conic_robust,
    align_gauge,
    fit_incidence,
    fit_with_verification,
    geometric_incidence_residuals,
    incidence_residuals,
    photo_frame_extremes,
    photo_ring_points,
    ring_points,
    ring_radial_error,
    scene_warp,
    zone_area_change,
)

# The grid the gate sweeps: tilt is the dominant error axis, azimuth
# steers it, and camera distance trades error for framing (the
# worked example in CALIBRATION_GEOMETRY.md §2.3). Distance 3
# face-radii is a phone photo of a boss from a reasonable stand.
_TILTS = (10.0, 15.0, 30.0, 45.0)
_AZIMUTHS = (0.0, 22.5, 45.0, 67.5)
_DISTANCE = 3.0


def _observations(
    h: torch.Tensor, radius_outer: float, radius_inner: float, per_ring: int
) -> tuple[torch.Tensor, torch.Tensor]:
    """Ring observations at unknown canonical angles: [per_ring]
    photo points per ring, outer first. For [per_ring] 4 these are
    the photo-frame extremes — the current learned-label and
    manual-tap convention."""
    if per_ring == 4:
        photo = torch.cat(
            [
                photo_frame_extremes(h, radius_outer),
                photo_frame_extremes(h, radius_inner),
            ]
        )
    else:
        photo = torch.cat(
            [
                photo_ring_points(h, radius_outer, per_ring),
                photo_ring_points(h, radius_inner, per_ring, phase=1.1),
            ]
        )
    radii = torch.cat(
        [
            torch.full((per_ring,), radius_outer, dtype=torch.float64),
            torch.full((per_ring,), radius_inner, dtype=torch.float64),
        ]
    )
    return photo, radii


def test_cardinal_preserves_rim_exactly() -> None:
    # The four photo-frame rim extremes paired with the canonical
    # cardinals map the whole rim conic onto the unit circle — a
    # projectivity between conics is determined by three point
    # pairs, and the fourth is consistent. This is why rim-based
    # checks cannot see the convention's error: the rim is the one
    # place the estimate is exact.
    for tilt in _TILTS:
        for azimuth in _AZIMUTHS:
            h = scene_warp(tilt, azimuth, _DISTANCE)
            cardinal = cardinal_dlt(h, [1.0])
            error = ring_radial_error(h, cardinal, 1.0)
            assert float(error.abs().max()) < 5e-4, (tilt, azimuth)


def test_cardinal_interior_displacement_grows_with_tilt() -> None:
    # The interior pays for the rim's exactness: the inner ring is
    # displaced by an amount that grows with tilt, reaching the
    # ~15%-of-radius magnitude #66 field-confirmed at 45°. Closer
    # cameras make it worse (the worked example's distance
    # dependence).
    worst_per_tilt: dict[float, float] = {}
    for tilt in _TILTS:
        worst = 0.0
        for azimuth in _AZIMUTHS:
            h = scene_warp(tilt, azimuth, _DISTANCE)
            cardinal = cardinal_dlt(h, [1.0])
            error = float(ring_radial_error(h, cardinal, 0.6).abs().max())
            worst = max(worst, error)
        worst_per_tilt[tilt] = worst
    assert worst_per_tilt[10.0] > 0.02
    assert worst_per_tilt[30.0] > 0.08
    # The #66 magnitude: a full zone width is 0.1 radius.
    assert worst_per_tilt[45.0] > 0.12
    for nearer, farther in zip(_TILTS, _TILTS[1:]):
        assert worst_per_tilt[farther] > worst_per_tilt[nearer]
    # Distance dependence at fixed tilt: a closer camera, larger
    # displacement.
    errors = []
    for distance in (5.0, 3.0, 2.0):
        h = scene_warp(45.0, 22.5, distance)
        cardinal = cardinal_dlt(h, [1.0])
        errors.append(float(ring_radial_error(h, cardinal, 0.6).abs().max()))
    assert errors[0] < errors[1] < errors[2]


def test_cardinal_zone_area_changes() -> None:
    # The scoring-impact proxy: the share of the face disc whose
    # 10-zone assignment moves under the cardinal estimate. Even at
    # 15° tilt — a mild phone shot — roughly a quarter of the disc
    # changes zone, so zone-boundary arrows mis-score routinely.
    for tilt, minimum in ((15.0, 0.20), (30.0, 0.40), (45.0, 0.50)):
        h = scene_warp(tilt, 22.5, _DISTANCE)
        cardinal = cardinal_dlt(h, [1.0])
        assert zone_area_change(h, cardinal) > minimum, tilt


def test_two_ring_cardinal_baseline_keeps_the_convention_error() -> None:
    # The null hypothesis: adding the inner ring's extremes as four
    # more cardinal correspondences does not remove the convention
    # error — the extra constraints sharpen the same wrong model.
    for tilt, minimum in ((10.0, 0.01), (30.0, 0.05), (45.0, 0.08)):
        h = scene_warp(tilt, 45.0, _DISTANCE)
        baseline = cardinal_dlt(h, [1.0, 0.6])
        error = float(ring_radial_error(h, baseline, 0.6).abs().max())
        assert error > minimum, tilt


def test_incidence_recovers_up_to_gauge() -> None:
    # ≥6 observations per ring at unknown angles: the incidence
    # system's only exact-fit family is the rotational gauge, and
    # the solver (seeded from the cardinal estimate, the production
    # initializer) finds it to solver precision across the grid,
    # for both template inner-ring candidates. Zone assignments do
    # not move.
    for inner in (0.8, 0.6):
        for tilt in _TILTS:
            for azimuth in _AZIMUTHS:
                h = scene_warp(tilt, azimuth, _DISTANCE)
                cardinal = cardinal_dlt(h, [1.0])
                photo, radii = _observations(h, 1.0, inner, per_ring=6)
                fitted, cost = fit_incidence(photo, radii, cardinal)
                assert cost < 1e-12, (inner, tilt, azimuth, cost)
                for radius in (1.0, inner):
                    error = ring_radial_error(h, fitted, radius)
                    assert float(error.abs().max()) < 1e-6, (
                        inner,
                        tilt,
                        azimuth,
                    )
                assert zone_area_change(h, fitted) < 0.005, (
                    inner,
                    tilt,
                    azimuth,
                )


def test_incidence_gauge_is_rotation_only() -> None:
    # The unobservable direction is the face-plane rotation, and it
    # is harmless to radial scoring: composing the true transform
    # with any rotation keeps every ring on itself and every zone
    # assignment fixed. The gauge is presentation-only (overlay
    # orientation), which is why the gate measures recovery with
    # rotation-invariant metrics.
    h = scene_warp(30.0, 22.5, _DISTANCE)
    # The estimators return photo→face transforms; the gauge member
    # is the rotation composed on the face-space output of the true
    # photo→face transform (scene_warp is face→photo, so invert
    # first — see the library's convention note).
    face_from_photo = torch.linalg.inv(h)
    for angle_deg in (17.0, -113.0):
        angle = math.radians(angle_deg)
        rotation = torch.tensor(
            [
                [math.cos(angle), -math.sin(angle), 0.0],
                [math.sin(angle), math.cos(angle), 0.0],
                [0.0, 0.0, 1.0],
            ],
            dtype=torch.float64,
        )
        rotated = rotation @ face_from_photo
        for radius in (1.0, 0.8, 0.6):
            error = ring_radial_error(h, rotated, radius)
            assert float(error.abs().max()) < 1e-9, (angle_deg, radius)
        assert zone_area_change(h, rotated) == 0.0, angle_deg


def test_incidence_jacobian_has_exactly_one_gauge_direction() -> None:
    # On exact data the incidence Jacobian (8 homography
    # parameters, h33 = 1) must be rank 7: exactly one near-zero
    # singular value (the rotation gauge). A second small one means
    # a degenerate or poorly conditioned observation set — the
    # diagnosis the spec asks the gate to provide.
    h = scene_warp(45.0, 22.5, _DISTANCE)
    cardinal = cardinal_dlt(h, [1.0])
    photo, radii = _observations(h, 1.0, 0.6, per_ring=6)
    fitted, _ = fit_incidence(photo, radii, cardinal)
    params = (fitted / fitted[2, 2]).flatten()[:8]
    jacobian = torch.autograd.functional.jacobian(
        lambda p: incidence_residuals(p, photo, radii), params
    )
    values = torch.linalg.svdvals(jacobian)
    # Seven orders of magnitude of spectrum, then the gauge: a gap
    # of many orders between the smallest two values, with the
    # smallest at numerical zero. (The spectrum's absolute spread
    # mixes translation-scale and projective-scale parameters, so
    # the gap — not the ratio to the largest — is the assertion.)
    assert float(values[-1]) < 1e-6 * float(values[-2])
    assert float(values[-1]) < 1e-9 * float(values[0])


def test_sparse_extremes_admit_spurious_branches() -> None:
    # Four photo-frame extremes per ring — the current label
    # convention — do not constrain the incidence system to the
    # gauge family: somewhere on the grid the multi-start solver's
    # best-cost solution is a spurious exact-fit branch that misses
    # the ring between the sampled points. This is the measured
    # reason #183 predicts ≥6 points per ring (or held-out
    # verification), not 4+4.
    worst_error = 0.0
    worst_cost = math.inf
    for tilt in (10.0, 15.0, 20.0, 30.0):
        for azimuth in _AZIMUTHS:
            h = scene_warp(tilt, azimuth, _DISTANCE)
            cardinal = cardinal_dlt(h, [1.0])
            photo, radii = _observations(h, 1.0, 0.6, per_ring=4)
            fitted, cost = fit_incidence(photo, radii, cardinal)
            error = max(
                float(ring_radial_error(h, fitted, 1.0).abs().max()),
                float(ring_radial_error(h, fitted, 0.6).abs().max()),
            )
            if error > worst_error:
                worst_error, worst_cost = error, cost
    # A spurious branch was found: exact at the samples...
    assert worst_cost < 1e-12, worst_cost
    # ...wrong on the ring between them, far above solver noise.
    assert worst_error > 1e-4, worst_error


def test_held_out_ring_points_detect_spurious_branches() -> None:
    # The practical guard: residuals at ring points the fit never
    # saw. A spurious branch fits its samples to machine zero and
    # misses phase-shifted points by orders of magnitude more, so
    # verification at unsampled angles separates branches from the
    # gauge family cheaply — no re-fit needed.
    h = scene_warp(15.0, 0.0, _DISTANCE)
    cardinal = cardinal_dlt(h, [1.0])
    photo, radii = _observations(h, 1.0, 0.6, per_ring=4)
    fitted, cost = fit_incidence(photo, radii, cardinal)
    fitted_residual = float(
        incidence_residuals(
            (fitted / fitted[2, 2]).flatten()[:8], photo, radii
        ).abs().max()
    )
    held_out = torch.cat(
        [
            photo_ring_points(h, 1.0, 8, phase=0.19),
            photo_ring_points(h, 0.6, 8, phase=0.19 + 1.1),
        ]
    )
    held_radii = torch.cat(
        [
            torch.full((8,), 1.0, dtype=torch.float64),
            torch.full((8,), 0.6, dtype=torch.float64),
        ]
    )
    held_residual = float(
        incidence_residuals(
            (fitted / fitted[2, 2]).flatten()[:8], held_out, held_radii
        ).abs().max()
    )
    # Whatever the fit found (branch or truth), the fitted points
    # are satisfied, and any branch shows up at the held-out ones.
    assert fitted_residual < 1e-6
    if float(ring_radial_error(h, fitted, 1.0).abs().max()) > 1e-6:
        assert held_residual > 100 * fitted_residual


def test_cardinal_convention_exact_for_similarity() -> None:
    # The convention is exact when the photo-frame extremes ARE the
    # projected cardinals: pure similarity views (rotation + scale
    # + translation), the regime the manual flow was designed
    # around and the reason the bias went unnoticed.
    for rotation_deg in (0.0, 37.0):
        angle = math.radians(rotation_deg)
        similarity = torch.tensor(
            [
                [250.0 * math.cos(angle), -250.0 * math.sin(angle), 300.0],
                [250.0 * math.sin(angle), 250.0 * math.cos(angle), 200.0],
                [0.0, 0.0, 1.0],
            ],
            dtype=torch.float64,
        )
        cardinal = cardinal_dlt(similarity, [1.0])
        for radius in (1.0, 0.6):
            error = ring_radial_error(similarity, cardinal, radius)
            # Exact up to the float32 label precision of the
            # extremes and the pixel-scale DLT conditioning.
            assert float(error.abs().max()) < 1e-5, (rotation_deg, radius)
        assert zone_area_change(similarity, cardinal) == 0.0


# ---------------------------------------------------------------------------
# The dense reference: two-conic rectification (#182).
# ---------------------------------------------------------------------------


def _conic_observation(
    h: torch.Tensor,
    radius_outer: float,
    radius_inner: float,
    samples: int = 200,
    noise: float = 0.0,
    seed: int = 0,
) -> tuple[torch.Tensor, torch.Tensor]:
    """The two ring conics a perfect (or noisy) edge detector would
    produce: dense ring samples, optionally perturbed with Gaussian
    pixel noise."""
    generator = torch.Generator().manual_seed(seed)
    points = []
    for radius, phase in ((radius_outer, 0.0), (radius_inner, 0.7)):
        sample = photo_ring_points(h, radius, samples, phase=phase)
        if noise > 0:
            sample = sample + noise * torch.randn(
                samples, 2, generator=generator
            )
        points.append(sample)
    return fit_conic(points[0]), fit_conic(points[1])


def test_conic_pair_recovers_exactly() -> None:
    # The stratified construction is exact on noise-free rings: the
    # closed form recovers the true transform across the tilt/
    # azimuth/distance grid and both template inner-ring candidates,
    # with every consistency residual at machine zero. This is the
    # reference the production conic path is validated against.
    for inner in (0.8, 0.6):
        for tilt in (10.0, 25.0, 45.0):
            for azimuth in (0.0, 40.0):
                for distance in (2.0, 5.0):
                    h = scene_warp(tilt, azimuth, distance)
                    outer, inner_conic = _conic_observation(h, 1.0, inner)
                    result = conic_pair_rectify(
                        outer, inner_conic, 1.0, inner
                    )
                    assert result.homography is not None
                    for radius in (1.0, inner):
                        error = ring_radial_error(h, result.homography, radius)
                        assert float(error.abs().max()) < 1e-9, (
                            inner,
                            tilt,
                            azimuth,
                            distance,
                        )
                    assert zone_area_change(h, result.homography) == 0.0
                    assert result.coaxiality_error < 1e-8
                    assert result.center_gap < 1e-8
                    assert abs(result.radius_ratio_error) < 1e-8
                    assert result.eigenvalue_ratio_error < 1e-8


def test_conic_pair_consistency_fires_on_wrong_inner_radius() -> None:
    # The wrong-ring signature: claiming 0.8 where the photo shows
    # 0.6 moves the radius-ratio residual by the full mismatch and
    # the pencil's eigenvalue ratio by its own independent margin —
    # two separate detectors of the same mistake.
    h = scene_warp(30.0, 15.0, _DISTANCE)
    outer, inner_conic = _conic_observation(h, 1.0, 0.6)
    result = conic_pair_rectify(outer, inner_conic, 1.0, 0.8)
    assert result.radius_ratio_error < -0.15
    assert result.eigenvalue_ratio_error > 0.5


def test_conic_pair_consistency_fires_on_swapped_rings() -> None:
    # Passing the inner conic as the outer: co-axiality still holds
    # (the rings are genuinely concentric), so the identity error
    # must be caught by the radius/eigenvalue residuals instead.
    h = scene_warp(30.0, 15.0, _DISTANCE)
    outer, inner_conic = _conic_observation(h, 1.0, 0.6)
    result = conic_pair_rectify(inner_conic, outer, 1.0, 0.6)
    assert result.eigenvalue_ratio_error > 0.5


def test_conic_pair_refuses_non_concentric_rings() -> None:
    # Two circles that are not concentric are not a recoverable
    # ring pair: the construction refuses rather than producing a
    # plausible transform. (A shifted inner circle approximates a
    # mis-detected ring or a different target's ring.)
    h = scene_warp(20.0, 10.0, _DISTANCE)
    shift = torch.tensor(
        [
            [1.0, 0.0, 40.0],
            [0.0, 1.0, 25.0],
            [0.0, 0.0, 1.0],
        ],
        dtype=torch.float64,
    ) @ h
    outer = fit_conic(photo_ring_points(h, 1.0, 200))
    shifted_inner = fit_conic(photo_ring_points(shift, 0.6, 200, phase=0.7))
    result = conic_pair_rectify(outer, shifted_inner, 1.0, 0.6)
    assert result.homography is None


def test_conic_pair_noise() -> None:
    # Realistic edge noise: 0.5-1 px Gaussian on each sample point
    # leaves the closed-form recovery far inside the layout check's
    # tolerance, with consistency residuals small enough to gate on
    # (exact: machine zero; wrong rings: 0.15+; noise: below 0.02).
    h = scene_warp(35.0, 20.0, _DISTANCE)
    for sigma in (0.5, 1.0):
        outer, inner_conic = _conic_observation(
            h, 1.0, 0.6, samples=400, noise=sigma, seed=3
        )
        result = conic_pair_rectify(outer, inner_conic, 1.0, 0.6)
        assert result.homography is not None, sigma
        error = max(
            float(ring_radial_error(h, result.homography, 1.0).abs().max()),
            float(ring_radial_error(h, result.homography, 0.6).abs().max()),
        )
        assert error < 5e-3, sigma
        assert zone_area_change(h, result.homography) < 0.01, sigma
        assert result.coaxiality_error < 0.02, sigma
        assert abs(result.radius_ratio_error) < 0.02, sigma
        assert result.eigenvalue_ratio_error < 0.02, sigma


def test_conic_pair_beats_cardinal_on_zone_impact() -> None:
    # The headline, with noise: at 30 deg tilt and 0.5 px edge
    # noise the conic reference moves under 1% of zone assignments
    # where the cardinal convention moves over 40% — the scoring
    # impact the whole construction exists to remove.
    h = scene_warp(30.0, 22.5, _DISTANCE)
    outer, inner_conic = _conic_observation(
        h, 1.0, 0.6, samples=400, noise=0.5, seed=5
    )
    result = conic_pair_rectify(outer, inner_conic, 1.0, 0.6)
    assert result.homography is not None
    assert zone_area_change(h, result.homography) < 0.01
    cardinal = cardinal_dlt(h, [1.0])
    assert zone_area_change(h, cardinal) > 0.40


def test_fit_conic_rejects_too_few_points() -> None:
    # A conic has five degrees of freedom; fewer points cannot
    # determine one and the fit says so instead of inventing one.
    points = photo_ring_points(scene_warp(30.0, 0.0, _DISTANCE), 1.0, 4)
    with pytest.raises(ValueError):
        fit_conic(points)


# ---------------------------------------------------------------------------
# The robust front-end and the geometric polish (#182).
# ---------------------------------------------------------------------------


def _shaft(
    h: torch.Tensor,
    through_face: tuple[float, float],
    direction_deg: float,
    length_face: float,
    count: int,
    sigma: float,
    seed: int,
) -> torch.Tensor:
    """An arrow shaft's edge evidence: points along a line crossing
    the face — on the ring only where it crosses, off it everywhere
    else. The contamination a real contour detector feeds the
    front-end."""
    from common.calibration_geometry import _map_points

    generator = torch.Generator().manual_seed(seed)
    anchor = _map_points(h, torch.tensor([list(through_face)]))[0]
    angle = math.radians(direction_deg)
    direction = torch.tensor(
        [math.cos(angle), math.sin(angle)], dtype=torch.float64
    )
    extent = (
        torch.linspace(-length_face, length_face, count, dtype=torch.float64)
        * float((h[0, 0] + h[1, 1]).abs() / 2)
    )
    points = anchor + extent[:, None] * direction[None, :]
    return points + sigma * torch.randn(count, 2, generator=generator)


def test_robust_conic_tracks_ring_under_shaft_contamination() -> None:
    # 28% of the evidence is a shaft crossing the ring. The
    # RANSAC-seeded fit tracks the clean ring to the noise scale,
    # and the inlier share reports the contamination rather than
    # hiding it.
    h = scene_warp(35.0, 20.0, _DISTANCE)
    generator = torch.Generator().manual_seed(7)
    ring = photo_ring_points(h, 1.0, 400) + 0.5 * torch.randn(
        400, 2, generator=generator
    )
    shaft = _shaft(h, (0.1, -0.2), 34.0, 1.2, 160, 0.5, 8)
    result = fit_conic_robust(torch.cat([ring, shaft]), seed=3)
    assert result.conic is not None
    assert 0.6 < result.inlier_fraction < 0.85
    assert result.coverage > 0.95
    assert float(conic_distance(result.conic, ring).mean()) < 3.0


def test_robust_conic_survives_decoy_circle() -> None:
    # 41% contamination with a shaft AND a full decoy circle from a
    # neighboring face: the majority consensus still wins, the fit
    # still tracks the true ring.
    h = scene_warp(35.0, 20.0, _DISTANCE)
    generator = torch.Generator().manual_seed(7)
    ring = photo_ring_points(h, 1.0, 400) + 0.5 * torch.randn(
        400, 2, generator=generator
    )
    shaft = _shaft(h, (0.1, -0.2), 34.0, 1.2, 160, 0.5, 8)
    shifted = torch.tensor(
        [[1.0, 0.0, 150.0], [0.0, 1.0, -90.0], [0.0, 0.0, 1.0]],
        dtype=torch.float64,
    ) @ h
    decoy = photo_ring_points(shifted, 0.5, 120, phase=0.3) + 0.5 * (
        torch.randn(120, 2, generator=generator)
    )
    result = fit_conic_robust(torch.cat([ring, shaft, decoy]), seed=3)
    assert result.conic is not None
    assert 0.45 < result.inlier_fraction < 0.75
    assert result.coverage > 0.95
    assert float(conic_distance(result.conic, ring).mean()) < 3.0


def test_robust_conic_reports_arc_coverage() -> None:
    # An occluded half-arc is exactly the ill-conditioned case the
    # coverage field exists to flag: the fit may look plausible,
    # but the evidence spans half the ring and the caller must
    # know. Full rings read ~1; the half-arc reads ~0.5.
    h = scene_warp(30.0, 10.0, _DISTANCE)
    generator = torch.Generator().manual_seed(9)
    full = photo_ring_points(h, 1.0, 400) + 0.3 * torch.randn(
        400, 2, generator=generator
    )
    arc = photo_ring_points(h, 1.0, 200, phase=0.7)[100:]
    arc = arc + 0.3 * torch.randn(len(arc), 2, generator=generator)
    full_result = fit_conic_robust(full, seed=4)
    arc_result = fit_conic_robust(arc, seed=4)
    assert full_result.coverage > 0.95
    assert 0.3 < arc_result.coverage < 0.7


def test_conic_pair_end_to_end_contaminated() -> None:
    # The full reference pipeline under contamination: a shaft
    # crossing the outer ring (23% of its evidence), pixel noise on
    # both rings, robust front-ends, closed-form rectification, and
    # the geometric polish on the surviving inlier evidence. The
    # zone impact stays under 1% where the cardinal convention
    # moves 26-58% on clean geometry alone.
    h = scene_warp(35.0, 20.0, _DISTANCE)
    generator = torch.Generator().manual_seed(11)
    sigma = 0.5
    outer = photo_ring_points(h, 1.0, 400) + sigma * torch.randn(
        400, 2, generator=generator
    )
    inner = photo_ring_points(h, 0.6, 400, phase=0.7) + sigma * (
        torch.randn(400, 2, generator=generator)
    )
    shaft = _shaft(h, (-0.1, 0.15), 120.0, 0.8, 120, sigma, 12)
    contaminated = torch.cat([outer, shaft])
    outer_fit = fit_conic_robust(contaminated, seed=5)
    inner_fit = fit_conic_robust(inner, seed=6)
    assert outer_fit.conic is not None
    assert inner_fit.conic is not None
    assert outer_fit.coverage > 0.95
    assert 0.7 < outer_fit.inlier_fraction < 0.9
    result = conic_pair_rectify(
        outer_fit.conic, inner_fit.conic, 1.0, 0.6
    )
    assert result.homography is not None
    # The polish consumes the inlier evidence, selected the way the
    # production flow would: within 3 robust scales of each fitted
    # conic.
    outer_inliers = contaminated[
        conic_distance(outer_fit.conic, contaminated)
        < 3 * outer_fit.residual_scale
    ]
    inner_inliers = inner[
        conic_distance(inner_fit.conic, inner) < 3 * inner_fit.residual_scale
    ]
    photo = torch.cat([outer_inliers, inner_inliers])
    radii = torch.cat(
        [
            torch.full((len(outer_inliers),), 1.0, dtype=torch.float64),
            torch.full((len(inner_inliers),), 0.6, dtype=torch.float64),
        ]
    )
    polished, _ = fit_incidence(
        photo, radii, result.homography, restarts=1, geometric=True
    )
    for radius in (1.0, 0.6):
        error = ring_radial_error(h, polished, radius)
        assert float(error.abs().max()) < 3e-3, radius
    assert zone_area_change(h, polished) < 0.01


def test_geometric_polish_is_neutral_on_clean_noise() -> None:
    # The measured negative finding, pinned: on clean Gaussian
    # noise the closed-form conic construction already averages
    # the evidence, so the geometric polish neither helps nor
    # hurts much (the algebraic polish, by contrast, doubles the
    # error by over-weighting far-from-center points). The guard
    # is that the polish path stays sane, not that it wins.
    h = scene_warp(35.0, 20.0, _DISTANCE)
    generator = torch.Generator().manual_seed(1)
    outer = photo_ring_points(h, 1.0, 400) + 0.5 * torch.randn(
        400, 2, generator=generator
    )
    inner = photo_ring_points(h, 0.6, 400, phase=0.7) + 0.5 * (
        torch.randn(400, 2, generator=generator)
    )
    result = conic_pair_rectify(
        fit_conic(outer), fit_conic(inner), 1.0, 0.6
    )
    assert result.homography is not None
    photo = torch.cat([outer, inner])
    radii = torch.cat(
        [
            torch.full((400,), 1.0, dtype=torch.float64),
            torch.full((400,), 0.6, dtype=torch.float64),
        ]
    )
    polished, _ = fit_incidence(
        photo, radii, result.homography, restarts=1, geometric=True
    )

    def worst(transform: torch.Tensor) -> float:
        return max(
            float(ring_radial_error(h, transform, 1.0).abs().max()),
            float(ring_radial_error(h, transform, 0.6).abs().max()),
        )

    assert worst(polished) < 1.5 * worst(result.homography)


def test_geometric_residuals_zero_on_exact_rings() -> None:
    # Sanity for the Sampson form: exact ring points under the
    # true transform give zero geometric residuals (the implicit
    # equation vanishes on the curve), so the loss is grounded
    # before its gradient normalization ever matters.
    h = scene_warp(40.0, 15.0, _DISTANCE)
    photo = torch.cat(
        [photo_ring_points(h, 1.0, 32), photo_ring_points(h, 0.6, 32)]
    )
    radii = torch.cat(
        [
            torch.full((32,), 1.0, dtype=torch.float64),
            torch.full((32,), 0.6, dtype=torch.float64),
        ]
    )
    truth = torch.linalg.inv(h)
    params = (truth / truth[2, 2]).flatten()[:8]
    residuals = geometric_incidence_residuals(params, photo, radii)
    assert float(residuals.abs().max()) < 1e-6


def test_fit_conic_robust_rejects_too_few_points() -> None:
    points = photo_ring_points(scene_warp(30.0, 0.0, _DISTANCE), 1.0, 4)
    with pytest.raises(ValueError):
        fit_conic_robust(points)


def test_cardinal_from_points_matches_extremes_dlt() -> None:
    # The given-points cardinal DLT is the same estimator
    # cardinal_dlt runs on true extremes — the initializer for
    # incidence fits seeded from a predicted cardinal-direction
    # subset (#183's evaluation path).
    h = scene_warp(30.0, 20.0, _DISTANCE)
    extremes = photo_frame_extremes(h, 1.0)
    estimate = cardinal_from_points(extremes)
    reference = cardinal_dlt(h, [1.0])
    for radius in (1.0, 0.6):
        a = ring_radial_error(h, estimate, radius)
        b = ring_radial_error(h, reference, radius)
        assert float((a - b).abs().max()) < 1e-9


def test_align_gauge_recovers_gauge_members() -> None:
    # A rotation composed with the true photo→face transform is
    # indistinguishable to radial scoring but rotates the overlay;
    # align_gauge must map it back onto the reference exactly, by
    # comparing mapped points (never matrix coefficients, never a
    # pinned cardinal — either would smuggle the correspondence
    # convention back in as a gauge).
    h = scene_warp(35.0, 25.0, _DISTANCE)
    truth = torch.linalg.inv(h)
    truth = truth / truth[2, 2]
    for angle_deg in (37.0, -113.0):
        angle = math.radians(angle_deg)
        rotation = torch.tensor(
            [
                [math.cos(angle), -math.sin(angle), 0.0],
                [math.sin(angle), math.cos(angle), 0.0],
                [0.0, 0.0, 1.0],
            ],
            dtype=torch.float64,
        )
        aligned = align_gauge(rotation @ truth, truth)
        assert float((aligned - truth).abs().max()) < 1e-9, angle_deg
        # Radial scoring is untouched — the gauge is presentation.
        error = ring_radial_error(h, aligned, 1.0)
        assert float(error.abs().max()) < 1e-9


def test_align_gauge_is_deterministic_and_oriented() -> None:
    h = scene_warp(20.0, 40.0, _DISTANCE)
    truth = torch.linalg.inv(h)
    truth = truth / truth[2, 2]
    rotation = torch.tensor(
        [[0.0, -1.0, 0.0], [1.0, 0.0, 0.0], [0.0, 0.0, 1.0]],
        dtype=torch.float64,
    )
    first = align_gauge(rotation @ truth, truth)
    second = align_gauge(rotation @ truth, truth)
    assert torch.equal(first, second)
    # Orientation-preserving by construction (the reflection branch
    # exists only to refuse a reflection the SVD might offer).
    embedded = first @ torch.linalg.inv(truth)
    assert float(torch.linalg.det(embedded[:2, :2])) > 0.999


def test_fit_with_verification_separates_branches() -> None:
    # The branch filter the gate measured, under the 3-of-4 split:
    # a fit kept at >=6 per ring (16 observations) is unambiguous —
    # machine-zero held-out residual and exact recovery — while a
    # sub-threshold fit (the sparse 4-per-ring input fits on 3 per
    # ring) lands off the true family and its held-out residual
    # sits orders of magnitude above. The split's ratio is the
    # point: fitting on half of 16 would itself drop to 4 per
    # ring, the ambiguous regime, and the verification would
    # measure its own artifact.
    h = scene_warp(15.0, 0.0, _DISTANCE)
    legacy = cardinal_dlt(h, [1.0])

    dense = torch.cat(
        [photo_ring_points(h, 1.0, 8), photo_ring_points(h, 0.6, 8, phase=1.1)]
    )
    dense_radii = torch.cat(
        [
            torch.full((8,), 1.0, dtype=torch.float64),
            torch.full((8,), 0.6, dtype=torch.float64),
        ]
    )
    fitted, dense_held = fit_with_verification(dense, dense_radii, legacy)
    assert dense_held < 1e-9
    for radius in (1.0, 0.6):
        error = ring_radial_error(h, fitted, radius)
        assert float(error.abs().max()) < 1e-9

    sparse = torch.cat(
        [photo_frame_extremes(h, 1.0), photo_frame_extremes(h, 0.6)]
    )
    sparse_radii = torch.cat(
        [
            torch.full((4,), 1.0, dtype=torch.float64),
            torch.full((4,), 0.6, dtype=torch.float64),
        ]
    )
    _, sparse_held = fit_with_verification(sparse, sparse_radii, legacy)
    assert sparse_held > 1e-7
    assert sparse_held > 1e3 * dense_held


def test_conic_pair_degenerate_inner_block_refuses() -> None:
    outer = torch.diag(torch.tensor([1.0, 1.0, -1.0], dtype=torch.float64))
    inner = torch.tensor(
        [[0.0, 0.9, 0.0], [0.9, 1.0, 0.0], [0.0, 0.0, -0.25]],
        dtype=torch.float64,
    )

    result = conic_pair_rectify(outer, inner, 1.0, 0.5)

    assert result.homography is None
    assert result.coaxiality_error == math.inf
