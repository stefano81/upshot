"""Manifest-backed arrow-detection samples from longitudinal rounds.

The generator writes rectified spot images and exact hole centers to
``samples.jsonl``. This adapter exposes them in the training stack's
``(image, centers, provenance)`` shape, so a synthetic arm and a
real-texture arm can share one loader and one sampler policy.
"""

from __future__ import annotations

import json
from pathlib import Path

import torch
import torch.nn.functional as F
from torch.utils.data import Dataset

from data.synthetic import load_image


class LongitudinalArrowDataset(Dataset):
    """One split of a generated longitudinal dataset.

    ``size`` is the training input resolution. Centers are scaled with
    the pixel-center convention when the stored rectification differs.
    """

    def __init__(
        self,
        root: str | Path,
        split: str,
        *,
        size: int = 512,
        provenance: str = "synthetic",
    ):
        self.root = Path(root)
        self.size = size
        self.provenance = provenance
        manifest = json.loads((self.root / "manifest.json").read_text())
        self.resolution = int(manifest["rectified"])
        self.samples = []
        for line in (self.root / "samples.jsonl").read_text().splitlines():
            sample = json.loads(line)
            if sample["split"] == split:
                self.samples.append(sample)
        if not self.samples:
            raise ValueError(f"no {split!r} samples in {self.root}")

    def __len__(self) -> int:
        return len(self.samples)

    def __getitem__(self, index: int):
        sample = self.samples[index]
        image = load_image(self.root / sample["image"])
        if image.shape[-2:] != (self.size, self.size):
            image = F.interpolate(
                image.unsqueeze(0),
                size=(self.size, self.size),
                mode="bilinear",
                align_corners=False,
            ).squeeze(0)
        centers = torch.tensor(
            sample["hole_centers_px"], dtype=torch.float32
        ).reshape(-1, 2)
        centers = centers * ((self.size - 1) / (self.resolution - 1))
        return image, centers, self.provenance
