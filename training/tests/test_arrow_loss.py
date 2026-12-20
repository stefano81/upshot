"""Task A loss unit tests: hand-computed values and target geometry."""

import math

import pytest
import torch

from arrow_engine.loss import (
    ArrowLoss,
    heatmap_focal_loss,
    offset_l1_loss,
    render_gaussian_targets,
)
from arrow_engine.model import ArrowHeatmapNet


def test_targets_render_peak_offset_and_mask() -> None:
    # 64 px input, stride 2 → 32×32 map. x=33 px → cell 16.5 →
    # peak col 16, offset 0.0; y=20 px → cell 10.0 → peak row 10,
    # offset −0.5.
    centers = torch.tensor([[[33.0, 20.0]]])
    heatmap, offset, mask = render_gaussian_targets(centers, 64, 2, 2.5)
    assert heatmap.shape == (1, 1, 32, 32)
    assert heatmap[0, 0, 10, 16] == 1.0
    assert mask[0, 0, 10, 16] == 1.0
    assert mask.sum() == 1
    assert torch.allclose(offset[0, :, 10, 16], torch.tensor([0.0, -0.5]))
    # Off-peak cells carry no offset supervision.
    assert (offset * (1 - mask)).abs().sum() == 0


def test_targets_skip_out_of_bounds_centers() -> None:
    centers = torch.tensor([[[64.0, 10.0], [10.0, 10.0]]])
    _, _, mask = render_gaussian_targets(centers, 64, 2, 2.5)
    assert mask.sum() == 1


def test_focal_loss_perfect_prediction_is_zero() -> None:
    target = torch.zeros(1, 1, 4, 4)
    target[0, 0, 1, 1] = 1.0
    assert heatmap_focal_loss(target.clone(), target).item() == pytest.approx(
        0.0, abs=1e-6
    )


def test_focal_loss_hand_value() -> None:
    # One peak cell, pred 0.5: −(1−0.5)²·log(0.5), normalized by 1.
    target = torch.ones(1, 1, 1, 1)
    pred = torch.full((1, 1, 1, 1), 0.5)
    expected = -((1 - 0.5) ** 2) * math.log(0.5)
    assert heatmap_focal_loss(pred, target).item() == pytest.approx(expected)


def test_offset_loss_masks_to_peaks() -> None:
    pred = torch.zeros(1, 2, 4, 4)
    pred[0, 0, 1, 1] = 0.5
    target = torch.zeros(1, 2, 4, 4)
    mask = torch.zeros(1, 1, 4, 4)
    mask[0, 0, 1, 1] = 1.0
    assert offset_l1_loss(pred, target, mask).item() == pytest.approx(0.5)


def test_arrow_loss_end_to_end_backprops() -> None:
    net = ArrowHeatmapNet(width=0.5)
    images = torch.rand(1, 3, 128, 128)
    centers = torch.tensor([[[100.0, 120.0], [60.0, 90.0]]])
    heatmap, offset = net(images)
    loss, parts = ArrowLoss()(heatmap, offset, centers, 128)
    assert torch.isfinite(loss)
    assert set(parts) == {"heatmap", "offset"}
    loss.backward()
