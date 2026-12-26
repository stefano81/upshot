"""Real-photo base textures for the longitudinal generator.

The synthetic painter is exact but too clean. This module builds base
textures from the *local* calibrated rectifications the debug harness
has already produced under ``debug_out/``: single-face rectifications
and three-spot sheets with per-spot rectifications.

A base keeps the synthetic painter's exact geometry and adds the
per-pixel median *high-frequency residual* of a random subset of real
rectifications. Arrow holes are transient and vanish from the residual
median; paper grain, print texture and wear survive without washing out
the synthetic rings' color or contrast. Different subsets give each
practice round a different real appearance while keeping the hole
labels exact — the longitudinal generator punches the only holes the
labels know about.

Private photo paths stay in this local discovery step. They are never
written to the dataset manifest, and the generated data directory is
gitignored. Tests use synthetic stand-ins in temporary directories.
"""

from __future__ import annotations

import random
import re
from dataclasses import dataclass
from functools import lru_cache
from pathlib import Path

import numpy as np
import torch
import torch.nn.functional as F
from PIL import Image

from data.synthetic import paint_face, paint_sheet


@dataclass(frozen=True)
class RealBaseLibrary:
    """Local real-photo bases, discovered from calibration artifacts."""

    single: tuple[Path, ...]
    sheets: tuple[tuple[Path, Path, Path], ...]

    def counts(self) -> dict[str, int]:
        return {"single": len(self.single), "sheets": len(self.sheets)}


def discover_real_bases(root: Path) -> RealBaseLibrary:
    """Find calibrated single faces and per-spot sheet rectifications.

    Single faces are recognized by the debug harness's 40 cm calibration
    line (11.9 px hole diameter at 512). Sheets are directories with all
    three per-spot rectifications. No source path is persisted.
    """
    if not root.is_dir():
        raise FileNotFoundError(f"real-base root does not exist: {root}")

    singles: set[Path] = set()
    for run in root.glob("*/03_run.txt"):
        text = run.read_text(errors="replace")
        candidate = run.parent / "02_rectified.png"
        if "hole diameter: 11.9 px" in text and candidate.is_file():
            singles.add(candidate)

    # The photo-walk calibration logs name their rectified output.
    for log in (root / "new-photos-stats").glob("calib-*.txt"):
        text = log.read_text(errors="replace")
        if "hole diameter: 11.9 px" not in text:
            continue
        for match in re.finditer(r"debug_out/(\S+/02_rectified\.png)", text):
            candidate = root / match.group(1)
            if candidate.is_file():
                singles.add(candidate)

    sheets = []
    for spot0 in root.glob("*/spot0/02_rectified.png"):
        directory = spot0.parent.parent
        paths = tuple(
            directory / f"spot{spot}" / "02_rectified.png" for spot in range(3)
        )
        if all(path.is_file() for path in paths):
            sheets.append(paths)

    return RealBaseLibrary(
        single=tuple(sorted(singles)),
        sheets=tuple(sorted(sheets)),
    )


@lru_cache(maxsize=None)
def _load_rgb(path: Path, size: int) -> torch.Tensor:
    image = Image.open(path).convert("RGB")
    if image.size != (size, size):
        image = image.resize((size, size), Image.Resampling.BICUBIC)
    array = torch.from_numpy(np.asarray(image).copy())
    return array.permute(2, 0, 1).float() / 255


def _low_pass(image: torch.Tensor) -> torch.Tensor:
    """Local mean at roughly the ring/zone scale, per channel."""
    size = image.shape[-1]
    kernel = max(3, round(size * 31 / 512) | 1)
    return F.avg_pool2d(
        image.unsqueeze(0), kernel, stride=1, padding=kernel // 2
    ).squeeze(0)


def _median_residual(
    paths: list[Path], size: int, rng: random.Random, subset: int
) -> torch.Tensor:
    """Median high-frequency texture; transient holes cancel out."""
    if not paths:
        raise ValueError("no real bases available for this face")
    if subset < 1:
        raise ValueError("real subset must be positive")
    chosen = rng.sample(paths, min(subset, len(paths)))
    residuals = []
    for path in chosen:
        texture = _load_rgb(path, size)
        residuals.append(texture - _low_pass(texture))
    return torch.stack(residuals).median(dim=0).values


def _face_mask(size: int) -> tuple[torch.Tensor, torch.Tensor]:
    center = (size - 1) / 2
    ys, xs = torch.meshgrid(
        torch.arange(size, dtype=torch.float32),
        torch.arange(size, dtype=torch.float32),
        indexing="ij",
    )
    radius = torch.sqrt((xs - center) ** 2 + (ys - center) ** 2) / center
    # Fully real inside 0.98, cross-fade to the synthetic rim by 1.02.
    alpha = ((1.02 - radius) / 0.04).clamp(0, 1)
    return radius, alpha


def make_real_base(
    library: RealBaseLibrary,
    face_type: str,
    *,
    face_size: int,
    spot_size: int,
    rng: random.Random,
    subset: int = 7,
    texture_scale: float = 2.0,
) -> tuple[torch.Tensor, torch.Tensor | None, float, tuple[int, int], int]:
    """Build one round's real-texture base.

    Returns ``(base, centers_px, rim_px, source_size, spot_count)`` in
    the same shape the synthetic painter's outputs use. ``centers_px``
    is None for a single face.
    """
    if face_type == "single":
        if not library.single:
            raise ValueError("no real single-face bases discovered")
        residual = _median_residual(
            list(library.single), face_size, rng, subset
        )
        base = paint_face(face_size)
        _, alpha = _face_mask(face_size)
        base = (base + texture_scale * residual * alpha).clamp(0, 1)
        return base, None, (face_size - 1) / 2, (face_size, face_size), 1

    if not library.sheets:
        raise ValueError("no real three-spot sheet bases discovered")
    sheet, centers_px = paint_sheet(spot_size, face_type)
    chosen = rng.sample(library.sheets, min(subset, len(library.sheets)))
    rim_px = (spot_size - 1) / 2
    height, width = sheet.shape[-2:]
    ys, xs = torch.meshgrid(
        torch.arange(height, dtype=torch.float32),
        torch.arange(width, dtype=torch.float32),
        indexing="ij",
    )
    for spot in range(3):
        residual = _median_residual(
            [paths[spot] for paths in chosen], spot_size, rng, subset
        )
        cx, cy = centers_px[spot].tolist()
        # Destination sheet pixels → spot-normalized texture coordinates.
        grid = torch.stack(
            [(xs - cx) / rim_px, (ys - cy) / rim_px], dim=-1
        ).unsqueeze(0)
        warped = F.grid_sample(
            residual.unsqueeze(0),
            grid,
            mode="bilinear",
            padding_mode="zeros",
            align_corners=True,
        ).squeeze(0)
        radius = torch.sqrt((xs - cx) ** 2 + (ys - cy) ** 2) / rim_px
        alpha = ((1.02 - radius) / 0.04).clamp(0, 1).unsqueeze(0)
        sheet = (sheet + texture_scale * warped * alpha).clamp(0, 1)
    return sheet, centers_px, rim_px, (width, height), 3
