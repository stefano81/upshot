"""Task B losses: coordinate L1 through the windowed soft-argmax, a
spread regularizer keeping the response maps peaked, and a
confidence BCE calibrated to keypoint tolerance.

The coordinate loss optimizes the quantity the chain consumes (the
four rim points) because the readout is differentiable end-to-end;
the spread regularizer does the DSNT distribution-matching job
target-free — peaked unimodal maps score ~0, flat or bimodal maps
(the two-faces failure) score high; the confidence learns "are my
keypoints within tolerance", which is what the chain gates on.
"""

from __future__ import annotations

from collections.abc import Sequence

import torch
import torch.nn.functional as F
from torch import nn


def keypoint_l1_loss(
    pred: torch.Tensor,
    target: torch.Tensor,
    channel_weights: torch.Tensor | None = None,
) -> torch.Tensor:
    """Mean L1 over (B, 4, 2), in letterbox-normalized units.

    ``channel_weights``: optional per-keypoint weights (shape (4,)) —
    a channel that trains poorly (the measured top-channel rim bias)
    gets a larger share of the gradient. A weighted mean: all-ones
    weights reproduce the unweighted loss exactly.
    """
    diff = (pred - target).abs()
    if channel_weights is None:
        return diff.mean()
    weights = channel_weights.reshape(1, 4, 1).to(diff)
    return (diff * weights).sum() / (weights.sum() * diff.shape[0] * 2)


def spread_regularizer(probs: torch.Tensor) -> torch.Tensor:
    """Mean squared spread of each keypoint's distribution around its
    own centroid, in normalized units.

    ``probs``: (B, K, H, W) spatial softmax maps. A tight unimodal
    peak scores near zero; a uniform map scores 2/12 (the variance
    of uniform [0, 1] per axis); a bimodal map scores by its mode
    separation — exactly the shapes that would corrupt the
    windowed soft-argmax.
    """
    b, k, h, w = probs.shape
    xs = (torch.arange(w, device=probs.device, dtype=torch.float32) + 0.5) / w
    ys = (torch.arange(h, device=probs.device, dtype=torch.float32) + 0.5) / h
    cx = (probs * xs.reshape(1, 1, 1, w)).sum(dim=(-2, -1), keepdim=True)
    cy = (probs * ys.reshape(1, 1, h, 1)).sum(dim=(-2, -1), keepdim=True)
    d2 = (xs.reshape(1, 1, 1, w) - cx) ** 2 + (ys.reshape(1, 1, h, 1) - cy) ** 2
    return (probs * d2).sum(dim=(-2, -1)).mean()


def confidence_bce_loss(
    pred_conf: torch.Tensor,
    keypoint_error: torch.Tensor,
    tolerance: float,
) -> torch.Tensor:
    """BCE of the confidence head against the per-sample indicator
    mean |Δkeypoint| ≤ tolerance. A hard target — v1 honesty: the
    chain's gate is binary, so the confidence is trained to predict
    the binary outcome it actually decides."""
    target = (keypoint_error <= tolerance).float()
    return F.binary_cross_entropy(pred_conf.clamp(1e-6, 1 - 1e-6), target)


class RimLoss(nn.Module):
    """Coordinate L1 + spread regularizer + confidence BCE.

    ``channel_weights`` upweights chosen keypoint channels in the
    coordinate L1 only — the confidence target keeps scoring the
    TRUE per-sample error (all four channels, unweighted), because
    the chain's gate cares about reality, not the training emphasis.
    """

    def __init__(
        self,
        spread_weight: float = 1.0,
        confidence_weight: float = 0.5,
        tolerance: float = 0.02,
        channel_weights: Sequence[float] | None = None,
    ):
        super().__init__()
        self.spread_weight = spread_weight
        self.confidence_weight = confidence_weight
        # 0.02 of the 512² letterbox ≈ 10 px — the order the manual
        # taps and the classical refinement tolerate.
        self.tolerance = tolerance
        self.channel_weights = (
            torch.tensor(channel_weights, dtype=torch.float32)
            if channel_weights is not None
            else None
        )

    def forward(
        self,
        keypoints: torch.Tensor,
        confidence: torch.Tensor,
        probs: torch.Tensor,
        target_kp: torch.Tensor,
    ) -> tuple[torch.Tensor, dict[str, float]]:
        l1 = keypoint_l1_loss(keypoints, target_kp, self.channel_weights)
        spread = spread_regularizer(probs)
        error = (keypoints - target_kp).abs().mean(dim=(1, 2))
        conf = confidence_bce_loss(confidence, error, self.tolerance)
        loss = l1 + self.spread_weight * spread + self.confidence_weight * conf
        return loss, {
            "keypoint": l1.item(),
            "spread": spread.item(),
            "confidence": conf.item(),
        }
