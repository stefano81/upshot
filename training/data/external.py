"""The external-pool adapter: COCO-format labeled photos in,
training examples out, under the settled label policy
(training/README.md).

Privacy contract: the pool lives OUTSIDE this repo and is never
committed — this module takes its root path (or the
``UPSHOT_EXTERNAL_COCO`` environment variable) and encodes nothing
about any specific pool.

Label policy (decided 2026-12-20):
- task A: impact centers shift toward the exact bbox center by the
  measured fletching displacement (~0.07 face radii, radially);
- task B: circle-accuracy pseudo-labels — exact bbox center (a
  centrally symmetric face's bbox center is its center) plus the
  arrow-anchored radius — kept only when the bbox aspect clears
  the eccentricity gate;
- every example carries ``provenance="external"`` so training never
  mixes label conventions silently (flywheel labels are hit points
  and get no shift).

The arrow-anchored radius and the clipping filter mirror the
validated seed machinery: closed-form r = Σd²/Σ(de) around the
fixed center with MAD outlier rejection, falling back to the bbox
radius; close-up photos whose target box covers ≈ the whole frame
have no trustworthy center and are skipped.
"""

from __future__ import annotations

import json
import math
import re
from dataclasses import dataclass
from pathlib import Path

import torch
import torch.nn.functional as F
from torch.utils.data import Dataset

from data.synthetic import load_image

# The measured fletching displacement: fletching-anchored labels sit
# this many face radii outward of the impact point.
FLETCHING_SHIFT = 0.07
# Rim pseudo-labels are circles; above this bbox aspect the ellipse
# they would have to approximate is too eccentric to pretend.
ASPECT_GATE = 1.25
# A target box covering this share of the frame both ways is a
# clipped close-up: its bbox center is not the face center.
CLIPPED_SHARE = 0.92


@dataclass
class ExternalRecord:
    """One deduplicated source image and its labels."""

    path: Path
    split: str
    source: str
    # Target box (x, y, w, h) in photo pixels, and the photo size.
    box: tuple[float, float, float, float]
    width: int
    height: int
    # Arrow boxes: (center_x, center_y, value, is_x) — class `2` is
    # remapped to X (value 10 + is_x) by the loader.
    arrows: list[tuple[float, float, int, bool]]

    @property
    def center(self) -> tuple[float, float]:
        return (self.box[0] + self.box[2] / 2, self.box[1] + self.box[3] / 2)

    @property
    def bbox_radius(self) -> float:
        return (self.box[2] + self.box[3]) / 4

    @property
    def aspect(self) -> float:
        return max(self.box[2], self.box[3]) / min(self.box[2], self.box[3])

    @property
    def clipped(self) -> bool:
        return (
            self.box[2] >= CLIPPED_SHARE * self.width
            and self.box[3] >= CLIPPED_SHARE * self.height
        )


def _source_name(file_name: str) -> str:
    """Strips the export suffix so augmented copies of one source
    collapse to a single record (first occurrence wins)."""
    name = re.sub(r"\.(jpg|jpeg|png|webp)$", "", file_name, flags=re.I)
    return re.sub(
        r"_(jpg|jpeg|png|webp)\.rf\.[0-9a-f]+$", "", name, flags=re.I
    )


def load_coco(root: str | Path) -> list[ExternalRecord]:
    """Parses train/valid/test splits, deduplicates sources, keeps
    single-target images."""
    root = Path(root)
    records: list[ExternalRecord] = []
    seen: set[str] = set()
    for split in ("train", "valid", "test"):
        json_path = root / split / "_annotations.coco.json"
        if not json_path.exists():
            continue
        coco = json.loads(json_path.read_text())
        id_to_name = {c["id"]: c["name"] for c in coco["categories"]}
        target_id = next(i for i, n in id_to_name.items() if n == "target")
        by_image: dict[int, list[dict]] = {}
        for ann in coco["annotations"]:
            by_image.setdefault(ann["image_id"], []).append(ann)
        for image in coco["images"]:
            source = _source_name(image["file_name"])
            if source in seen:
                continue
            seen.add(source)
            anns = by_image.get(image["id"], [])
            targets = [a for a in anns if a["category_id"] == target_id]
            if len(targets) != 1:
                continue
            box = targets[0]["bbox"]
            arrows = []
            for ann in anns:
                name = id_to_name[ann["category_id"]]
                if not name.isdigit():
                    continue
                b = ann["bbox"]
                value, is_x = (10, True) if name == "2" else (int(name), False)
                arrows.append((b[0] + b[2] / 2, b[1] + b[3] / 2, value, is_x))
            records.append(
                ExternalRecord(
                    path=root / split / image["file_name"],
                    split=split,
                    source=source,
                    box=(float(box[0]), float(box[1]), float(box[2]), float(box[3])),
                    width=int(image["width"]),
                    height=int(image["height"]),
                    arrows=arrows,
                )
            )
    return records


