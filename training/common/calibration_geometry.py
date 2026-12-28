"""Calibration geometry: the synthetic gate and shared estimator
machinery for Task B's two-ring incidence construction
(docs/CALIBRATION_GEOMETRY.md §3, issues #181/#182/#183).

Three things live here:

- **Scene warps** (``scene_warp``): a physical camera model —
  in-plane rotation, tilt about the image x-axis, perspective
  distance, focal scale — producing the photo→face homography the
  gate needs, with the tilt/azimuth/distance structure the field
  error was measured against (#66).
- **Estimators**: the cardinal-correspondence DLT (the convention
  every current single-face path uses — manual taps, the classical
  chain's support points, the learned head's labels) and the
  ring-incidence fit (each observed photo point constrained to lie
  on its canonical ring; the canonical angle is a nuisance
  parameter, never a correspondence).
- **Metrics**: ring radial error (rotation-invariant, so no gauge
  fixing is needed to measure recovery) and the zone-area change
  fraction (the scoring-impact proxy: the share of the face disc
  whose 10-zone assignment moves under the estimated transform).

The incidence fit is Levenberg–Marquardt with multi-start, seeded
from the cardinal estimate (the production initializer). It is
deliberately simple: this module is the reference the Dart-side and
learned implementations are validated against, not a production
solver.

Findings this module exists to pin (test_calibration_geometry.py):

1. The cardinal DLT maps the rim conic onto the unit circle
   *exactly* — a projectivity between conics is determined by three
   point-pairs, and the four extremes are consistent — while the
   interior is systematically displaced (up to ~18% of the radius
   at 45° tilt). Rim-only evidence is structurally blind to the
   error it causes.
2. With ≥6 observations per ring the incidence system's only
   exact-fit family is the rotational gauge (recovery to machine
   precision across the grid); with 4 per ring (the photo-frame
   extremes) spurious exact-fit branches exist — solutions that fit
   the sampled points and miss the ring between them.
"""

from __future__ import annotations

import math
from typing import Callable, NamedTuple

import torch

from data.synthetic import warped_rim_extremes

__all__ = [
    "CARDINAL",
    "ConicPairResult",
    "cardinal_dlt",
    "cardinal_from_points",
    "conic_pair_rectify",
    "RobustConic",
    "conic_distance",
    "align_gauge",
    "fit_conic",
    "fit_conic_robust",
    "fit_incidence",
    "fit_with_verification",
    "geometric_incidence_residuals",
    "incidence_residuals",
    "photo_ring_points",
    "photo_frame_extremes",
    "ring_points",
    "ring_radial_error",
    "scene_warp",
    "zone_area_change",
]

#: The canonical cardinal points, top/right/bottom/left — the
#: face-space targets of the cardinal-correspondence convention.
CARDINAL = torch.tensor(
    [[0.0, -1.0], [1.0, 0.0], [0.0, 1.0], [-1.0, 0.0]],
    dtype=torch.float64,
)


def scene_warp(
    tilt_deg: float,
    azimuth_deg: float,
    distance: float,
    scale: float = 300.0,
    center: tuple[float, float] = (256.0, 256.0),
) -> torch.Tensor:
    """A face→photo camera homography (see the module's convention
    note; the estimators return the opposite direction).

    The composition ``K · P · R``: in-plane rotation by
    [azimuth_deg] (which steers the tilt axis), tilt about the
    image x-axis by [tilt_deg] (the plane's inclination; 0 is
    frontal), a perspective divide at [distance] face-radii, and a
    focal scale/translate into photo pixels. The returned matrix
    maps *face units* (rim = unit circle at the origin) to photo
    pixels; the gate inverts it or compares through it, matching
    whichever direction the estimator under test produces.

    Face-plane points at distance ``d`` with tilt ``t`` project as
    ``(X, Y) ↦ (X/(sY+d), cY/(sY+d))`` in normalized coordinates —
    the worked example in CALIBRATION_GEOMETRY.md §2.3.
    """
    t = math.radians(tilt_deg)
    a = math.radians(azimuth_deg)
    c, s = math.cos(t), math.sin(t)
    ca, sa = math.cos(a), math.sin(a)
    rotation = torch.tensor(
        [[ca, -sa, 0.0], [sa, ca, 0.0], [0.0, 0.0, 1.0]],
        dtype=torch.float64,
    )
    perspective = torch.tensor(
        [[1.0, 0.0, 0.0], [0.0, c, 0.0], [0.0, s, distance]],
        dtype=torch.float64,
    )
    intrinsics = torch.tensor(
        [
            [scale, 0.0, center[0]],
            [0.0, scale, center[1]],
            [0.0, 0.0, 1.0],
        ],
        dtype=torch.float64,
    )
    return intrinsics @ perspective @ rotation


