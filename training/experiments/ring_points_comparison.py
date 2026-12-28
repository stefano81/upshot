"""Compare Task-B calibration *through the solver* (#183): the
M-point ring convention against the 4-point cardinal baseline.

The hypothesis (issue #183, from the geometry gate's findings):
a learned head that predicts ≥6 points per ring — rim and inner —
feeds the incidence solver and beats the production cardinal
convention's perspective error, approaching the conic reference
where contours are clean. The evaluation metric is the solver's
output, not keypoint pixels: ring radial error and zone-area
change against the true homography (the spec's rule — keypoint
error is a diagnostic, not the gate).

Heads, all on the same TinyFpn backbone and budget:

- ``simcc-M`` — SimCC coordinate classification, 2M points;
- ``regress-M`` — direct regression, 2M points;
- ``simcc-4`` — the #127-winning readout at 4 points, the
  production-path baseline (predicted extremes → cardinal DLT,
  exactly today's math);
- ``oracle`` — the dataset's exact labels through the same
  M-point solver path: the convention's ceiling, isolating
  solver+convention from head quality.

Training and validation are synthetic-only here (the #180
real-photo slice is the production gate, not this experiment).
The 4-point baseline trains on the *identical* scenes —
RimSynthetic and RingPointsSynthetic share the construction, so
index-for-index the pixels match and the comparison is paired.

Usage (from training/):
  uv run python -m experiments.ring_points_comparison --epochs 8
  uv run python -m experiments.ring_points_comparison \
      --device mps --train-size 2400 --val-size 150
"""

from __future__ import annotations

import argparse
import json
import math
from pathlib import Path

import torch
from torch.utils.data import DataLoader

from common.calibration_geometry import (
    cardinal_from_points,
    fit_incidence,
    fit_with_verification,
    ring_radial_error,
    zone_area_change,
)
from common.trainer import Trainer
from data.synthetic import RingPointsSynthetic, RimSynthetic
from rim_estimator.coordinate_head import (
    CoordinateLoss,
    RegressionLoss,
    RimCoordinateNet,
    RimRegressionNet,
)

REPO = Path(__file__).resolve().parents[2]
DEFAULT_OUT = REPO / "debug_out" / "ring-points-comparison"

# The cardinal-direction channels of the ray-point convention:
# channel k sits at photo angle anchor + 360k/M degrees, so for
# M = 8 the top/right/bottom/left directions are channels
# 0/2/4/6 — the initializer's cardinal subset.
def cardinal_channels(points_per_ring: int) -> list[int]:
    if points_per_ring % 4 != 0:
        raise ValueError(
            "cardinal channels need M divisible by 4, got "
            f"{points_per_ring}"
        )
    step = points_per_ring // 4
    return [0, step, 2 * step, 3 * step]


def predict_points(model, images: torch.Tensor) -> torch.Tensor:
    """(B, P, 2) normalized points from either head family."""
    model.eval()
    with torch.no_grad():
        out = model(images)
    if isinstance(out, tuple):
        return out[0]
    return out


def train_head(
    name: str,
    points: int,
    dataset,
    args,
) -> torch.nn.Module:
    loader = DataLoader(
        dataset, batch_size=args.batch, shuffle=True, num_workers=0
    )
    if name.startswith("simcc"):
        model = RimCoordinateNet(points=points)
        loss_fn = CoordinateLoss(bins=args.bins).to(args.device)
    else:
        model = RimRegressionNet(points=points)
        loss_fn = RegressionLoss().to(args.device)

    def step(current: torch.nn.Module, batch) -> tuple[torch.Tensor, dict]:
        images = batch[0].to(args.device)
        target = batch[1].to(args.device).reshape(images.shape[0], -1, 2)
        if name.startswith("simcc"):
            _, x_logits, y_logits = current(images)
            return loss_fn(x_logits, y_logits, target)
        return loss_fn(current(images), target)

    trainer = Trainer(
        model,
        step,
        lr=args.lr,
        epochs=args.epochs,
        device=args.device,
    )
    history = trainer.fit(loader)
    print(
        f"{name}: final train loss "
        f"{history[-1]['train_loss']:.4f}"
    )
    return model


