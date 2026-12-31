"""Random zoom augmentation for Task A.

Holes on real faces differ in size by a factor of two or more between
sources (a thin shaft on a 40 cm face is about 5 px at 512, a thick one
about 12 px). Zooming a random window of the face makes the same hole
appear at several sizes, so one model learns them all.
"""

from __future__ import annotations

import math

import torch
import torch.nn.functional as F
from torch.utils.data import Dataset


def zoom_window(image, centers, scale: float, cx: float, cy: float):
    """Upsample by ``scale`` and crop the original-size window at (cx, cy).

    ``cx``/``cy`` are in the original frame and clamp so the window stays
    inside the upsampled image. Centers outside the window are dropped.
    Pixel-index coordinates: x' = (x + 0.5) * scale - 0.5.
    """
    size = image.shape[-1]
    big = F.interpolate(
        image.unsqueeze(0), scale_factor=scale, mode="bicubic", align_corners=False
    )[0].clamp(0.0, 1.0)
    side = big.shape[-1]
    left = int(round(min(max(cx * scale - size / 2, 0), side - size)))
    top = int(round(min(max(cy * scale - size / 2, 0), side - size)))
    crop = big[:, top : top + size, left : left + size]
    points = centers.reshape(-1, 2).clone()
    points[:, 0] = (points[:, 0] + 0.5) * scale - 0.5 - left
    points[:, 1] = (points[:, 1] + 0.5) * scale - 0.5 - top
    inside = (
        (points[:, 0] >= 0)
        & (points[:, 0] <= size - 1)
        & (points[:, 1] >= 0)
        & (points[:, 1] <= size - 1)
    )
    return crop, points[inside]


class ZoomedArrowDataset(Dataset):
    """Zooms a random window by a log-uniform factor in ``[1, max_zoom]``.

    With probability ``1 - share`` the image is returned unchanged. The
    window is centred on a random label (so it contains holes) or, for
    unlabelled images, a random point. Randomness follows a per-instance
    call counter, so use it with ``num_workers=0``.
    """

    def __init__(self, base, *, max_zoom: float = 2.5, share: float = 0.7, seed=0):
        self.base = base
        self.max_zoom = max_zoom
        self.share = share
        self.seed = seed
        self.calls = 0

    def __len__(self) -> int:
        return len(self.base)

    def __getitem__(self, index: int):
        image, centers, provenance = self.base[index]
        generator = torch.Generator().manual_seed(self.seed + self.calls)
        self.calls += 1
        if float(torch.rand(1, generator=generator)) >= self.share:
            return image, centers, provenance
        scale = math.exp(
            float(torch.rand(1, generator=generator)) * math.log(self.max_zoom)
        )
        size = image.shape[-1]
        points = centers.reshape(-1, 2)
        if len(points):
            pick = int(torch.randint(len(points), (1,), generator=generator))
            cx, cy = float(points[pick, 0]), float(points[pick, 1])
        else:
            cx = float(torch.rand(1, generator=generator)) * size
            cy = float(torch.rand(1, generator=generator)) * size
        image, centers = zoom_window(image, centers, scale, cx, cy)
        return image, centers, provenance