def _map_points(h: torch.Tensor, points: torch.Tensor) -> torch.Tensor:
    """(N, 2) points through a 3×3 [h] (homogeneous divide)."""
    ones = torch.ones(len(points), 1, dtype=torch.float64)
    hom = torch.cat([points, ones], dim=1) @ h.T
    return hom[:, :2] / hom[:, 2:3]


def _dlt(src: torch.Tensor, dst: torch.Tensor) -> torch.Tensor:
    """The direct linear transform, h33 = 1 — exactly four pairs
    (solve) or more (least squares), the estimator behind
    ``Homography.fromPointPairs`` in the app."""
    rows: list[list[float]] = []
    values: list[float] = []
    for (x, y), (u, v) in zip(src.tolist(), dst.tolist()):
        rows.append([x, y, 1, 0, 0, 0, -u * x, -u * y])
        values.append(u)
        rows.append([0, 0, 0, x, y, 1, -v * x, -v * y])
        values.append(v)
    a = torch.tensor(rows, dtype=torch.float64)
    b = torch.tensor(values, dtype=torch.float64)
    h = (
        torch.linalg.solve(a, b)
        if len(src) == 4
        else torch.linalg.lstsq(a, b).solution
    )
    return torch.cat([h, torch.ones(1, dtype=torch.float64)]).reshape(3, 3)


def ring_points(radius: float, count: int, phase: float = 0.0) -> torch.Tensor:
    """[count] face-space points on the canonical ring, evenly
    spaced from [phase] — evenly spread ring samples whose
    canonical angles the solver never sees."""
    theta = phase + torch.linspace(
        0, 2 * math.pi, count + 1, dtype=torch.float64
    )[:-1]
    return torch.stack([radius * torch.cos(theta), radius * torch.sin(theta)], dim=1)


def photo_ring_points(
    h: torch.Tensor, radius: float, count: int, phase: float = 0.0
) -> torch.Tensor:
    """Ring points pushed into photo pixels — observations a
    perfect ring detector would produce at unknown angles."""
    return _map_points(h, ring_points(radius, count, phase))


def photo_frame_extremes(h: torch.Tensor, radius: float) -> torch.Tensor:
    """The photo-frame extremes of the ring's image — the exact
    label convention of the learned head and the manual taps
    (top/right/bottom/left order)."""
    return warped_rim_extremes(
        h.float(), (0.0, 0.0), radius
    ).double()


def cardinal_dlt(h: torch.Tensor, radii: list[float]) -> torch.Tensor:
    """The cardinal-correspondence estimate: the photo-frame
    extremes of each ring paired with the canonical cardinal
    points, through the DLT. One ring reproduces the manual/learned
    convention exactly; two rings is the null-hypothesis baseline
    ("add a ring, keep the convention")."""
    src = torch.cat([photo_frame_extremes(h, r) for r in radii])
    dst = torch.cat([CARDINAL * r for r in radii])
    return _dlt(src, dst)


def cardinal_from_points(points: torch.Tensor, radius: float = 1.0) -> torch.Tensor:
    """The cardinal DLT over four *given* photo points in
    top/right/bottom/left order — the initializer for incidence
    fits seeded from a predicted cardinal-direction subset (the
    ray-point convention's anchor-up channels) rather than from
    true extremes. No ground truth involved: whatever four points
    the predictor offers at the cardinal directions, paired with
    the canonical cardinals, is the legacy-style starting estimate
    the production chain would provide."""
    return _dlt(points, CARDINAL * radius)


