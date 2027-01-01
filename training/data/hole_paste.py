"""Real hole crops pasted onto synthetic faces.

The synthetic painter's holes are flat discs; a model trained on them
scores far below one fine-tuned on real photos. This module cuts the
holes out of the reviewed real rectifications and pastes them onto
other faces, so a generator keeps exact labels while the hole
*appearance* is real.

A crop is a window three hole diameters wide, resampled to a fixed
size so it is scale-free, plus an alpha mask taken from how far each
pixel differs from the surrounding paper. The mask is tapered to zero
at the window edge, so a paste leaves no seam. Crops are matched to
the target by background luminance: a dark hole on a light zone is
never pasted onto a black zone.

Pasting reports the centres it actually placed. A site with no crop
of a matching background is skipped, and the label goes with it, so
image and labels always agree.
"""

from __future__ import annotations

import json
import math
from dataclasses import dataclass
from pathlib import Path

import torch
import torch.nn.functional as F

CROP_SIZE = 33
"""Side of a stored crop; it spans ``WINDOW`` hole diameters."""

WINDOW = 3.0
"""Crop width in hole diameters."""

_ALPHA_FULL = 0.7
_ALPHA_ZERO = 1.2
"""Radii, in hole diameters, inside which a crop is fully opaque and
beyond which it is fully transparent."""

_ANNULUS = (1.1, 1.5)
"""Background annulus, in hole diameters (the window's inscribed ring)."""

_DIFF_LOW = 0.04
_DIFF_HIGH = 0.16
"""Pixel difference from the paper that maps to alpha 0 and 1."""

_LUMA = torch.tensor([0.299, 0.587, 0.114])


@dataclass(frozen=True)
class HoleCrop:
    """One real hole: a scale-free patch and its alpha."""

    patch: torch.Tensor  # [3, CROP_SIZE, CROP_SIZE], 0..1
    alpha: torch.Tensor  # [CROP_SIZE, CROP_SIZE], 0..1
    paper: torch.Tensor  # [3] colour of the surrounding paper
    strength: float = 1.0  # mean alpha over the hole core: how visible it is
    source: str = ""

    @property
    def background(self) -> float:
        """Luminance of the surrounding paper."""
        return luminance(self.paper)


def luminance(color: torch.Tensor) -> float:
    return float((color * _LUMA).sum())


def _annulus_pixels(
    image: torch.Tensor, x: float, y: float, r_in: float, r_out: float
) -> torch.Tensor | None:
    """The pixels of ``image`` ([3, H, W]) between two radii of
    ``(x, y)`` as a [3, N] tensor, or None when fewer than 8 fall
    inside the image."""
    height, width = image.shape[-2:]
    x0 = max(int(math.floor(x - r_out)), 0)
    x1 = min(int(math.ceil(x + r_out)) + 1, width)
    y0 = max(int(math.floor(y - r_out)), 0)
    y1 = min(int(math.ceil(y + r_out)) + 1, height)
    if x1 <= x0 or y1 <= y0:
        return None
    ys, xs = torch.meshgrid(
        torch.arange(y0, y1, dtype=torch.float32),
        torch.arange(x0, x1, dtype=torch.float32),
        indexing="ij",
    )
    dist = torch.sqrt((xs - x) ** 2 + (ys - y) ** 2)
    ring = (dist >= r_in) & (dist <= r_out)
    if int(ring.sum()) < 8:
        return None
    return image[:, y0:y1, x0:x1][:, ring]


def paper_color(
    image: torch.Tensor, x: float, y: float, hole_diameter_px: float
) -> torch.Tensor | None:
    """The median colour around ``(x, y)`` — the paper a hole sits on."""
    ring = _annulus_pixels(
        image,
        x,
        y,
        _ANNULUS[0] * hole_diameter_px,
        _ANNULUS[1] * hole_diameter_px,
    )
    return None if ring is None else ring.median(dim=1).values


