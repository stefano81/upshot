"""Coordinate-classification and direct-regression heads for Task B.

The production rim estimator reads four keypoints from a 2-D heatmap
with a hard windowed soft-argmax. That readout is accurate on clean
synthetic faces but can stall when the hard peak lands on clutter:
the gradient only moves inside the window. This module provides two
alternative heads on the same TinyFpn backbone:

- ``RimCoordinateNet`` — SimCC-style 1-D coordinate classification.
  Column/row-averaged features produce independent x/y logits per
  keypoint; the decoded coordinate is the softmax expectation over
  bins. No hard window, no 2-D heatmap, sub-bin precision.
- ``RimRegressionNet`` — direct coordinate regression from a coarse
  spatial pooling of the same features, as a simple baseline.

Both keep the backbone's on-device footprint and return normalized
photo-frame keypoints in top/right/bottom/left order.
"""

from __future__ import annotations

import torch
import torch.nn.functional as F
from torch import nn

from common.tiny_fpn import TinyFpn


def coordinate_expectation(logits: torch.Tensor) -> torch.Tensor:
    """Softmax expectation over the last (bin) dimension, in [0, 1]."""
    bins = logits.shape[-1]
    positions = torch.linspace(
        0.0, 1.0, bins, device=logits.device, dtype=logits.dtype
    )
    return (logits.softmax(dim=-1) * positions).sum(dim=-1)


class RimCoordinateNet(nn.Module):
    """SimCC-style 1-D coordinate classification for four rim points."""

    def __init__(self, width: float = 1.0, bins: int = 512, points: int = 4):
        super().__init__()
        self.bins = bins
        self.backbone = TinyFpn(width)
        cin = self.backbone.out_channels
        self.x_head = nn.Conv1d(cin, points, kernel_size=1)
        self.y_head = nn.Conv1d(cin, points, kernel_size=1)

    def forward(
        self, x: torch.Tensor
    ) -> tuple[torch.Tensor, torch.Tensor, torch.Tensor]:
        features = self.backbone(x)  # B × C × H × W
        # Marginalize the orthogonal axis: column features classify x,
        # row features classify y. The 1×1 heads keep this cheap.
        x_logits = self.x_head(features.mean(dim=2))  # B × 4 × W
        y_logits = self.y_head(features.mean(dim=3))  # B × 4 × H
        if x_logits.shape[-1] != self.bins:
            x_logits = F.interpolate(
                x_logits, size=self.bins, mode="linear", align_corners=False
            )
        if y_logits.shape[-1] != self.bins:
            y_logits = F.interpolate(
                y_logits, size=self.bins, mode="linear", align_corners=False
            )
        keypoints = torch.stack(
            (coordinate_expectation(x_logits), coordinate_expectation(y_logits)),
            dim=-1,
        )
        return keypoints, x_logits, y_logits


class RimRegressionNet(nn.Module):
    """Direct normalized-coordinate regression from coarse spatial
    features. A deliberately simple baseline for the readout study."""

    def __init__(self, width: float = 1.0, hidden: int = 64, points: int = 4):
        super().__init__()
        self.backbone = TinyFpn(width)
        cin = self.backbone.out_channels
        self.pool = nn.AdaptiveAvgPool2d(4)
        self.head = nn.Sequential(
            nn.Flatten(),
            nn.Linear(cin * 4 * 4, hidden),
            nn.ReLU6(inplace=True),
            nn.Linear(hidden, 2 * points),
            nn.Sigmoid(),
        )

    def forward(self, x: torch.Tensor) -> torch.Tensor:
        features = self.pool(self.backbone(x))
        return self.head(features).reshape(-1, self.head[-2].out_features // 2, 2)


class CoordinateLoss(nn.Module):
    """Gaussian-soft-label cross-entropy on x/y coordinate bins."""

    def __init__(
        self,
        bins: int = 512,
        sigma_bins: float = 4.0,
        label_smoothing: float = 0.0,
    ):
        super().__init__()
        self.bins = bins
        self.sigma_bins = sigma_bins
        self.label_smoothing = label_smoothing
        self.register_buffer(
            "grid", torch.arange(bins, dtype=torch.float32), persistent=False
        )

    def _soft_targets(self, centers: torch.Tensor) -> torch.Tensor:
        # centers: B × 4 in [0, 1] → B × 4 × bins
        positions = centers.clamp(0, 1).unsqueeze(-1) * (self.bins - 1)
        soft = torch.exp(
            -0.5 * ((self.grid - positions) / self.sigma_bins) ** 2
        )
        soft = soft / soft.sum(dim=-1, keepdim=True).clamp_min(1e-8)
        if self.label_smoothing > 0:
            soft = (
                (1 - self.label_smoothing) * soft
                + self.label_smoothing / self.bins
            )
        return soft

    def forward(
        self,
        x_logits: torch.Tensor,
        y_logits: torch.Tensor,
        target: torch.Tensor,
    ) -> tuple[torch.Tensor, dict[str, float]]:
        x_target = self._soft_targets(target[:, :, 0])
        y_target = self._soft_targets(target[:, :, 1])
        x_loss = -(x_target * x_logits.log_softmax(dim=-1)).sum(dim=-1).mean()
        y_loss = -(y_target * y_logits.log_softmax(dim=-1)).sum(dim=-1).mean()
        loss = (x_loss + y_loss) / 2
        return loss, {"x": x_loss.item(), "y": y_loss.item()}


class RegressionLoss(nn.Module):
    """Smooth-L1 on normalized coordinates."""

    def __init__(self, beta: float = 0.02):
        super().__init__()
        self.beta = beta

    def forward(
        self, pred: torch.Tensor, target: torch.Tensor
    ) -> tuple[torch.Tensor, dict[str, float]]:
        loss = F.smooth_l1_loss(pred, target, beta=self.beta)
        return loss, {"l1": loss.item()}


if __name__ == "__main__":
    for name, net in (
        ("coordinate", RimCoordinateNet()),
        ("regression", RimRegressionNet()),
    ):
        params = sum(p.numel() for p in net.parameters())
        print(f"{name}: {params:,} params")
    net = RimCoordinateNet()
    keypoints, x_logits, y_logits = net(torch.randn(2, 3, 512, 512))
    assert keypoints.shape == (2, 4, 2)
    assert x_logits.shape == (2, 4, 512)
    assert y_logits.shape == (2, 4, 512)
    print("  coordinate output shapes OK")
    net = RimRegressionNet()
    assert net(torch.randn(2, 3, 512, 512)).shape == (2, 4, 2)
    print("  regression output shape OK")
    for net in (
        RimCoordinateNet(points=16),
        RimRegressionNet(points=16),
    ):
        params = sum(p.numel() for p in net.parameters())
        out = (
            net(torch.randn(1, 3, 512, 512))[0]
            if isinstance(net, RimCoordinateNet)
            else net(torch.randn(1, 3, 512, 512))
        )
        assert out.shape[-2:] == (16, 2), out.shape
        print(f"  16-point {type(net).__name__}: {params:,} params OK")