"""Datasets built from the local annotator's reviewed images.

The five-photo external check: 3-spot sheets with per-spot rim groups
and hole centers. Task A rectifies each spot through its annotated
rim (an oracle calibration, isolating the detector). Task B crops
each spot with a margin and letterboxes it, keeping the rim
keypoints in the single-face model's intended regime.

Both datasets are evaluation-only by default: the images are new,
source-disjoint from the training pools and real bases.
"""

from __future__ import annotations

import json
from pathlib import Path

import torch
import torch.nn.functional as F
from torch.utils.data import Dataset

from data.external import letterbox
from data.synthetic import _apply_h, _homography_from_pairs, load_image

_RIM_TARGET = torch.tensor(
    [[0.0, -1.0], [1.0, 0.0], [0.0, 1.0], [-1.0, 0.0]]
)


def _rim_groups(annotation: dict) -> list[list[list[float]]]:
    raw = annotation.get("rim", [])
    if not raw:
        return []
    if isinstance(raw[0][0], (int, float)):
        return [raw]
    return raw


def _photo_to_face(rim: list[list[float]]) -> torch.Tensor:
    return _homography_from_pairs(
        torch.tensor(rim, dtype=torch.float32), _RIM_TARGET
    )


def _rectify(image: torch.Tensor, photo_to_face: torch.Tensor, size: int):
    height, width = image.shape[-2:]
    grid_y, grid_x = torch.meshgrid(
        torch.arange(size, dtype=torch.float32),
        torch.arange(size, dtype=torch.float32),
        indexing="ij",
    )
    face = torch.stack(
        [
            2 * grid_x.reshape(-1) / (size - 1) - 1,
            2 * grid_y.reshape(-1) / (size - 1) - 1,
        ],
        dim=1,
    )
    photo = _apply_h(torch.linalg.inv(photo_to_face), face)
    norm = photo.clone()
    norm[:, 0] = 2 * photo[:, 0] / (width - 1) - 1
    norm[:, 1] = 2 * photo[:, 1] / (height - 1) - 1
    return F.grid_sample(
        image.unsqueeze(0),
        norm.reshape(1, size, size, 2),
        mode="bilinear",
        padding_mode="border",
        align_corners=True,
    ).squeeze(0)


def _reviewed_items(manifest_path, annotations_path, status):
    manifest = json.loads(Path(manifest_path).read_text())
    annotations_path = (
        Path(annotations_path)
        if annotations_path is not None
        else Path(manifest_path).parent / "annotations.json"
    )
    annotations = json.loads(annotations_path.read_text())["items"]
    for item in manifest["items"]:
        annotation = annotations.get(item["id"])
        if annotation is None or annotation.get("status") != status:
            continue
        yield item, annotation


class AnnotatedRectifiedDataset(Dataset):
    """Task A: human-marked holes on already-rectified real faces.

    The base-audit pack stores images at the app's 512 px recognition
    size, so no rim homography is needed: the marked centers are used
    directly, scaled with the pixel-center convention when a different
    training size is requested. ``sources`` restricts the pack to a
    source-disjoint split; related rectifications must be grouped by
    the caller before they reach this adapter.
    """

    def __init__(
        self,
        manifest_path,
        *,
        annotations_path=None,
        size: int = 512,
        status: str = "clean",
        sources=None,
        inside_face: bool = True,
    ):
        self.size = size
        wanted = set(sources) if sources is not None else None
        self.samples = []
        for item, annotation in _reviewed_items(
            manifest_path, annotations_path, status
        ):
            if wanted is not None and item.get("source_id") not in wanted:
                continue
            width = int(item.get("width") or size)
            height = int(item.get("height") or size)
            cx, cy = (width - 1) / 2, (height - 1) / 2
            radius = min(cx, cy)
            holes = []
            for _, x, y in annotation.get("holes", []):
                if inside_face and radius > 0:
                    inside = (x - cx) ** 2 + (y - cy) ** 2 <= radius**2
                    if not inside:
                        continue
                holes.append((float(x), float(y)))
            self.samples.append((item, holes))
        if not self.samples:
            raise ValueError(f"no {status!r} rectified annotations")

    def __len__(self) -> int:
        return len(self.samples)

    def __getitem__(self, index: int):
        item, holes = self.samples[index]
        image = load_image(item["path"])
        width = int(item.get("width") or image.shape[-1])
        height = int(item.get("height") or image.shape[-2])
        if image.shape[-2:] != (self.size, self.size):
            image = F.interpolate(
                image.unsqueeze(0),
                size=(self.size, self.size),
                mode="bilinear",
                align_corners=False,
            ).squeeze(0)
        scale = torch.tensor(
            [
                (self.size - 1) / max(width - 1, 1),
                (self.size - 1) / max(height - 1, 1),
            ],
            dtype=torch.float32,
        )
        centers = torch.tensor(holes, dtype=torch.float32).reshape(-1, 2)
        centers = centers * scale
        return image, centers, f"real-{item.get('face_type', 'single')}"