def incidence_residuals(
    params: torch.Tensor, photo: torch.Tensor, radii: torch.Tensor
) -> torch.Tensor:
    """One residual per observation: the squared radius of the
    observed photo point under the candidate transform, minus the
    canonical ring's squared radius. The canonical angle never
    appears — that is the point of the construction."""
    h = torch.cat([params, torch.ones(1, dtype=torch.float64)]).reshape(3, 3)
    mapped = _map_points(h, photo)
    return (mapped * mapped).sum(dim=1) - radii * radii


def geometric_incidence_residuals(
    params: torch.Tensor, photo: torch.Tensor, radii: torch.Tensor
) -> torch.Tensor:
    """The incidence constraint as a first-order photo-space
    distance (Sampson form): |q| / ‖∇q‖ with q the ring's implicit
    equation in photo coordinates under the candidate transform.
    Unlike the algebraic residual, whose magnitude grows with the
    distance from the face center (r² − R² ≈ 2R·Δr), this weights
    a pixel of noise equally wherever it lands — the property the
    polish stage needs when the observations are noisy pixels
    rather than exact points.

    Measured caveat (tests pin it): on clean Gaussian noise the
    closed-form conic construction already averages the noise, so
    polishing with this loss is neutral; it earns its place after
    a contaminated front-end, where the conic fits carry residual
    bias the direct fit can remove.
    """
    h = torch.cat([params, torch.ones(1, dtype=torch.float64)]).reshape(3, 3)
    hom = torch.cat(
        [photo, torch.ones(len(photo), 1, dtype=torch.float64)], dim=1
    )
    mapped = hom @ h.T
    q = (
        mapped[:, 0] ** 2
        + mapped[:, 1] ** 2
        - radii * radii * mapped[:, 2] ** 2
    )
    # ∇q in inhomogeneous photo coordinates: 2·(D·u) dotted with
    # the first two columns of h (D = diag(1, 1, −R²) per point).
    scaled = mapped * torch.stack(
        [
            torch.ones_like(radii),
            torch.ones_like(radii),
            -radii * radii,
        ],
        dim=1,
    )
    gradient_x = 2 * (scaled * h[:, 0]).sum(dim=1)
    gradient_y = 2 * (scaled * h[:, 1]).sum(dim=1)
    norm = torch.sqrt(gradient_x**2 + gradient_y**2).clamp(min=1e-12)
    return q / norm


def fit_incidence(
    photo: torch.Tensor,
    radii: torch.Tensor,
    init: torch.Tensor,
    restarts: int = 8,
    iterations: int = 300,
    jitter: float = 0.02,
    seed: int = 0,
    geometric: bool = False,
) -> tuple[torch.Tensor, float]:
    """Levenberg–Marquardt on the incidence residuals, multi-start
    around the [init] estimate (the production initializer is the
    cardinal fit), returning the best-cost transform (h33 = 1) and
    its residual cost. [geometric] selects the Sampson-distance
    residual over the algebraic one. Deterministic: restart jitter
    draws from a seeded generator."""
    residual_fn = (
        geometric_incidence_residuals
        if geometric
        else incidence_residuals
    )

    def residuals(params: torch.Tensor) -> torch.Tensor:
        return residual_fn(params, photo, radii)

    base = (init / init[2, 2]).flatten()[:8].clone()
    generator = torch.Generator().manual_seed(seed)
    best_params: torch.Tensor | None = None
    best_cost = math.inf
    for restart in range(restarts):
        params = (
            base.clone()
            if restart == 0
            else base
            + jitter
            * torch.randn(8, generator=generator, dtype=torch.float64)
        )
        params, cost = _lm(residuals, params, iterations=iterations)
        if cost < best_cost:
            best_params, best_cost = params, cost
    assert best_params is not None
    h = torch.cat([best_params, torch.ones(1, dtype=torch.float64)]).reshape(3, 3)
    return h / h[2, 2], best_cost


