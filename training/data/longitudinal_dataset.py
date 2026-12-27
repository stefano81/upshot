"""Manifest-backed training samples from longitudinal rounds.

The generator writes rectified spot images, exact hole centers, and
photo-frame rim keypoints to ``samples.jsonl``. These adapters expose
them in the training stack's ``(image, labels, provenance)`` shape, so
a synthetic arm and a real-texture arm can share one loader and one
sampler policy.
"""

from __future__ import annotations

import json
from pathlib import Path

import torch
import torch.nn.functional as F
from torch.utils.data import Dataset

from data.external import letterbox
from data.synthetic import load_image


class LongitudinalRimDataset(Dataset):
    """One split of a longitudinal dataset for Task B alignment.

    Returns ``(photo, rim_keypoints_norm, provenance)`` where keypoints
    are the four rim extremes (top, right, bottom, left) in normalized
    image coordinates, matching ``RimSynthetic``'s contract.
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
        image = load_image(self.root / sample["photo"])
        if image.shape[-2:] != (self.size, self.size):
            image = F.interpolate(
                image.unsqueeze(0),
                size=(self.size, self.size),
                mode="bilinear",
                align_corners=False,
            ).squeeze(0)
        keypoints = torch.tensor(
            sample["rim_keypoints_norm"], dtype=torch.float32
        ).reshape(4, 2)
        return image, keypoints, self.provenance


class RimAnnotationDataset(Dataset):
    """Human-verified rim keypoints from the local annotator.

    Reads the annotator's manifest plus ``annotations.json``, keeps
    reviewed items with four rim points, and letterboxes the original
    photo exactly like the Task B training adapters. Keypoints are
    returned normalized to the letterboxed frame.
    """

    def __init__(
        self,
        manifest_path: str | Path,
        *,
        annotations_path: str | Path | None = None,
        size: int = 512,
        status: str = "ok",
        provenance: str = "human-rim",
    ):
        self.manifest_path = Path(manifest_path)
        self.size = size
        self.provenance = provenance
        manifest = json.loads(self.manifest_path.read_text())
        annotations_path = (
            Path(annotations_path)
            if annotations_path is not None
            else self.manifest_path.parent / "annotations.json"
        )
        annotations = json.loads(annotations_path.read_text())["items"]
        self.items = []
        for item in manifest["items"]:
            annotation = annotations.get(item["id"])
            if annotation is None or annotation.get("status") != status:
                continue
            if len(annotation.get("rim", [])) != 4:
                continue
            self.items.append((item, annotation))
        if not self.items:
            raise ValueError(f"no {status!r} rim annotations")

    def __len__(self) -> int:
        return len(self.items)

    def __getitem__(self, index: int):
        item, annotation = self.items[index]
        image = load_image(item["path"])
        boxed, scale, pad_x, pad_y = letterbox(image, self.size)
        points = torch.tensor(annotation["rim"], dtype=torch.float32)
        points = points * scale
        points[:, 0] += pad_x
        points[:, 1] += pad_y
        points = points / (self.size - 1)
        return boxed, points, self.provenance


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
