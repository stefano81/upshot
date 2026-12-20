"""Training-time augmentation.

Only impulse noise for now: the measured training regime includes
salt-and-pepper, and the model must see it (the classical engines
needed a median prefilter for the same reason). Geometric
augmentation — flips, rotations, keystone — belongs with data
preparation, where targets must transform with the image.
"""

from __future__ import annotations

import torch


def salt_and_pepper(
    images: torch.Tensor,
    impulse_share: float = 0.10,
    generator: torch.Generator | None = None,
) -> torch.Tensor:
    """Impulse noise on a (B, C, H, W) batch in [0, 1].

    A share of PIXELS — all channels alike, so the impulse is a
    luminance extreme, matching how speckle reads — becomes pure
    white or black with even odds. Deterministic under a seeded
    generator; CPU tensors (the generator's device must match the
    tensor's).
    """
    b, _, h, w = images.shape
    mask = torch.rand((b, 1, h, w), generator=generator) < impulse_share
    values = (torch.rand((b, 1, h, w), generator=generator) < 0.5).to(
        images.dtype
    )
    return torch.where(mask, values, images)
