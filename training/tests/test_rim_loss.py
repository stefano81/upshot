"""Task B loss unit tests: hand values, spread separation, and an
end-to-end backward pass through the windowed readout."""

import math

import pytest
import torch

from rim_estimator.loss import (
    RimLoss,
    confidence_bce_loss,
    keypoint_l1_loss,
    spread_regularizer,
)
from rim_estimator.model import RimKeypointNet


def test_keypoint_l1_hand_value() -> None:
    pred = torch.zeros(1, 4, 2)
    pred[0, 0, 0] = 0.5
    target = torch.zeros(1, 4, 2)
    assert keypoint_l1_loss(pred, target).item() == pytest.approx(0.5 / 8)


def test_keypoint_l1_channel_weights() -> None:
    # Only the TOP channel is off (0.5 in x); the others are exact.
    pred = torch.zeros(1, 4, 2)
    pred[0, 0, 0] = 0.5
    target = torch.zeros(1, 4, 2)
    # All-ones weights: exactly the unweighted mean.
    ones = keypoint_l1_loss(pred, target, torch.ones(4))
    assert ones.item() == pytest.approx(0.5 / 8)
    # Upweighting the top channel 4x: the weighted mean concentrates
    # on the errant channel — (4·0.5)/(4+1+1+1)·2 = 2/14.
    weighted = keypoint_l1_loss(pred, target, torch.tensor([4.0, 1, 1, 1]))
    assert weighted.item() == pytest.approx(2.0 / 14)
    assert weighted.item() > ones.item()


def test_spread_separates_peaked_from_flat() -> None:
    hw = 32
    peaked = torch.zeros(1, 1, hw, hw)
    peaked[0, 0, 16, 16] = 1.0
    flat = torch.full((1, 1, hw, hw), 1.0 / (hw * hw))
    assert spread_regularizer(peaked).item() < 1e-6
    # Uniform over [0,1] per axis: variance 1/12 each → 2/12.
    assert spread_regularizer(flat).item() == pytest.approx(2 / 12, rel=0.05)


def test_confidence_bce_hand_value() -> None:
    conf = torch.tensor([0.9, 0.1])
    error = torch.tensor([0.001, 0.5])
    # Targets 1 and 0 → both terms are −log(0.9).
    expected = -math.log(0.9)
    assert confidence_bce_loss(conf, error, tolerance=0.02).item() == (
        pytest.approx(expected)
    )


def test_rim_loss_end_to_end_backprops() -> None:
    net = RimKeypointNet(width=0.5)
    images = torch.rand(1, 3, 128, 128)
    target = torch.tensor([[[0.5, 0.1], [0.9, 0.5], [0.5, 0.9], [0.1, 0.5]]])
    keypoints, confidence, probs = net(images)
    loss, parts = RimLoss()(keypoints, confidence, probs, target)
    assert torch.isfinite(loss)
    assert set(parts) == {"keypoint", "spread", "confidence"}
    loss.backward()


def test_rim_loss_channel_weights_backprop() -> None:
    # The weighted path through the full loss (weights reach the
    # coordinate L1; the confidence target stays unweighted).
    net = RimKeypointNet(width=0.5)
    images = torch.rand(1, 3, 128, 128)
    target = torch.tensor([[[0.5, 0.1], [0.9, 0.5], [0.5, 0.9], [0.1, 0.5]]])
    keypoints, confidence, probs = net(images)
    loss, _ = RimLoss(channel_weights=[4.0, 1.0, 1.0, 1.0])(
        keypoints, confidence, probs, target
    )
    assert torch.isfinite(loss)
    loss.backward()
