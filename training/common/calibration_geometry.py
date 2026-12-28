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

import torch

from data.synthetic import warped_rim_extremes

__all__ = [
    "CARDINAL",
    "cardinal_dlt",
    "fit_incidence",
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


def fit_incidence(
    photo: torch.Tensor,
    radii: torch.Tensor,
    init: torch.Tensor,
    restarts: int = 8,
    iterations: int = 300,
    jitter: float = 0.02,
    seed: int = 0,
) -> tuple[torch.Tensor, float]:
    """Levenberg–Marquardt on the incidence residuals, multi-start
    around the [init] estimate (the production initializer is the
    cardinal fit), returning the best-cost transform (h33 = 1) and
    its residual cost. Deterministic: restart jitter draws from a
    seeded generator."""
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
        params, cost = _lm(
            params, photo, radii, iterations=iterations
        )
        if cost < best_cost:
            best_params, best_cost = params, cost
    assert best_params is not None
    h = torch.cat([best_params, torch.ones(1, dtype=torch.float64)]).reshape(3, 3)
    return h / h[2, 2], best_cost


def _lm(
    params: torch.Tensor,
    photo: torch.Tensor,
    radii: torch.Tensor,
    iterations: int,
) -> tuple[torch.Tensor, float]:
    """One Levenberg–Marquardt run: damped Gauss–Newton steps with
    adaptive lambda, accepted only on cost decrease."""
    lam = 1e-3
    residual = incidence_residuals(params, photo, radii)
    cost = float(residual @ residual)
    for _ in range(iterations):
        jacobian = torch.autograd.functional.jacobian(
            lambda p: incidence_residuals(p, photo, radii), params
        )
        normal = jacobian.T @ jacobian
        gradient = jacobian.T @ residual
        damping = lam * torch.diag(torch.diag(normal).clamp(min=1e-12))
        try:
            step = torch.linalg.solve(normal + damping, -gradient)
        except torch.linalg.LinAlgError:
            lam *= 10
            continue
        candidate = params + step
        candidate_residual = incidence_residuals(candidate, photo, radii)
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