def _lm(
    residuals: Callable[[torch.Tensor], torch.Tensor],
    params: torch.Tensor,
    iterations: int,
) -> tuple[torch.Tensor, float]:
    """One Levenberg–Marquardt run over [residuals]: damped
    Gauss–Newton steps with adaptive lambda, accepted only on
    cost decrease."""
    lam = 1e-3
    residual = residuals(params)
    cost = float(residual @ residual)
    for _ in range(iterations):
        jacobian = torch.autograd.functional.jacobian(residuals, params)
        normal = jacobian.T @ jacobian
        gradient = jacobian.T @ residual
        damping = lam * torch.diag(torch.diag(normal).clamp(min=1e-12))
        try:
            step = torch.linalg.solve(normal + damping, -gradient)
        except torch.linalg.LinAlgError:
            lam *= 10
            continue
        candidate = params + step
        candidate_residual = residuals(candidate)
        candidate_cost = float(candidate_residual @ candidate_residual)
        if candidate_cost < cost:
            params, residual, cost = (
                candidate,
                candidate_residual,
                candidate_cost,
            )
            lam = max(lam / 3, 1e-12)
            if step.norm() < 1e-14:
                break
        else:
            lam *= 10
            if lam > 1e10:
                break
    return params, cost


def ring_radial_error(
    h_true: torch.Tensor, h_est: torch.Tensor, radius: float, samples: int = 4096
) -> torch.Tensor:
    """Per-point |radius| error of the estimate against the true
    transform over a dense sampling of the ring — rotation- and
    phase-invariant, so gauge-free recovery measurement."""
    photo = _map_points(h_true, ring_points(radius, samples, phase=0.37))
    back = _map_points(h_est, photo)
    return back.norm(dim=1) - radius


def zone_area_change(
    h_true: torch.Tensor,
    h_est: torch.Tensor,
    samples: int = 20000,
    zone_count: int = 10,
    seed: int = 0,
) -> float:
    """The share of the face disc whose zone assignment moves under
    [h_est] — the scoring-impact proxy. Uniform over the disc (a
    geometric worst case, not an archer distribution); zones are
    equal-width by radius, so the metric is rotation-invariant."""
    generator = torch.Generator().manual_seed(seed)
    points = torch.rand(samples, 2, generator=generator) * 2 - 1
    points = points.to(torch.float64)
    points = points[points.norm(dim=1) <= 1.0]
    photo = _map_points(h_true, points)
    estimated = _map_points(h_est, photo)

    def zone(face: torch.Tensor) -> torch.Tensor:
        return (face.norm(dim=1) * zone_count).floor().clamp(
            max=zone_count - 1
        ).long()

    return float((zone(points) != zone(estimated)).float().mean())


# ---------------------------------------------------------------------------
# The dense reference: two-conic rectification (#182).
#
# Closed-form, stratified: the pencil of the two fitted ring conics
# carries the projective structure, the shared shape matrix the
# metric structure (the classical concentric-conic rectification,
# CALIBRATION_GEOMETRY.md §3.2), with the pencil solved as a
# generalized eigenproblem rather than a determinant-polynomial
# root search — the eigenvalues of Q_outer·Q_inner⁻¹ come out to
# solver precision where extrapolated cubics lose the double root.
# ---------------------------------------------------------------------------


class ConicPairResult(NamedTuple):
    """The two-conic rectification outcome: the transform (photo→
    face, None when the input is not a recoverable ring pair) and
    the consistency residuals a caller gates on — each machine-zero
    on exact concentric rings, each growing with the failure it
    names (a swapped ring identity, a non-concentric pair, noise).
    """

    homography: torch.Tensor | None
    #: relative error of ring 2's normalized quadratic block
    #: against ring 1's — non-zero when the pair is not co-axial.
    coaxiality_error: float
    #: distance between the two ellipse centers, in face radii.
    center_gap: float
    #: ring 2's implied radius minus its claimed radius, in face
    #: radii — the wrong-inner-ring signature.
    radius_ratio_error: float
    #: |eigenvalue ratio − (R1/R2)²| relative — the pencil's own
    #: check on ring identity, independent of the fit above.
    eigenvalue_ratio_error: float