@torch.no_grad()
def evaluate_head(
    name: str,
    model,
    dataset: RingPointsSynthetic,
    args,
) -> dict[str, float]:
    """Through-the-solver evaluation: predicted (or oracle) points
    → photo pixels → cardinal-subset initializer → geometric
    incidence fit → ring error and zone change against the true
    homography. The 4-point baseline takes the production path
    instead (predicted extremes → cardinal DLT)."""
    model.eval() if model is not None else None
    ring_errors: list[float] = []
    zone_changes: list[float] = []
    keypoint_errors: list[float] = []
    held_out_residuals: list[float] = []
    eccentricities: list[float] = []
    inner = args.inner_radius
    for index in range(len(dataset)):
        scene, labels, h_true = dataset[index]
        h_true = h_true.double()
        if name == "oracle":
            pred = labels.reshape(-1, 2)
        elif name.endswith("-4"):
            image = scene.unsqueeze(0).to(args.device)
            pred = predict_points(
                model, image
            )[0].cpu()
        else:
            image = scene.unsqueeze(0).to(args.device)
            pred = predict_points(model, image)[0].cpu()
        canvas = scene.shape[-1] - 1
        if name.endswith("-4"):
            estimate = cardinal_from_points(pred * canvas)
            points_px = pred * canvas
            radii = None
        else:
            points_px = (pred * canvas).double()
            per_ring = points_px.reshape(2, args.points_per_ring, 2)
            radii = torch.cat(
                [
                    torch.full(
                        (args.points_per_ring,), 1.0, dtype=torch.float64
                    ),
                    torch.full(
                        (args.points_per_ring,), inner, dtype=torch.float64
                    ),
                ]
            )
            channels = cardinal_channels(args.points_per_ring)
            subset = per_ring[0, channels]
            init = cardinal_from_points(subset)
            estimate, _ = fit_incidence(
                points_px,
                radii,
                init,
                restarts=1,
                iterations=args.solver_iterations,
                geometric=True,
            )
            # Branch safety under prediction noise: the gate proved
            # exact ≥6-per-ring points have no spurious branches;
            # noisy predictions are the production case, so fit on
            # the even channels alone and score the worst incidence
            # residual on the odd ones. Near solver noise = the
            # solution family is still the gauge; large = a branch.
            if args.points_per_ring >= 6:
                _, held_out = fit_with_verification(
                    points_px,
                    radii,
                    init,
                    iterations=args.solver_iterations,
                )
                held_out_residuals.append(held_out)
        for radius in (1.0, inner):
            error = ring_radial_error(h_true, estimate, radius)
            ring_errors.append(float(error.abs().max()))
        zone_changes.append(zone_area_change(h_true, estimate))
        if name != "oracle" and not name.endswith("-4"):
            target = labels.reshape(-1, 2)
            keypoint_errors.append(
                float((pred - target).abs().max()) * canvas
            )
        elif name.endswith("-4"):
            # The baseline's own diagnostic: pixel error against
            # the 4 extremes is not available here (different
            # label set); the solver metrics carry the comparison.
            pass
        # Eccentricity proxy: the rim label ring's radial spread.
        rim_px = labels[0].reshape(-1, 2) * canvas
        centroid = rim_px.mean(dim=0)
        distances = (rim_px - centroid).norm(dim=1)
        eccentricities.append(
            float(distances.min() / distances.max())
        )
    ring_errors.sort()
    zone_changes.sort()

    def quantile(values: list[float], q: float) -> float:
        position = min(len(values) - 1, max(0, round(q * (len(values) - 1))))
        return values[position]

    result = {
        "ring_err_mean": sum(ring_errors) / len(ring_errors),
        "ring_err_p50": quantile(ring_errors, 0.5),
        "ring_err_p90": quantile(ring_errors, 0.9),
        "zone_mean": sum(zone_changes) / len(zone_changes),
    }
    if keypoint_errors:
        result["keypoint_px_p50"] = quantile(
            sorted(keypoint_errors), 0.5
        )
    if held_out_residuals:
        result["held_out_p50"] = quantile(
            sorted(held_out_residuals), 0.5
        )
    # High-eccentricity slice: the perspective story lives there.
    threshold = sorted(eccentricities)[len(eccentricities) // 2]
    tilted = [
        error
        for error, ecc in zip(ring_errors[::2], eccentricities)
        if ecc <= threshold
    ]
    if tilted:
        result["ring_err_mean_tilted"] = sum(tilted) / len(tilted)
    return result


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--epochs", type=int, default=8)
    parser.add_argument("--train-size", type=int, default=2400)
    parser.add_argument("--val-size", type=int, default=150)
    parser.add_argument("--batch", type=int, default=8)
    parser.add_argument("--lr", type=float, default=1e-3)
    parser.add_argument("--bins", type=int, default=512)
    parser.add_argument("--points-per-ring", type=int, default=8)
    parser.add_argument("--inner-radius", type=float, default=0.8)
    parser.add_argument("--solver-iterations", type=int, default=100)
    parser.add_argument("--keystone", type=float, default=0.15)
    parser.add_argument("--rotation-deg", type=float, default=20.0)
    parser.add_argument(
        "--device",
        default="mps" if torch.backends.mps.is_available() else "cpu",
    )
    parser.add_argument("--out", type=Path, default=DEFAULT_OUT)
    args = parser.parse_args()

    torch.manual_seed(0)
    points_total = 2 * args.points_per_ring
    train_rings = RingPointsSynthetic(
        args.train_size,
        seed=0,
        rotation_deg=args.rotation_deg,
        keystone=args.keystone,
        points_per_ring=args.points_per_ring,
        inner_radius=args.inner_radius,
    )
    val = RingPointsSynthetic(
        args.val_size,
        seed=1,
        rotation_deg=args.rotation_deg,
        keystone=args.keystone,
        points_per_ring=args.points_per_ring,
        inner_radius=args.inner_radius,
    )
    train_rim = RimSynthetic(
        args.train_size,
        seed=0,
        rotation_deg=args.rotation_deg,
        keystone=args.keystone,
    )

    results: dict[str, dict[str, float]] = {}
    results["oracle"] = evaluate_head("oracle", None, val, args)

    simcc_m = train_head(
        f"simcc-{points_total}", points_total, train_rings, args
    )
    results[f"simcc-{points_total}"] = evaluate_head(
        f"simcc-{points_total}", simcc_m, val, args
    )
    del simcc_m

    regress_m = train_head(
        f"regress-{points_total}", points_total, train_rings, args
    )
    results[f"regress-{points_total}"] = evaluate_head(
        f"regress-{points_total}", regress_m, val, args
    )
    del regress_m

    simcc_4 = train_head("simcc-4", 4, train_rim, args)
    results["simcc-4"] = evaluate_head("simcc-4", simcc_4, val, args)
    del simcc_4

    args.out.mkdir(parents=True, exist_ok=True)
    payload = {
        "args": {
            "epochs": args.epochs,
            "train_size": args.train_size,
            "val_size": args.val_size,
            "points_per_ring": args.points_per_ring,
            "inner_radius": args.inner_radius,
            "keystone": args.keystone,
            "rotation_deg": args.rotation_deg,
        },
        "results": results,
    }
    (args.out / "results.json").write_text(json.dumps(payload, indent=2))

    print(f"\n{'head':<14} {'ring p50':>10} {'ring p90':>10} "
          f"{'ring mean':>10} {'tilted':>10} {'zone mean':>10} "
          f"{'held-out':>10}")
    for name, row in results.items():
        print(
            f"{name:<14} {row['ring_err_p50']:>10.4f} "
            f"{row['ring_err_p90']:>10.4f} {row['ring_err_mean']:>10.4f} "
            f"{row.get('ring_err_mean_tilted', math.nan):>10.4f} "
            f"{row['zone_mean']:>10.4f} "
            f"{row.get('held_out_p50', math.nan):>10.4f}"
        )
    print(f"\nwritten to {args.out / 'results.json'}")


if __name__ == "__main__":
    main()
