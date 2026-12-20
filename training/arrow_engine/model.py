"""Task A — the learned hole detector, the NN twin of PeakEngine.

Contract mirrors ``ArrowRecognitionEngine``
(upshot/recognition/engine.dart): the rectified face in, arrow
candidates out — geometry only, never scores, never the database.

Input: the rectified face, RGB, at the face's recognition
resolution. The net is fully convolutional; holes are 8–13 px
depending on the face, and training must cover both scales.

Output, per cell of the stride-2 heatmap (stride 4 was rejected
2026-12-20 on the touching-holes arithmetic: 8 px holes sit 2 cells
apart at stride 4 — near-one-hot Gaussian territory — while stride 2
gives 4-cell spacing and trainable σ ≈ hole radius):

- ``heatmap`` — 1 channel, sigmoid: P(arrow impact center in cell);
- ``offset`` — 2 channels, linear: sub-pixel refinement in CELL
  units, added to the cell center then ×2 to pixels at decode.

Decode stays in Dart — local maxima → offset refine → NMS at hole
diameter → face coordinates — the same funnel shape PeakEngine
already runs, so the instrumented-harness pattern carries over and
the learned engine enters the same scenario suites
(test/recognition/hole_detector_scenarios.dart).
"""

from __future__ import annotations

import torch
from torch import nn

from common.tiny_fpn import TinyFpn


class _Head(nn.Module):
    """1×1 reduce → 3×3 predict: cheap at stride-4 resolution."""

    def __init__(self, cin: int, out: int, activate: bool):
        super().__init__()
        self.reduce = nn.Sequential(
            nn.Conv2d(cin, 24, 1, bias=False),
            nn.BatchNorm2d(24),
            nn.ReLU6(inplace=True),
        )
        self.predict = nn.Conv2d(24, out, 3, padding=1)
        self.activate = nn.Sigmoid() if activate else nn.Identity()

    def forward(self, x: torch.Tensor) -> torch.Tensor:
        return self.activate(self.predict(self.reduce(x)))


class ArrowHeatmapNet(nn.Module):
    """Impact-point heatmap + sub-pixel offset on the rectified face."""

    def __init__(self, width: float = 1.0):
        super().__init__()
        self.backbone = TinyFpn(width)
        self.heatmap = _Head(self.backbone.out_channels, 1, activate=True)
        self.offset = _Head(self.backbone.out_channels, 2, activate=False)

    def forward(self, x: torch.Tensor) -> tuple[torch.Tensor, torch.Tensor]:
        features = self.backbone(x)
        return self.heatmap(features), self.offset(features)


if __name__ == "__main__":
    net = ArrowHeatmapNet()
    params = sum(p.numel() for p in net.parameters())
    print(f"ArrowHeatmapNet: {params:,} params (width 1.0)")
    net.eval()
    with torch.no_grad():
        for size in (512, 1024):
            heat, off = net(torch.randn(1, 3, size, size))
            assert heat.shape == (1, 1, size // 2, size // 2), heat.shape
            assert off.shape == (1, 2, size // 2, size // 2), off.shape
            assert heat.min() >= 0.0 and heat.max() <= 1.0
            print(
                f"  input {size}² → heatmap {tuple(heat.shape)}, "
                f"offset {tuple(off.shape)}"
            )
    print("smoke OK")