def fit_conic(points: torch.Tensor) -> torch.Tensor:
    """Least-squares conic through [points] (N, 2), Hartley-
    normalized for conditioning, oriented so the quadratic block
    is positive-definite (any real ellipse admits exactly one of
    the two orientations). Throws ValueError for fewer than five
    points; an arbitrary orientation for degenerate fits."""
    if len(points) < 5:
        raise ValueError(f"conic fit needs >=5 points, got {len(points)}")
    centroid = points.mean(dim=0)
    spread = (points - centroid).norm(dim=1).mean()
    scale = math.sqrt(2.0) / spread
    normalizer = torch.tensor(
        [
            [scale, 0.0, -scale * centroid[0]],
            [0.0, scale, -scale * centroid[1]],
            [0.0, 0.0, 1.0],
        ],
        dtype=torch.float64,
    )
    normalized = _map_points(normalizer, points)
    x, y = normalized[:, 0], normalized[:, 1]
    design = torch.stack(
        [x * x, x * y, y * y, x, y, torch.ones_like(x)], dim=1
    )
    _, _, vt = torch.linalg.svd(design)
    a, b, c, d, e, f = vt[-1]
    conic_normalized = torch.tensor(
        [[a, b / 2, d / 2], [b / 2, c, e / 2], [d / 2, e / 2, f]]
    )
    conic = normalizer.T @ conic_normalized @ normalizer
    if float(conic[:2, :2].trace()) < 0:
        conic = -conic
    return conic


class RobustConic(NamedTuple):
    """The robust front-end's outcome: the fitted conic (None when
    no consensus survives — fewer than five inliers at every
    draw), the inlier share of the input, the inliers' angular
    coverage around the fitted center (1.0 for a full ring; an
    occluded arc reports the fraction it actually spans — a fit
    from a short arc is ill-conditioned and the caller gates on
    this), and the robust scale (MAD-based) of the inliers'
    distances in pixels."""

    conic: torch.Tensor | None
    inlier_fraction: float
    coverage: float
    residual_scale: float


def conic_distance(conic: torch.Tensor, points: torch.Tensor) -> torch.Tensor:
    """First-order (Sampson) distance from each point to the conic,
    in pixels: |q| / ‖∇q‖ with q the conic's implicit equation.
    Exact zero on the conic; the gradient normalization keeps a
    pixel of error worth one pixel wherever it lands."""
    hom = torch.cat(
        [points, torch.ones(len(points), 1, dtype=torch.float64)], dim=1
    )
    q = (hom @ conic * hom).sum(dim=1)
    block, linear = conic[:2, :2], conic[:2, 2]
    gradient = 2 * (points @ block.T + linear)
    return q.abs() / gradient.norm(dim=1).clamp(min=1e-12)


def _fit_conic_weighted(
    points: torch.Tensor, weights: torch.Tensor
) -> torch.Tensor:
    """Weighted least-squares conic (Hartley-normalized), the
    refit kernel of the robust front-end."""
    total = weights.sum()
    centroid = (points * weights[:, None]).sum(dim=0) / total
    spread = (
        ((points - centroid) ** 2).sum(dim=1) * weights
    ).sum() / total
    scale = math.sqrt(2.0 / spread.clamp(min=1e-30))
    normalizer = torch.tensor(
        [
            [scale, 0.0, -scale * centroid[0]],
            [0.0, scale, -scale * centroid[1]],
            [0.0, 0.0, 1.0],
        ],
        dtype=torch.float64,
    )
    normalized = _map_points(normalizer, points)
    x, y = normalized[:, 0], normalized[:, 1]
    rows = torch.stack(
        [x * x, x * y, y * y, x, y, torch.ones_like(x)], dim=1
    )
    design = rows * weights[:, None].sqrt()
    _, _, vt = torch.linalg.svd(design)
    a, b, c, d, e, f = vt[-1]
    conic_normalized = torch.tensor(
        [[a, b / 2, d / 2], [b / 2, c, e / 2], [d / 2, e / 2, f]]
    )
    conic = normalizer.T @ conic_normalized @ normalizer
    if float(conic[:2, :2].trace()) < 0:
        conic = -conic
    return conic


