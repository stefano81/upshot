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

When the annotator's JSONL export is supplied, only bases marked clean
are used, and their marked holes/damage are excluded from the residual
median per pixel. That keeps real holes from leaking into the texture
as ghosts.

Private photo paths stay in this local discovery step. They are never
written to the dataset manifest, and the generated data directory is
gitignored. Tests use synthetic stand-ins in temporary directories.
"""

from __future__ import annotations

import json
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
    spots: tuple[Path, ...] = ()

    def counts(self) -> dict[str, int]:
        return {
            "single": len(self.single),
            "spots": len(self.spots),
            "sheets": len(self.sheets),
        }


def _classify_zones(path: Path) -> int:
    """5-zone 20 cm spot or 10-zone 40 cm face, from the outer annulus.

    A 5-zone spot paints blue to the rim; a 10-zone face has a white
    outer ring. The rectified image's own colors decide, so a 20 cm
    spot calibrated as a 40 cm face is still filed correctly.
    """
    image = Image.open(path).convert("RGB").resize((256, 256))
    array = np.asarray(image).astype(np.float32) / 255
    height, width = array.shape[:2]
    cy, cx = (height - 1) / 2, (width - 1) / 2
    ys, xs = np.mgrid[:height, :width]
    radius = np.sqrt((xs - cx) ** 2 + (ys - cy) ** 2) / cx
    annulus = (radius >= 0.85) & (radius <= 0.95)
    blue = (
        (array[..., 2] > 0.7)
        & (array[..., 1] < 0.75)
        & (array[..., 0] < 0.4)
    )
    return 5 if float(blue[annulus].mean()) > 0.5 else 10


def _calibration_outputs(root: Path, hole_diameter: str) -> set[Path]:
    """Rectified outputs whose calibration log names ``hole_diameter``."""
    outputs: set[Path] = set()
    for run in root.glob("*/03_run.txt"):
        text = run.read_text(errors="replace")
        candidate = run.parent / "02_rectified.png"
        if f"hole diameter: {hole_diameter}" in text and candidate.is_file():
            outputs.add(candidate)
    for log in (root / "new-photos-stats").glob("calib-*.txt"):
        text = log.read_text(errors="replace")
        if f"hole diameter: {hole_diameter}" not in text:
            continue
        for match in re.finditer(r"debug_out/(\S+/02_rectified\.png)", text):
            candidate = root / match.group(1)
            if candidate.is_file():
                outputs.add(candidate)
    return outputs


def discover_real_bases(root: Path) -> RealBaseLibrary:
    """Find 10-zone singles, 5-zone spots, and full 3-spot sheets.

    The image's own ring structure decides 10-zone vs 5-zone, so a
    zoomed 20 cm spot calibrated as a 40 cm face is still filed as a
    spot. Sheet directories listed in the local, gitignored
    ``real_base_overrides.json`` (``exclude_sheets``) are zoomed single
    faces, not sheets; their first spot rectification becomes a spot
    base. No source path is persisted.
    """
    if not root.is_dir():
        raise FileNotFoundError(f"real-base root does not exist: {root}")

    overrides_path = root / "real_base_overrides.json"
    exclude_sheets: set[str] = set()
    if overrides_path.is_file():
        exclude_sheets = set(
            json.loads(overrides_path.read_text()).get("exclude_sheets", [])
        )

    single_candidates = _calibration_outputs(root, "11.9 px")
    spot_candidates = _calibration_outputs(root, "23.8 px")

    sheets = []
    for spot0 in root.glob("*/spot0/02_rectified.png"):
        directory = spot0.parent.parent
        paths = tuple(
            directory / f"spot{spot}" / "02_rectified.png" for spot in range(3)
        )
        if not all(path.is_file() for path in paths):
            continue
        if directory.name in exclude_sheets:
            spot_candidates.add(paths[0])
            continue
        sheets.append(paths)

    singles = {
        path for path in single_candidates if _classify_zones(path) == 10
    }
    # A zoomed single face can make the sheet calibrator emit three
    # candidate rectifications; only the first is the photographed
    # face. Real sheet spot images stay with their sheet.
    spot_candidates = {
        path
        for path in spot_candidates
        if not path.parent.name.startswith("spot")
        or path.parent.name == "spot0"
    }
    spots = {
        path for path in single_candidates | spot_candidates
        if _classify_zones(path) == 5
    }

    return RealBaseLibrary(
        single=tuple(sorted(singles)),
        sheets=tuple(sorted(sheets)),
        spots=tuple(sorted(spots)),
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


def load_base_annotations(path: str | Path) -> dict[str, dict[str, object]]:
    """Clean base annotations from the annotator's JSONL export.

    Keyed by resolved image path. Unreviewed/rejected bases are excluded
    so an unfinished audit cannot silently change the training data.
    """
    annotations = {}
    for line in Path(path).read_text().splitlines():
        record = json.loads(line)
        if record.get("status") != "clean":
            continue
        annotations[str(Path(record["image"]).resolve())] = {
            "holes": record.get("holes", []),
            "damage": record.get("damage", []),
            "width": record.get("width"),
            "height": record.get("height"),
        }
    return annotations


def _annotation_mask(
    annotation: dict[str, object], size: int, hole_radius_px: float
) -> torch.Tensor:
    """Pixels to exclude from the residual median for one base."""
    mask = torch.zeros(size, size, dtype=torch.bool)
    scale = size / float(annotation.get("width") or size)
    radius = hole_radius_px * 1.5 + 2
    for _, x, y in annotation.get("holes", []):
        cx, cy = x * scale, y * scale
        x0 = max(0, int(cx - radius))
        x1 = min(size, int(cx + radius) + 2)
        y0 = max(0, int(cy - radius))
        y1 = min(size, int(cy + radius) + 2)
        if x0 >= x1 or y0 >= y1:
            continue
        ys, xs = torch.meshgrid(
            torch.arange(y0, y1, dtype=torch.float32),
            torch.arange(x0, x1, dtype=torch.float32),
            indexing="ij",
        )
        mask[y0:y1, x0:x1] |= (xs - cx) ** 2 + (ys - cy) ** 2 <= radius**2
    for _, x, y, w, h in annotation.get("damage", []):
        x0 = max(0, int(x * scale) - 2)
        x1 = min(size, int((x + w) * scale) + 3)
        y0 = max(0, int(y * scale) - 2)
        y1 = min(size, int((y + h) * scale) + 3)
        mask[y0:y1, x0:x1] = True
    return mask


def _median_residual(
    paths: list[Path],
    size: int,
    rng: random.Random,
    subset: int,
    *,
    hole_radius_px: float,
    annotations: dict[str, dict[str, object]] | None = None,
) -> torch.Tensor:
    """Median high-frequency texture; transient holes cancel out.

    When annotations are supplied, only clean annotated bases are used
    and their marked holes/damage are zeroed before the median, so real
    holes cannot leak into the texture as ghosts.
    """
    if not paths:
        raise ValueError("no real bases available for this face")
    if subset < 1:
        raise ValueError("real subset must be positive")
    if annotations:
        annotated = [
            path for path in paths if str(path.resolve()) in annotations
        ]
        if annotated:
            paths = annotated
    chosen = rng.sample(paths, min(subset, len(paths)))
    residuals = []
    masks = []
    for path in chosen:
        texture = _load_rgb(path, size)
        residuals.append(texture - _low_pass(texture))
        annotation = (
            annotations.get(str(path.resolve())) if annotations else None
        )
        masks.append(
            _annotation_mask(annotation, size, hole_radius_px)
            if annotation
            else torch.zeros(size, size, dtype=torch.bool)
        )
    stacked = torch.stack(residuals)
    if any(bool(mask.any()) for mask in masks):
        stacked = stacked.masked_fill(torch.stack(masks).unsqueeze(1), 0.0)
    return stacked.median(dim=0).values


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
    annotations: dict[str, dict[str, object]] | None = None,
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
            list(library.single),
            face_size,
            rng,
            subset,
            hole_radius_px=face_size * 4.65 / 400,
            annotations=annotations,
        )
        base = paint_face(face_size)
        _, alpha = _face_mask(face_size)
        base = (base + texture_scale * residual * alpha).clamp(0, 1)
        return base, None, (face_size - 1) / 2, (face_size, face_size), 1

    if not library.sheets and not library.spots:
        raise ValueError("no real three-spot bases discovered")
    sheet, centers_px = paint_sheet(spot_size, face_type)
    spot_bases = list(library.spots)
    if spot_bases:
        spot_bases = rng.sample(spot_bases, min(subset, len(spot_bases)))
    rim_px = (spot_size - 1) / 2
    height, width = sheet.shape[-2:]
    ys, xs = torch.meshgrid(
        torch.arange(height, dtype=torch.float32),
        torch.arange(width, dtype=torch.float32),
        indexing="ij",
    )
    for spot in range(3):
        paths = (
            spot_bases
            if spot_bases
            else [sheet_paths[spot] for sheet_paths in library.sheets]
        )
        residual = _median_residual(
            paths,
            spot_size,
            rng,
            subset,
            hole_radius_px=spot_size * 4.65 / 200,
            annotations=annotations,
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