def _expected_radius(value: int, is_x: bool) -> float:
    """Ring midpoint plus the fletching displacement; X sits deeper."""
    if is_x:
        return 0.025 + FLETCHING_SHIFT
    return ((10 - value) + 0.5) / 10 + FLETCHING_SHIFT


def arrow_anchored_radius(
    center: tuple[float, float],
    arrows: list[tuple[float, float, int, bool]],
    bbox_radius: float,
) -> float:
    """Closed-form robust radius fit around the (fixed, exact) bbox
    center — the validated seed math. A joint center+radius fit is
    singular on clustered arrows, which is why the center stays
    fixed; falls back to the bbox radius on any failure."""
    cx, cy = center
    fittable = [a for a in arrows if a[2] >= 2]
    if len(fittable) < 4:
        return bbox_radius
    use = fittable
    radius = bbox_radius
    for _ in range(2):
        sum_dd = sum((x - cx) ** 2 + (y - cy) ** 2 for x, y, _, _ in use)
        sum_de = sum(
            math.hypot(x - cx, y - cy) * _expected_radius(v, x_)
            for x, y, v, x_ in use
        )
        if sum_de <= 0:
            return bbox_radius
        radius = sum_dd / sum_de
        if not math.isfinite(radius) or not (20 < radius < 4000):
            return bbox_radius
        residuals = [
            (
                abs(math.hypot(x - cx, y - cy) / radius - _expected_radius(v, x_)),
                (x, y, v, x_),
            )
            for x, y, v, x_ in use
        ]
        mad = sorted(r for r, _ in residuals)[len(residuals) // 2]
        cutoff = max(0.08, 2.5 * mad)
        kept = [arrow for r, arrow in residuals if r <= cutoff]
        if len(kept) < 4:
            break
        use = kept
    rms = math.sqrt(
        sum(
            (math.hypot(x - cx, y - cy) / radius - _expected_radius(v, x_)) ** 2
            for x, y, v, x_ in use
        )
        / len(use)
    )
    if rms > 0.15:
        return bbox_radius
    return radius


def fletching_shift(
    centers: list[tuple[float, float]],
    face_center: tuple[float, float],
    radius: float,
    shift: float = FLETCHING_SHIFT,
) -> list[tuple[float, float]]:
    """Shifts fletching-anchored centers toward the face center by
    `shift` face radii along the radial direction — the measured
    first-order correction. The residual scatter is what the offset
    head and the confirmation UI absorb."""
    cx, cy = face_center
    shifted = []
    for x, y in centers:
        dx, dy = x - cx, y - cy
        distance = math.hypot(dx, dy)
        if distance <= shift * radius:
            shifted.append((cx, cy))
            continue
        step = shift * radius
        shifted.append((x - dx / distance * step, y - dy / distance * step))
    return shifted


def letterbox(
    image: torch.Tensor, size: int = 512
) -> tuple[torch.Tensor, float, int, int]:
    """Aspect-preserving resize into a (3, size, size) mid-gray
    canvas; returns (tensor, scale, pad_x, pad_y) so photo-pixel
    points map forward: letterbox = photo·scale + pad."""
    _, height, width = image.shape
    scale = size / max(height, width)
    new_h, new_w = round(height * scale), round(width * scale)
    resized = F.interpolate(
        image.unsqueeze(0), size=(new_h, new_w), mode="bilinear"
    ).squeeze(0)
    out = torch.full((3, size, size), 0.5)
    pad_y, pad_x = (size - new_h) // 2, (size - new_w) // 2
    out[:, pad_y : pad_y + new_h, pad_x : pad_x + new_w] = resized
    return out, scale, pad_x, pad_y


def _rectify(
    image: torch.Tensor,
    center: tuple[float, float],
    radius: float,
    size: int,
) -> torch.Tensor:
    """Warps the photo to the face square through the circle seed
    (center + radius → unit circle), edge-replicated like the app's
    `rectifyToFace`."""
    _, height, width = image.shape
    half = (size - 1) / 2
    grid_y, grid_x = torch.meshgrid(
        torch.arange(size, dtype=torch.float32),
        torch.arange(size, dtype=torch.float32),
        indexing="ij",
    )
    photo_x = center[0] + (grid_x.reshape(-1) - half) / half * radius
    photo_y = center[1] + (grid_y.reshape(-1) - half) / half * radius
    norm = torch.stack(
        [2 * photo_x / (width - 1) - 1, 2 * photo_y / (height - 1) - 1],
        dim=1,
    )
    return (
        F.grid_sample(
            image.unsqueeze(0),
            norm.reshape(1, size, size, 2),
            mode="bilinear",
            padding_mode="border",
            align_corners=True,
        ).squeeze(0)
    )


def collate_arrow(batch: list) -> tuple:
    """Stacks images, pads centers with (−1, −1) — the target
    renderer skips out-of-bounds centers — and lists provenance."""
    images = torch.stack([item[0] for item in batch])
    longest = max(len(item[1]) for item in batch)
    centers = torch.full((len(batch), longest, 2), -1.0)
    for index, (_, item_centers, _) in enumerate(batch):
        centers[index, : len(item_centers)] = item_centers
    return images, centers, [item[2] for item in batch]


def collate_rim(batch: list) -> tuple:
    return (
        torch.stack([item[0] for item in batch]),
        torch.stack([item[1] for item in batch]),
        [item[2] for item in batch],
    )


class ArrowExternal(Dataset):
    """Task A examples: photos rectified through the GT-anchored
    seed, fletching-shifted impact centers in rectified pixels."""

    def __init__(self, root: str | Path, size: int = 512):
        self.size = size
        self.records = [
            record
            for record in load_coco(root)
            if not record.clipped and record.arrows
        ]

    def __len__(self) -> int:
        return len(self.records)

    def __getitem__(self, index: int) -> tuple[torch.Tensor, torch.Tensor, str]:
        record = self.records[index]
        image = load_image(record.path)
        center = record.center
        radius = arrow_anchored_radius(
            center, record.arrows, record.bbox_radius
        )
        shifted = fletching_shift(
            [(arrow[0], arrow[1]) for arrow in record.arrows],
            center,
            radius,
        )
        half = (self.size - 1) / 2
        centers = torch.tensor(
            [
                [
                    (x - center[0]) / radius * half + half,
                    (y - center[1]) / radius * half + half,
                ]
                for x, y in shifted
            ]
        )
        rectified = _rectify(image, center, radius, self.size)
        return rectified, centers, "external"


class RimExternal(Dataset):
    """Task B examples: letterboxed photos, circle pseudo-labels,
    eccentricity-gated. ``skipped`` counts what the gate removed."""

    def __init__(
        self,
        root: str | Path,
        size: int = 512,
        aspect_gate: float = ASPECT_GATE,
    ):
        self.size = size
        self.aspect_gate = aspect_gate
        usable = [
            record for record in load_coco(root) if not record.clipped
        ]
        self.records = [
            record for record in usable if record.aspect <= aspect_gate
        ]
        self.skipped = len(usable) - len(self.records)

    def __len__(self) -> int:
        return len(self.records)

    def __getitem__(self, index: int) -> tuple[torch.Tensor, torch.Tensor, str]:
        record = self.records[index]
        image = load_image(record.path)
        boxed, scale, pad_x, pad_y = letterbox(image, self.size)
        center = record.center
        radius = arrow_anchored_radius(
            center, record.arrows, record.bbox_radius
        )
        rim = [
            (center[0], center[1] - radius),  # top
            (center[0] + radius, center[1]),  # right
            (center[0], center[1] + radius),  # bottom
            (center[0] - radius, center[1]),  # left
        ]
        keypoints = torch.tensor(
            [
                [
                    (x * scale + pad_x) / (self.size - 1),
                    (y * scale + pad_y) / (self.size - 1),
                ]
                for x, y in rim
            ]
        )
        return boxed, keypoints, "external"