def fit_conic_robust(
    points: torch.Tensor,
    seed: int = 0,
    ransac_draws: int = 24,
    refine_rounds: int = 3,
) -> RobustConic:
    """Outlier-rejected conic fit for contaminated ring evidence:
    arrow shafts crossing the band, shadows, torn-paper streaks,
    decoy circles from a neighboring face. RANSAC-seeded (random
    five-point conics scored by inlier count at a generous band,
    3% of the cloud's spread), then MAD-thresholded refits on the
    consensus. Deterministic under [seed].

    Measured (tests pin it): with 28% shaft contamination and 41%
    shaft-plus-decoy contamination of a noisy ring, the fit tracks
    the clean ring to the noise scale, the inlier share reports
    the contamination, and full rings read coverage ≈ 1 while an
    occluded half-arc reads ≈ 0.5.
    """
    if len(points) < 5:
        raise ValueError(
            f"robust conic fit needs >=5 points, got {len(points)}"
        )
    generator = torch.Generator().manual_seed(seed)
    spread = (points - points.mean(dim=0)).norm(dim=1).mean()
    band = 0.03 * float(spread)
    best_conic: torch.Tensor | None = None
    best_count = 4
    for _ in range(ransac_draws):
        draw = torch.randint(0, len(points), (5,), generator=generator)
        try:
            candidate = _fit_conic_weighted(
                points[draw], torch.ones(5, dtype=torch.float64)
            )
        except (torch.linalg.LinAlgError, RuntimeError):
            continue
        count = int((conic_distance(candidate, points) < band).sum())
        if count > best_count:
            best_conic, best_count = candidate, count
    if best_conic is None:
        return RobustConic(None, 0.0, 0.0, math.inf)

    weights = (conic_distance(best_conic, points) < band).double()
    conic = best_conic
    for _ in range(refine_rounds):
        if weights.sum() < 5:
            return RobustConic(None, 0.0, 0.0, math.inf)
        conic = _fit_conic_weighted(points, weights)
        distances = conic_distance(conic, points)
        inlier_distances = distances[weights > 0.5]
        scale = 1.4826 * float(inlier_distances.median())
        weights = (distances < max(3.0 * scale, 1e-9)).double()
    final_distances = conic_distance(conic, points)
    inliers = points[weights > 0.5]
    inlier_distances = final_distances[weights > 0.5]
    residual_scale = 1.4826 * float(inlier_distances.median())
    # Angular coverage: the largest gap between consecutive inlier
    # angles around the fitted center. A full ring leaves only
    # sampling gaps; an occluded arc leaves the occlusion.
    center = _ellipse_center(conic)
    angles = torch.sort(
        torch.atan2(inliers[:, 1] - center[1], inliers[:, 0] - center[0])
    ).values
    gaps = torch.diff(torch.cat([angles, angles[:1] + 2 * math.pi]))
    coverage = 1.0 - float(gaps.max()) / (2 * math.pi)
    return RobustConic(
        conic, float(weights.mean()), coverage, residual_scale
    )


def _ellipse_center(conic: torch.Tensor) -> torch.Tensor:
    """The center of an ellipse given as a point-conic matrix."""
    return torch.linalg.solve(conic[:2, :2], -conic[:2, 2])