def dihedral_arrow(image, centers, turns: int, flip: bool):
    """Apply a square-image dihedral transform to image and centers."""
    if image.shape[-1] != image.shape[-2]:
        raise ValueError("dihedral arrow augmentation requires square images")
    size = image.shape[-1]
    centers = centers.clone().reshape(-1, 2)
    if flip:
        image = torch.flip(image, dims=[-1])
        centers[:, 0] = (size - 1) - centers[:, 0]
    for _ in range(turns % 4):
        image = torch.rot90(image, 1, dims=[-2, -1])
        x = centers[:, 0].clone()
        y = centers[:, 1].clone()
        centers = torch.stack([y, (size - 1) - x], dim=1)
    return image, centers


class DihedralArrowDataset(Dataset):
    """Call-order-seeded dihedral augmentation for Task A.

    The seed advances with a per-instance call counter, so use it with
    ``num_workers=0``: each DataLoader worker holds its own copy of the
    counter and would repeat the same augmentation sequence.
    """

    def __init__(self, base: Dataset, seed: int = 0):
        self.base = base
        self.seed = seed
        self.calls = 0

    def __len__(self) -> int:
        return len(self.base)

    def __getitem__(self, index: int):
        image, centers, provenance = self.base[index]
        generator = torch.Generator().manual_seed(self.seed + self.calls)
        self.calls += 1
        turns = int(torch.randint(4, (1,), generator=generator))
        flip = bool(torch.randint(2, (1,), generator=generator))
        image, centers = dihedral_arrow(image, centers, turns, flip)
        return image, centers, provenance


class AnnotatedSpotDataset(Dataset):
    """Task A: one rectified single-spot sample per annotated rim group."""

    def __init__(
        self,
        manifest_path,
        *,
        annotations_path=None,
        size: int = 512,
        status: str = "ok",
    ):
        self.size = size
        self.samples = []
        for item, annotation in _reviewed_items(
            manifest_path, annotations_path, status
        ):
            face_type = annotation.get(
                "face_type", item.get("face_type", "single")
            )
            groups = _rim_groups(annotation)
            centers = [
                (
                    sum(point[0] for point in rim) / 4,
                    sum(point[1] for point in rim) / 4,
                )
                for rim in groups
                if len(rim) == 4
            ]
            for spot, rim in enumerate(groups):
                if len(rim) != 4:
                    continue
                # The annotator's spot selector can be left on one
                # value while the user marks holes on every face, so
                # the geometry is the reliable assignment: each hole
                # belongs to the closest rim center.
                holes = []
                for _, x, y in annotation.get("holes", []):
                    nearest = min(
                        range(len(centers)),
                        key=lambda index: (
                            (x - centers[index][0]) ** 2
                            + (y - centers[index][1]) ** 2
                        ),
                    )
                    if nearest == spot:
                        holes.append((x, y))
                self.samples.append((item, rim, holes, face_type))
        if not self.samples:
            raise ValueError("no reviewed spot annotations with four rim points")

    def __len__(self) -> int:
        return len(self.samples)

    def __getitem__(self, index: int):
        item, rim, holes, face_type = self.samples[index]
        image = load_image(item["path"])
        photo_to_face = _photo_to_face(rim)
        rectified = _rectify(image, photo_to_face, self.size)
        centers = []
        for x, y in holes:
            u, v = _apply_h(
                photo_to_face, torch.tensor([[x, y]], dtype=torch.float32)
            )[0]
            if u * u + v * v > 1.0:
                continue
            centers.append(
                [
                    (float(u) + 1) / 2 * (self.size - 1),
                    (float(v) + 1) / 2 * (self.size - 1),
                ]
            )
        return (
            rectified,
            torch.tensor(centers, dtype=torch.float32).reshape(-1, 2),
            face_type,
        )


class AnnotatedSpotRimDataset(Dataset):
    """Task B: one zoomed single-spot crop per annotated rim group."""

    def __init__(
        self,
        manifest_path,
        *,
        annotations_path=None,
        size: int = 512,
        status: str = "ok",
        margin: float = 0.25,
    ):
        self.size = size
        self.margin = margin
        self.samples = []
        for item, annotation in _reviewed_items(
            manifest_path, annotations_path, status
        ):
            face_type = annotation.get(
                "face_type", item.get("face_type", "single")
            )
            for spot, rim in enumerate(_rim_groups(annotation)):
                if len(rim) != 4:
                    continue
                self.samples.append((item, spot, rim, face_type))
        if not self.samples:
            raise ValueError("no reviewed spot annotations with four rim points")

    def __len__(self) -> int:
        return len(self.samples)

    def __getitem__(self, index: int):
        item, spot, rim, face_type = self.samples[index]
        image = load_image(item["path"])
        height, width = image.shape[-2:]
        xs = [point[0] for point in rim]
        ys = [point[1] for point in rim]
        side = max(max(xs) - min(xs), max(ys) - min(ys)) * (1 + self.margin)
        cx, cy = (min(xs) + max(xs)) / 2, (min(ys) + max(ys)) / 2
        x0 = max(0, int(cx - side / 2))
        x1 = min(width, int(cx + side / 2) + 1)
        y0 = max(0, int(cy - side / 2))
        y1 = min(height, int(cy + side / 2) + 1)
        crop = image[:, y0:y1, x0:x1]
        boxed, scale, pad_x, pad_y = letterbox(crop, self.size)
        points = torch.tensor(rim, dtype=torch.float32)
        points = points - torch.tensor([x0, y0], dtype=torch.float32)
        points = points * scale
        points[:, 0] += pad_x
        points[:, 1] += pad_y
        points = points / (self.size - 1)
        return boxed, points, face_type