def is_plain_paper(
    image: torch.Tensor,
    x: float,
    y: float,
    hole_diameter_px: float,
    max_clutter: float = 0.1,
) -> bool:
    """Whether the ring around ``(x, y)`` is plain paper: nothing there
    departs from its median colour (no ring line, shaft, hole or fold)."""
    ring = _annulus_pixels(
        image,
        x,
        y,
        _ANNULUS[0] * hole_diameter_px,
        _ANNULUS[1] * hole_diameter_px,
    )
    if ring is None:
        return False
    paper = ring.median(dim=1).values
    deviating = (ring - paper.unsqueeze(1)).abs().amax(dim=0) > _DIFF_HIGH
    return float(deviating.float().mean()) <= max_clutter


def _smoothstep(edge0: float, edge1: float, x: torch.Tensor) -> torch.Tensor:
    t = ((x - edge0) / (edge1 - edge0)).clamp(0, 1)
    return t * t * (3 - 2 * t)


def extract_hole_crops(
    image: torch.Tensor,
    centers_px: list[list[float]] | torch.Tensor,
    hole_diameter_px: float,
    *,
    source: str = "",
    max_clutter: float = 0.25,
    min_gap: float = 1.1,
) -> list[HoleCrop]:
    """Cut a crop around each centre that sits cleanly on plain paper.

    A hole is skipped when it shows no contrast against the paper, is
    too near the image edge, when another
    hole lies within ``min_gap`` diameters, or when more than ``max_clutter``
    of the surrounding ring departs from the paper (a ring line, a
    shaft, a fold).
    """
    centers = torch.as_tensor(centers_px, dtype=torch.float32).reshape(-1, 2)
    height, width = image.shape[-2:]
    half = WINDOW / 2 * hole_diameter_px
    offsets = torch.linspace(-half, half, CROP_SIZE)
    grid_dy, grid_dx = torch.meshgrid(offsets, offsets, indexing="ij")
    radius = torch.sqrt(grid_dx**2 + grid_dy**2) / hole_diameter_px
    taper = 1 - _smoothstep(_ALPHA_FULL, _ALPHA_ZERO, radius)
    crops: list[HoleCrop] = []
    for index, (x, y) in enumerate(centers.tolist()):
        if x - half < 0 or y - half < 0 or x + half > width - 1:
            continue
        if y + half > height - 1:
            continue
        gaps = torch.sqrt(((centers - centers[index]) ** 2).sum(dim=1))
        gaps[index] = float("inf")
        if float(gaps.min()) < min_gap * hole_diameter_px:
            continue
        ring = _annulus_pixels(
            image,
            x,
            y,
            _ANNULUS[0] * hole_diameter_px,
            _ANNULUS[1] * hole_diameter_px,
        )
        if ring is None:
            continue
        paper = ring.median(dim=1).values
        deviating = (ring - paper.unsqueeze(1)).abs().amax(dim=0) > _DIFF_HIGH
        if float(deviating.float().mean()) > max_clutter:
            continue
        sample = torch.stack(
            [
                2 * (x + grid_dx) / (width - 1) - 1,
                2 * (y + grid_dy) / (height - 1) - 1,
            ],
            dim=-1,
        )
        patch = F.grid_sample(
            image.unsqueeze(0),
            sample.unsqueeze(0),
            mode="bilinear",
            padding_mode="border",
            align_corners=True,
        ).squeeze(0)
        diff = (patch - paper.reshape(3, 1, 1)).abs().amax(dim=0)
        alpha = ((diff - _DIFF_LOW) / (_DIFF_HIGH - _DIFF_LOW)).clamp(0, 1)
        alpha = F.avg_pool2d(alpha[None, None], 3, 1, 1).squeeze() * taper
        core = alpha[radius <= 0.5]
        if float(core.max()) < 0.5:
            continue  # no visible hole here: a hidden or faint label
        crops.append(
            HoleCrop(
                patch=patch.clamp(0, 1),
                alpha=alpha,
                paper=paper,
                strength=float(core.mean()),
                source=source,
            )
        )
    return crops


# Hole diameter at the 512-px rectification, from the physical shaft
# (``data.synthetic._SHAFT_MM`` = 9.3 mm) and the face diameter.
_SHAFT_MM = 9.3
_PACK_FACE_CM = {
    "single": 40,
    "real-single": 40,
    "spot": 20,
    "real-spot": 20,
    "3spot-triangular": 20,
    "3spot-vertical": 20,
}


