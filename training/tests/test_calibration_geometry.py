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
    fit_incidence,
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
