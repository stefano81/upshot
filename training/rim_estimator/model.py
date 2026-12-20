"""Task B — the learned rim estimator, stage 0 of the calibration chain.

Contract mirrors the chain's estimators (upshot/recognition/
auto_calibration.dart): the processed photo in, and either a
calibration or a DECLINE with a reason — low confidence declines,
and the chain falls through to contour → gradient vote → zone
profile exactly as today. The Dart side builds
``Homography.fromPointPairs`` from the four rim points, the same
path manual calibration taps feed, then backstops the accept with a
geometric quadrilateral sanity check (right right of left, top
above bottom, plausible aspect and size) — classical, cheap, and
independent of anything the model learned.

Input: the processed photo, letterboxed to a fixed square (aspect
preserved; the letterbox transform travels with the output so the
points map back to photo pixels).

Output (decided 2026-12-20 — windowed soft-argmax IN the model):

- ``keypoints`` — (4, 2) floats in [0, 1] of the letterboxed frame,
  ordered top, right, bottom, left of the outer ring — the manual
  calibration tap order;
- ``confidence`` — one float in [0, 1], trained to calibrate the
  chain's accept/decline gate;
- ``heatmaps`` — the four full response maps: SECONDARY debug
  outputs. Production Dart ignores them; the debug harness overlays
  them, so the recognition-debugging protocol keeps its pictures.

Why windowed: a global soft-argmax assumes each channel is
unimodal — two faces in frame would pull the expectation between
the peaks, silently. The readout takes the hard peak first, then
the probability-weighted expectation within ``window_cells`` of it,
so a distant second mode cannot reach the average. The arithmetic
stays float end-to-end (argmax, floor, div, compare, reduce) — no
integer modulo ops, clean LiteRT conversion.

Label provenance (decided 2026-12-20, staged): synthetic
pretraining (labels exact by construction) fine-tuned on external
pseudo-labels at circle accuracy as a BOOTSTRAP (a face's bbox
center is exact under affine views; the radius comes from
arrow-anchored fits, eccentricity-gated) — the flywheel is the
load-bearing source: a confirmed run's recorded homography maps
the face-space unit circle to the photo-space rim exactly, with no
annotation effort. v1 scope: single-spot faces (four keypoints);
3-spot extends to twelve channels later.
"""

from __future__ import annotations

import torch
from torch import nn

from common.tiny_fpn import TinyFpn


class RimKeypointNet(nn.Module):
    """Four rim keypoints + confidence, windowed soft-argmax in-model."""

    def __init__(self, width: float = 1.0, window_cells: int = 8):
        super().__init__()
        self.backbone = TinyFpn(width)
        cin = self.backbone.out_channels
        self.keypoint_logits = nn.Sequential(
            nn.Conv2d(cin, 24, 1, bias=False),
            nn.BatchNorm2d(24),
            nn.ReLU6(inplace=True),
            nn.Conv2d(24, 4, 3, padding=1),
        )
        self.confidence = nn.Sequential(
            nn.AdaptiveAvgPool2d(1),
            nn.Flatten(),
            nn.Linear(cin, 1),
        )
        self.window_cells = window_cells

    def forward(
        self, x: torch.Tensor
    ) -> tuple[torch.Tensor, torch.Tensor, torch.Tensor]:
        features = self.backbone(x)
        logits = self.keypoint_logits(features)  # B × 4 × H × W
        b, k, h, w = logits.shape
        flat = logits.reshape(b, k, h * w)
        probs = torch.softmax(flat, dim=-1).reshape(b, k, h, w)

        # Hard peak per channel, in float arithmetic (floor/div/mul/
        # sub — no int modulo, so the graph converts cleanly).
        peak = flat.argmax(dim=-1).to(torch.float32)  # B × K
        peak_y = torch.floor(peak / w)
        peak_x = peak - peak_y * w

        # Square window around the peak: the expectation cannot see
        # a distant second mode (another face in frame).
        gx = torch.arange(w, device=x.device, dtype=torch.float32)
        gy = torch.arange(h, device=x.device, dtype=torch.float32)
        in_x = (
            gx.reshape(1, 1, 1, w) - peak_x.reshape(b, k, 1, 1)
        ).abs() <= self.window_cells
        in_y = (
            gy.reshape(1, 1, h, 1) - peak_y.reshape(b, k, 1, 1)
        ).abs() <= self.window_cells
        windowed = probs * (in_x & in_y).to(probs.dtype)
        windowed = windowed / windowed.sum(dim=(-2, -1), keepdim=True).clamp_min(
            1e-8
        )

        # Soft-argmax within the window, on cell-center coordinates.
        xs = (gx + 0.5) / w
        ys = (gy + 0.5) / h
        cx = (windowed * xs.reshape(1, 1, 1, w)).sum(dim=(-2, -1))  # B × K
        cy = (windowed * ys.reshape(1, 1, h, 1)).sum(dim=(-2, -1))  # B × K
        keypoints = torch.stack((cx, cy), dim=-1)  # B × 4 × 2 (T R B L)
        confidence = torch.sigmoid(self.confidence(features)).reshape(-1)
        return keypoints, confidence, probs


if __name__ == "__main__":
    net = RimKeypointNet()
    params = sum(p.numel() for p in net.parameters())
    print(f"RimKeypointNet: {params:,} params (width 1.0, window 8 cells)")
    net.eval()
    with torch.no_grad():
        keypoints, confidence, heatmaps = net(torch.randn(2, 3, 512, 512))
        assert keypoints.shape == (2, 4, 2), keypoints.shape
        assert confidence.shape == (2,), confidence.shape
        assert heatmaps.shape == (2, 4, 256, 256), heatmaps.shape
        assert keypoints.min() >= 0.0 and keypoints.max() <= 1.0
        assert confidence.min() >= 0.0 and confidence.max() <= 1.0
        sums = heatmaps.sum(dim=(-2, -1))
        assert torch.allclose(sums, torch.ones_like(sums), atol=1e-3), sums
        print(
            f"  input 512² → keypoints {tuple(keypoints.shape)} in [0,1], "
            f"confidence {tuple(confidence.shape)} in [0,1], "
            f"heatmaps {tuple(heatmaps.shape)} (debug output)"
        )
    print("smoke OK")