def hole_diameter_for_pack_item(item: dict, size: int) -> float:
    """The hole diameter in pixels of a pack item's ``size``-px image."""
    return size * _SHAFT_MM / (_PACK_FACE_CM[item["face_type"]] * 10)


def build_crop_library(
    manifests: list[Path], *, max_clutter: float = 0.25
) -> list[HoleCrop]:
    """Crops from every reviewed item of the given pack manifests."""
    from data.synthetic import load_image

    crops: list[HoleCrop] = []
    for manifest_path in manifests:
        manifest = json.loads(Path(manifest_path).read_text())
        for item in manifest["items"]:
            if not item["holes_px"]:
                continue
            image = load_image(Path(manifest_path).parent / item["image"])
            crops.extend(
                extract_hole_crops(
                    image,
                    item["holes_px"],
                    hole_diameter_for_pack_item(item, image.shape[-1]),
                    source=str(item.get("group", item["id"])),
                    max_clutter=max_clutter,
                )
            )
    return crops


def paste_holes(
    image: torch.Tensor,
    centers_px: torch.Tensor,
    crops: list[HoleCrop],
    hole_diameter_px: float,
    generator: torch.Generator,
    *,
    tolerance: float = 0.25,
    min_strength: float = 0.0,
    min_separation: float = 3.0,
) -> tuple[torch.Tensor, torch.Tensor]:
    """Paste a real crop at each centre; return ``(image, kept)``.

    ``kept`` ([K, 2]) holds the centres actually painted, adjusted to
    the pixel grid. A centre is dropped when no crop's background is
    within ``tolerance`` luminance of the paper there, or when it lies
    within ``min_separation`` hole diameters of an already painted
    centre (the crop window is three diameters wide, so closer labels
    would overlap). Crops fainter than ``min_strength`` are never used.
    """
    height, width = image.shape[-2:]
    size = max(int(round(WINDOW * hole_diameter_px)) | 1, 5)
    kept: list[list[float]] = []
    for x, y in centers_px.tolist():
        if kept and min_separation > 0:
            existing = torch.tensor(kept)
            gap = torch.sqrt(((existing - torch.tensor([x, y])) ** 2).sum(dim=1))
            if float(gap.min()) < min_separation * hole_diameter_px:
                continue
        paper = paper_color(image, x, y, hole_diameter_px)
        if paper is None:
            continue
        lum = luminance(paper)
        pool = [
            c
            for c in crops
            if abs(c.background - lum) <= tolerance and c.strength >= min_strength
        ]
        if not pool:
            continue
        crop = pool[int(torch.randint(len(pool), (1,), generator=generator))]
        patch, alpha = crop.patch, crop.alpha
        turns = int(torch.randint(4, (1,), generator=generator))
        patch = torch.rot90(patch, turns, dims=(1, 2))
        alpha = torch.rot90(alpha, turns, dims=(0, 1))
        if float(torch.rand(1, generator=generator)) < 0.5:
            patch, alpha = patch.flip(-1), alpha.flip(-1)
        patch = F.interpolate(
            patch[None],
            size=(size, size),
            mode="bilinear",
            align_corners=False,
            antialias=True,
        )[0]
        alpha = F.interpolate(
            alpha[None, None],
            size=(size, size),
            mode="bilinear",
            align_corners=False,
            antialias=True,
        )[0, 0]
        left = int(round(x - (size - 1) / 2))
        top = int(round(y - (size - 1) / 2))
        x0, y0 = max(left, 0), max(top, 0)
        x1, y1 = min(left + size, width), min(top + size, height)
        if x1 <= x0 or y1 <= y0:
            continue
        window = image[:, y0:y1, x0:x1]
        sub_patch = patch[:, y0 - top : y1 - top, x0 - left : x1 - left]
        sub_alpha = alpha[y0 - top : y1 - top, x0 - left : x1 - left]
        # The hole's departure from its own paper, added to this paper:
        # no hue from the source ring leaks into the target.
        residual = sub_patch - crop.paper.reshape(3, 1, 1)
        image[:, y0:y1, x0:x1] = (window + sub_alpha * residual).clamp(0, 1)
        kept.append([left + (size - 1) / 2, top + (size - 1) / 2])
    return image, torch.tensor(kept, dtype=torch.float32).reshape(-1, 2)
