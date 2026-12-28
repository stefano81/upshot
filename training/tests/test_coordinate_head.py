"""Coordinate-head contracts: shapes, normalized decode, losses and
small-overfit checks against the synthetic rim generator."""

import torch
from torch.utils.data import DataLoader

from data.external import collate_rim
from data.synthetic import RimSynthetic
from rim_estimator.coordinate_head import (
    CoordinateLoss,
    RegressionLoss,
    RimCoordinateNet,
    RimRegressionNet,
    coordinate_expectation,
)


def _batch(dataset, batch_size=4):
    return next(
        iter(
            DataLoader(
                dataset,
                batch_size=batch_size,
                shuffle=False,
                collate_fn=lambda items: collate_rim(
                    [(image, kp, "synthetic") for image, kp in items]
                ),
            )
        )
    )


def test_coordinate_head_shapes_and_range() -> None:
    torch.manual_seed(0)
    net = RimCoordinateNet(bins=64)
    keypoints, x_logits, y_logits = net(torch.randn(2, 3, 64, 64))
    assert keypoints.shape == (2, 4, 2)
    assert x_logits.shape == (2, 4, 64)
    assert y_logits.shape == (2, 4, 64)
    assert keypoints.min() >= 0.0 and keypoints.max() <= 1.0


def test_regression_head_shape_and_range() -> None:
    torch.manual_seed(0)
    net = RimRegressionNet()
    keypoints = net(torch.randn(2, 3, 64, 64))
    assert keypoints.shape == (2, 4, 2)
    assert keypoints.min() >= 0.0 and keypoints.max() <= 1.0


def test_coordinate_expectation_matches_argmax_bin() -> None:
    logits = torch.full((1, 1, 9), -10.0)
    logits[0, 0, 6] = 10.0
    assert coordinate_expectation(logits).item() == 6 / 8


def test_losses_are_scalar_and_backpropagate() -> None:
    target = torch.rand(3, 4, 2)
    x_logits = torch.randn(3, 4, 32, requires_grad=True)
    y_logits = torch.randn(3, 4, 32, requires_grad=True)
    loss, parts = CoordinateLoss(bins=32, sigma_bins=2)(x_logits, y_logits, target)
    assert loss.ndim == 0
    assert set(parts) == {"x", "y"}
    loss.backward()
    assert x_logits.grad is not None and y_logits.grad is not None

    pred = torch.rand(3, 4, 2, requires_grad=True)
    reg_loss, _ = RegressionLoss()(pred, target)
    assert reg_loss.ndim == 0
    reg_loss.backward()
    assert pred.grad is not None


def test_coordinate_head_overfits_small_synthetic_set() -> None:
    torch.manual_seed(7)
    dataset = RimSynthetic(length=16, canvas=64, seed=3)
    images, target, _ = _batch(dataset)
    net = RimCoordinateNet(bins=64)
    loss_fn = CoordinateLoss(bins=64, sigma_bins=2.0)
    optimizer = torch.optim.AdamW(net.parameters(), lr=1e-3)

    def measure() -> float:
        with torch.no_grad():
            pred, _, _ = net(images)
            return float(
                torch.linalg.vector_norm(pred - target, dim=-1)
                .mean()
                .item()
            )

    initial = measure()
    for _ in range(40):
        pred, x_logits, y_logits = net(images)
        loss, _ = loss_fn(x_logits, y_logits, target)
        optimizer.zero_grad()
        loss.backward()
        optimizer.step()
    assert measure() < initial
    assert measure() < 0.10


def test_regression_head_overfits_small_synthetic_set() -> None:
    torch.manual_seed(7)
    dataset = RimSynthetic(length=16, canvas=64, seed=3)
    images, target, _ = _batch(dataset)
    net = RimRegressionNet()
    loss_fn = RegressionLoss()
    optimizer = torch.optim.AdamW(net.parameters(), lr=1e-3)

    def measure() -> float:
        with torch.no_grad():
            pred = net(images)
            return float(
                torch.linalg.vector_norm(pred - target, dim=-1)
                .mean()
                .item()
            )

    initial = measure()
    for _ in range(40):
        loss, _ = loss_fn(net(images), target)
        optimizer.zero_grad()
        loss.backward()
        optimizer.step()
    assert measure() < initial
    assert measure() < 0.10

def test_multi_point_heads() -> None:
    """#183: both head families extend from 4 points to 2M (two
    rings x M ray points) — the parameterization the ring-point
    convention trains on."""
    coordinate = RimCoordinateNet(points=16)
    keypoints, x_logits, y_logits = coordinate(torch.randn(2, 3, 512, 512))
    assert keypoints.shape == (2, 16, 2)
    assert x_logits.shape == (2, 16, 512)
    assert y_logits.shape == (2, 16, 512)
    assert float(keypoints.min()) >= 0.0
    assert float(keypoints.max()) <= 1.0

    regression = RimRegressionNet(points=16)
    points = regression(torch.randn(2, 3, 512, 512))
    assert points.shape == (2, 16, 2)
    assert float(points.min()) >= 0.0
    assert float(points.max()) <= 1.0


def test_multi_point_coordinate_loss() -> None:
    """The soft-label loss is point-count agnostic; 16 channels
    train under the same objective as 4."""
    loss_fn = CoordinateLoss(bins=64)
    target = torch.rand(2, 16, 2)
    x_logits = torch.randn(2, 16, 64)
    y_logits = torch.randn(2, 16, 64)
    loss, parts = loss_fn(x_logits, y_logits, target)
    assert loss.shape == ()
    assert float(loss) > 0.0
    assert set(parts) == {"x", "y"}