def conic_pair_rectify(
    conic_outer: torch.Tensor,
    conic_inner: torch.Tensor,
    radius_outer: float,
    radius_inner: float,
) -> ConicPairResult:
    """The reference rectification: photo→face homography from the
    fitted conics of two concentric rings, plus the consistency
    residuals. Stratified construction:

    1. **Pencil (projective).** The eigenvalues of
       Q_outer·Q_inner⁻¹ are {simple, double, double}; the simple
       one's eigenvector is the vanishing line, and
       simple/double = (R_outer/R_inner)² — a ring-identity check
       that costs nothing.
    2. **Affine.** Mapping the vanishing line to infinity turns
       the rings into concentric co-axial ellipses; their centers
       must coincide (center_gap) and quadratic blocks be
       proportional (coaxiality_error).
    3. **Metric.** Whitening ring 1's centered shape matrix
       (eigendecomposition) makes it a circle; the scale that puts
       it at [radius_outer] fixes similarity. Ring 2 then lands at
       sqrt(f2/f1)·radius_outer — which must equal its claimed
       radius (radius_ratio_error).

    Returns a null homography with infinite residuals when the
    pair is not a recoverable concentric-ring image (hyperbolic
    conic after projective removal, singular pencil). The caller
    gates on the residuals; a wrong answer is refused, not
    smoothed. For the polish stage (#182's edge-pixel refinement)
    compose with [fit_incidence], seeded from this homography.
    """
    failure = ConicPairResult(None, math.inf, math.inf, math.inf, math.inf)
    try:
        pencil = conic_outer @ torch.linalg.inv(conic_inner)
    except torch.linalg.LinAlgError:
        return failure
    eigenvalues, eigenvectors = torch.linalg.eig(pencil)
    values = eigenvalues.real
    vectors = eigenvectors.real
    # The simple eigenvalue: the one farthest from its nearest
    # neighbor (the other two form the near-double pair).
    gaps = [
        min(abs(values[i] - values[j]) for j in range(3) if j != i)
        for i in range(3)
    ]
    simple = max(range(3), key=lambda i: gaps[i])
    double = [i for i in range(3) if i != simple]
    if float(values[double[0]] * values[double[1]]) == 0.0:
        return failure
    eigenvalue_ratio = float(values[simple] / values[double[0]])
    claimed_ratio = (radius_outer / radius_inner) ** 2
    eigenvalue_ratio_error = (
        abs(eigenvalue_ratio - claimed_ratio) / claimed_ratio
    )
    vanishing_line = vectors[:, simple]
    if float(vanishing_line[2]) == 0.0:
        return failure

    # Affine: vanishing line to infinity.
    projective = torch.eye(3, dtype=torch.float64)
    projective[2, :] = vanishing_line
    inverse = torch.linalg.inv(projective)
    outer_affine = inverse.T @ conic_outer @ inverse
    inner_affine = inverse.T @ conic_inner @ inverse
    center_outer = _ellipse_center(outer_affine)
    center_inner = _ellipse_center(inner_affine)
    center_gap = float((center_outer - center_inner).norm()) / radius_outer

    translate = torch.eye(3, dtype=torch.float64)
    translate[0, 2] = -center_outer[0]
    translate[1, 2] = -center_outer[1]
    inverse_translate = torch.linalg.inv(translate)
    outer_centered = inverse_translate.T @ outer_affine @ inverse_translate
    inner_centered = inverse_translate.T @ inner_affine @ inverse_translate
    block, constant = outer_centered[:2, :2], float(outer_centered[2, 2])
    block_eigenvalues, block_rotation = torch.linalg.eigh(block)
    if float(block_eigenvalues[0]) <= 0 or constant >= 0:
        # Not a real ellipse once the projective part is removed:
        # the vanishing-line candidate is wrong or the input is
        # not a ring pair. Refuse.
        return failure

    # Ring-2 co-axiality, on the common orientation. A degenerate
    # inner block (an adversarially engineered input — estimator
    # output dies at the outer's ellipse check first) refuses
    # rather than dividing by zero.
    block_inner = inner_centered[:2, :2]
    if float(block_inner[0, 0]) == 0.0:
        return ConicPairResult(
            homography,
            math.inf,
            center_gap,
            math.inf,
            eigenvalue_ratio_error,
        )
    scale_inner = float(block[0, 0] / block_inner[0, 0])
    coaxiality_error = float(
        (scale_inner * block_inner - block).norm() / block.norm()
    )

    # Metric: whiten ring 1 to a circle at radius_outer.
    metric = torch.zeros(3, 3, dtype=torch.float64)
    metric[:2, :2] = torch.diag(torch.sqrt(block_eigenvalues)) @ (
        block_rotation.T
    )
    metric[2, 2] = 1.0
    metric[:2, :2] *= radius_outer / math.sqrt(-constant)
    homography = metric @ translate @ projective
    homography = homography / homography[2, 2]

    inner_constant = scale_inner * float(inner_centered[2, 2])
    if inner_constant >= 0:
        return ConicPairResult(
            homography,
            coaxiality_error,
            center_gap,
            math.inf,
            eigenvalue_ratio_error,
        )
    implied_inner = math.sqrt(inner_constant / constant) * radius_outer
    radius_ratio_error = implied_inner - radius_inner
    return ConicPairResult(
        homography,
        coaxiality_error,
        center_gap,
        radius_ratio_error,
        eigenvalue_ratio_error,
    )


