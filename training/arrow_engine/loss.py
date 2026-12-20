"""Task A losses: CenterNet-style heatmap focal + sub-pixel offset L1.

Targets render from impact centers in input pixels: the heatmap is
a max-composition of Gaussians (σ ≈ hole radius in cells, peak
cells forced to 1), the offset target is the sub-cell remainder at
each peak cell and is supervised only there.
"""

from __future__ import annotations

import math

import torch
from torch import nn


def render_gaussian_targets(
    centers_px: torch.Tensor,
    size: int,
    stride: int,
    sigma_cells: float,
) -> tuple[torch.Tensor, torch.Tensor, torch.Tensor]:
    """Renders training targets from impact centers.

    ``centers_px``: (B, N, 2) impact centers in input pixels (x, y).
    Returns ``(heatmap (B,1,H,W) with peaks 1, offset (B,2,H,W) in
    cell units, peak mask (B,1,H,W))``. Cell (row j, col i) covers
    input pixels [i*stride, (i+1)*stride); its center is (i+0.5)
    cells, and the offset target is center/stride − (peak + 0.5).
    """
    b, n, _ = centers_px.shape
    hw = size // stride
    device = centers_px.device
    heatmap = torch.zeros(b, 1, hw, hw, device=device)
    offset = torch.zeros(b, 2, hw, hw, device=device)
    mask = torch.zeros(b, 1, hw, hw, device=device)
    radius = math.ceil(3 * sigma_cells)
    for bi in range(b):
        for ni in range(n):
            x, y = centers_px[bi, ni].tolist()
            if not (0.0 <= x < size and 0.0 <= y < size):
                continue
            cx, cy = x / stride, y / stride
            ix, iy = min(int(cx), hw - 1), min(int(cy), hw - 1)
            offset[bi, 0, iy, ix] = cx - (ix + 0.5)
            offset[bi, 1, iy, ix] = cy - (iy + 0.5)
            mask[bi, 0, iy, ix] = 1.0
            x0, x1 = max(0, ix - radius), min(hw, ix + radius + 1)
            y0, y1 = max(0, iy - radius), min(hw, iy + radius + 1)
            gx = torch.arange(x0, x1, device=device, dtype=torch.float32) + 0.5
            gy = torch.arange(y0, y1, device=device, dtype=torch.float32) + 0.5
            d2 = (gx.reshape(1, -1) - cx) ** 2 + (gy.reshape(-1, 1) - cy) ** 2
            blob = torch.exp(-d2 / (2 * sigma_cells**2))
            window = heatmap[bi, 0, y0:y1, x0:x1]
            heatmap[bi, 0, y0:y1, x0:x1] = torch.maximum(window, blob)
            # The peak cell is exactly 1 so the focal loss's positive
            # mask always finds it, however the center falls.
            heatmap[bi, 0, iy, ix] = 1.0
    return heatmap, offset, mask


def heatmap_focal_loss(
    pred: torch.Tensor,
    target: torch.Tensor,
    alpha: float = 2.0,
    beta: float = 4.0,
    eps: float = 1e-12,
) -> torch.Tensor:
    """CenterNet penalty-reduced focal loss.

    Peak cells: (1−p)^α · −log p. Background: (1−t)^β · p^α ·
    −log(1−p) — down-weighted near peaks by the Gaussian target t.
    Normalized by the peak count.
    """
    pos = (target >= 0.99).float()
    num_pos = pos.sum().clamp_min(1.0)
    pos_loss = (1 - pred).pow(alpha) * torch.log(pred.clamp_min(eps)) * pos
    neg_loss = (
        (1 - target).pow(beta)
        * pred.pow(alpha)
        * torch.log((1 - pred).clamp_min(eps))
        * (1 - pos)
    )
    return -(pos_loss.sum() + neg_loss.sum()) / num_pos


def offset_l1_loss(
    pred: torch.Tensor, target: torch.Tensor, mask: torch.Tensor
) -> torch.Tensor:
    """Masked L1: the mean |Δx| + |Δy| per peak, in cell units."""
    if mask.sum() == 0:
        return pred.new_zeros(())
    diff = (pred - target).abs() * mask  # mask broadcasts over channels
    return diff.sum() / mask.sum().clamp_min(1.0)


class ArrowLoss(nn.Module):
    """Focal heatmap + masked offset L1, with target rendering.

    ``sigma_cells`` defaults to ~hole radius at stride 2 (holes are
    8–13 px → 2–3.25 cells); data preparation may override per batch
    when it knows the true hole scale.
    """

    def __init__(
        self,
        stride: int = 2,
        sigma_cells: float = 2.5,
        alpha: float = 2.0,
        beta: float = 4.0,
        offset_weight: float = 1.0,
    ):
        super().__init__()
        self.stride = stride
        self.sigma_cells = sigma_cells
        self.alpha = alpha
        self.beta = beta
        self.offset_weight = offset_weight

    def forward(
        self,
        pred_heatmap: torch.Tensor,
        pred_offset: torch.Tensor,
        centers_px: torch.Tensor,
        size: int,
    ) -> tuple[torch.Tensor, dict[str, float]]:
        heatmap, offset, mask = render_gaussian_targets(
            centers_px, size, self.stride, self.sigma_cells
        )
        heat = heatmap_focal_loss(pred_heatmap, heatmap, self.alpha, self.beta)
        off = offset_l1_loss(pred_offset, offset, mask)
        loss = heat + self.offset_weight * off
        return loss, {"heatmap": heat.item(), "offset": off.item()}