def align_gauge(
    estimate: torch.Tensor,
    reference: torch.Tensor,
    radii: tuple[float, ...] = (1.0, 0.75, 0.5),
    samples_per_ring: int = 48,
) -> torch.Tensor:
    """The deterministic rotational gauge (spec §3.1): the
    orientation-preserving 2-D rotation R minimizing
    ‖R·(H_estimate x) − (H_reference x)‖² over photo points
    sampled across the visible face — ring points at [radii],
    inverse-mapped through the reference so both transforms see the
    same pixels. Returns R ∘ [estimate].

    Compares mapped POINTS, never raw matrix coefficients (scale
    and parameterization ambiguities); never pins an observed
    extreme to a canonical cardinal (that would reintroduce the
    correspondence convention as a gauge). Harmless to radial
    scoring by construction — the gate's rotation-invariance test —
    so this is presentation (overlay orientation) and
    comparability, not correctness.
    """
    both = torch.stack([estimate, reference])
    if float(both[0][2, 2]) == 0 or float(both[1][2, 2]) == 0:
        raise ValueError("transforms must be h33-normalized")
    photo = torch.cat(
        [
            _map_points(torch.linalg.inv(reference), ring_points(r, samples_per_ring))
            for r in radii
        ]
    )
    hom = torch.cat([photo, torch.ones(len(photo), 1, dtype=torch.float64)], dim=1)
    mapped_estimate = (hom @ estimate.T)[:, :2] / (hom @ estimate.T)[:, 2:3]
    mapped_reference = (hom @ reference.T)[:, :2] / (hom @ reference.T)[:, 2:3]
    # Closed-form Procrustes (column convention): the rotation R
    # with R·a ≈ b maximizes tr(R · Σ b aᵀ), so factor the
    # reference-major covariance — the estimate-major order yields
    # the transpose instead.
    covariance = mapped_reference.T @ mapped_estimate
    u, _, vt = torch.linalg.svd(covariance)
    rotation = u @ vt
    if float(torch.linalg.det(rotation)) < 0:
        vt[-1] = -vt[-1]
        rotation = u @ vt
    embedded = torch.eye(3, dtype=torch.float64)
    embedded[:2, :2] = rotation
    aligned = embedded @ estimate
    return aligned / aligned[2, 2]


def fit_with_verification(
    photo: torch.Tensor,
    radii: torch.Tensor,
    init: torch.Tensor,
    iterations: int = 100,
    geometric: bool = True,
) -> tuple[torch.Tensor, float]:
    """The branch filter the geometry gate measured: fit on three
    of every four observations and score the worst incidence
    residual on the held-out fourth.

    Both halves of the split matter. The interleave: channel k of
    a ring sits at photo angle anchor + 360k/M, so any modulus
    subset spans every direction — a contiguous block would be an
    arc, the ill-conditioned case the coverage gate refuses. And
    the 3-of-4 ratio: fitting on half of a 16-point set leaves
    4 per ring, which is *itself* the branch-ambiguous regime the
    gate measured — the verification would measure its own
    artifact. Three of four keeps the fit at ≥6 per ring (the
    unambiguous threshold) while holding out a full spread of
    verification points. A solution on the true gauge family fits
    the held-out points equally well; a spurious branch fits its
    samples and misses the ring between them, so the held-out
    residual separates the two — cheap, no ground truth.
    """
    count = len(photo)
    fit_mask = torch.arange(count) % 4 != 3
    verify_mask = ~fit_mask
    if int(verify_mask.sum()) < 2:
        raise ValueError(
            "verification needs at least two held-out points; "
            f"got {int(verify_mask.sum())} from {count} observations"
        )
    fitted, _ = fit_incidence(
        photo[fit_mask],
        radii[fit_mask],
        init,
        restarts=1,
        iterations=iterations,
        geometric=geometric,
    )
    params = (fitted / fitted[2, 2]).flatten()[:8]
    held_out = geometric_incidence_residuals(
        params, photo[verify_mask], radii[verify_mask]
    )
    return fitted, float(held_out.abs().max())
