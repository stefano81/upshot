"""Cumulative same-face end sequences for temporal hole detection.

One physical face is photographed over several ends. Holes accumulate
(end *n* contains every hole from end *n-1* plus two new ones), while
the camera moves only slightly: a sub-degree rotation, a few pixels of
translation and a small keystone change. The printed face itself never
changes, so any static damage or registration residual can be studied
against a known cumulative hole history.

Three fixtures are generated, matching the app's face models:

- ``single``: the 40 cm 10-zone face;
- ``vertical``: the 40 cm vertical 3-spot sheet;
- ``triangular``: the 40 cm triangular 3-spot sheet.

Each face directory contains ``end_N.png`` photos, one
``end_N_spot_S_rectified.png`` per spot, and ``sequence.json`` with the
cumulative/new hole lists and the exact ``source_to_photo`` and
``photo_to_spot`` homographies. Coordinates in the hole lists are
``[spot, x, y]``, face-normalized and spot-local, matching the app.

Run from ``training/``::

    uv run python -m data.generate_sequences
    uv run python -m data.generate_sequences --out /tmp/sequences
    uv run python -m data.generate_sequences --faces single vertical

The default output is ``training/data/generated/``. Existing non-empty
output directories are left alone unless ``--force`` is given.
"""

from __future__ import annotations

import argparse
import json
import math
from dataclasses import dataclass
from pathlib import Path

import torch
import torch.nn.functional as F
from PIL import Image

from data.synthetic import (
    _apply_h,
    _FACE_40_CM,
    _fit_quad,
    _HOLE_DARK,
    _homography_from_pairs,
    _SHAFT_MM,
    _SPOT_20_CM,
    camera_round_trip,
    paint_face,
    paint_sheet,
    punch_holes,
)

FACE_TYPES = ("single", "vertical", "triangular")
END_COUNT = 4
HOLES_PER_END = (2, 4, 6, 8)

# Two new holes per end. Single-face positions are face-normalized;
# multi-spot positions are spot-local, with the spot index first.
_SINGLE_NEW_HOLES = (
    ((0, 0.12, -0.18), (0, -0.35, 0.25)),
    ((0, 0.55, 0.20), (0, -0.15, -0.55)),
    ((0, -0.60, -0.25), (0, 0.05, 0.65)),
    ((0, 0.65, -0.30), (0, -0.45, 0.50)),
)
_MULTI_NEW_HOLES = (
    ((0, 0.12, -0.18), (1, -0.35, 0.25)),
    ((2, 0.55, 0.20), (0, -0.15, -0.55)),
    ((1, -0.60, -0.25), (2, 0.05, 0.65)),
    ((0, 0.65, -0.30), (1, -0.45, 0.50)),
)

# Small, deterministic camera changes. The source face is identical
# across the sequence; only this pose varies.
_ROTATION_DEGREES = (-0.9, -0.3, 0.35, 0.8)
_TRANSLATION_PX = ((0, 0), (3, -2), (-2, 3), (2, 1))
_KEYSTONE_FRACTION = (0.0, 0.008, -0.008, 0.012)

_BOSS_COLOR = (112, 102, 92)


@dataclass(frozen=True)
class Hole:
    """One hole: spot index plus face-normalized, spot-local position."""

    spot: int
    x: float
    y: float

    def to_json(self) -> list[int | float]:
        return [self.spot, self.x, self.y]


@dataclass
class EndFrame:
    """One photographed end and its exact geometry."""

    photo: torch.Tensor
    source_to_photo: torch.Tensor
    photo_to_spot: list[torch.Tensor]
    rectified: list[torch.Tensor]
    holes: list[Hole]
    new_holes: list[Hole]


@dataclass
class Sequence:
    """A same-face sequence; ``ends`` are in shooting order."""

    face_type: str
    ends: list[EndFrame]

    def metadata(self) -> dict[str, object]:
        return {
            "face_type": self.face_type,
            "holes_per_end": [len(end.holes) for end in self.ends],
            "holes": [
                [hole.to_json() for hole in end.holes] for end in self.ends
            ],
            "new_holes": [
                [hole.to_json() for hole in end.new_holes] for end in self.ends
            ],
            "photo_to_spot": [
                [h.tolist() for h in end.photo_to_spot] for end in self.ends
            ],
            "source_to_photo": [
                end.source_to_photo.tolist() for end in self.ends
            ],
        }


def _source_corners(width: int, height: int) -> torch.Tensor:
    return torch.tensor(
        [
            [0.0, 0.0],
            [float(width - 1), 0.0],
            [float(width - 1), float(height - 1)],
            [0.0, float(height - 1)],
        ]
    )


def _camera_for_end(
    source_size: tuple[int, int], canvas: int, end: int
) -> torch.Tensor:
    """Source pixels → photo pixels for one end's slight pose change."""
    width, height = source_size
    src = _source_corners(width, height)
    margin = round(canvas * 0.06)
    fit = min(
        (canvas - 2 * margin) / width,
        (canvas - 2 * margin) / height,
    )
    angle = math.radians(_ROTATION_DEGREES[end])
    cos, sin = math.cos(angle), math.sin(angle)
    tx, ty = _TRANSLATION_PX[end]
    keystone = _KEYSTONE_FRACTION[end] * canvas
    cx = cy = (canvas - 1) / 2
    half_w, half_h = (width - 1) / 2, (height - 1) / 2

    dst = []
    for index, (dx, dy) in enumerate(
        [(-half_w, -half_h), (half_w, -half_h), (half_w, half_h), (-half_w, half_h)]
    ):
        x = cx + fit * (cos * dx - sin * dy) + tx
        y = cy + fit * (sin * dx + cos * dy) + ty
        # A mild trapezoid: left/right and top/bottom move oppositely.
        x += -keystone if index in (0, 3) else keystone
        y += -keystone if index in (0, 1) else keystone
        dst.append([x, y])
    return _homography_from_pairs(src, _fit_quad(torch.tensor(dst), canvas))


def _face_from_source(face_size: int) -> torch.Tensor:
    """Source pixels → face-normalized coordinates for one face."""
    center = (face_size - 1) / 2
    return torch.tensor(
        [
            [1 / center, 0.0, -1.0],
            [0.0, 1 / center, -1.0],
            [0.0, 0.0, 1.0],
        ]
    )


def _spot_from_source(
    center_px: torch.Tensor, rim_px: float
) -> torch.Tensor:
    """Source pixels → spot-normalized coordinates for one spot."""
    cx, cy = center_px.tolist()
    return torch.tensor(
        [
            [1 / rim_px, 0.0, -cx / rim_px],
            [0.0, 1 / rim_px, -cy / rim_px],
            [0.0, 0.0, 1.0],
        ]
    )


def _warp_to_photo(
    source: torch.Tensor, source_to_photo: torch.Tensor, canvas: int
) -> torch.Tensor:
    """Warp the source through the camera, then apply the camera model."""
    height, width = source.shape[-2:]
    grid_y, grid_x = torch.meshgrid(
        torch.arange(canvas, dtype=torch.float32),
        torch.arange(canvas, dtype=torch.float32),
        indexing="ij",
    )
    pixels = torch.stack([grid_x.reshape(-1), grid_y.reshape(-1)], dim=1)
    source_points = _apply_h(torch.linalg.inv(source_to_photo), pixels)
    inside = (
        (source_points[:, 0] >= 0)
        & (source_points[:, 0] <= width - 1)
        & (source_points[:, 1] >= 0)
        & (source_points[:, 1] <= height - 1)
    )
    norm = source_points.clone()
    norm[:, 0] = 2 * source_points[:, 0] / (width - 1) - 1
    norm[:, 1] = 2 * source_points[:, 1] / (height - 1) - 1
    warped = F.grid_sample(
        source.unsqueeze(0),
        norm.reshape(1, canvas, canvas, 2),
        mode="bilinear",
        padding_mode="zeros",
        align_corners=True,
    ).squeeze(0)
    alpha = inside.reshape(1, canvas, canvas).float()
    background = torch.tensor(_BOSS_COLOR).float().reshape(3, 1, 1) / 255
    return camera_round_trip(warped * alpha + background * (1 - alpha))


def _rectify(
    photo: torch.Tensor, photo_to_spot: torch.Tensor, resolution: int
) -> torch.Tensor:
    """Rectify one spot to face-normalized space (the app's convention)."""
    height, width = photo.shape[-2:]
    grid_y, grid_x = torch.meshgrid(
        torch.arange(resolution, dtype=torch.float32),
        torch.arange(resolution, dtype=torch.float32),
        indexing="ij",
    )
    face_points = torch.stack(
        [
            2 * grid_x.reshape(-1) / (resolution - 1) - 1,
            2 * grid_y.reshape(-1) / (resolution - 1) - 1,
        ],
        dim=1,
    )
    photo_points = _apply_h(torch.linalg.inv(photo_to_spot), face_points)
    norm = photo_points.clone()
    norm[:, 0] = 2 * photo_points[:, 0] / (width - 1) - 1
    norm[:, 1] = 2 * photo_points[:, 1] / (height - 1) - 1
    return F.grid_sample(
        photo.unsqueeze(0),
        norm.reshape(1, resolution, resolution, 2),
        mode="bilinear",
        padding_mode="border",
        align_corners=True,
    ).squeeze(0)


def _punch_sheet_holes(
    sheet: torch.Tensor,
    centers_px: torch.Tensor,
    rim_px: float,
    hole_radius_px: float,
    holes: list[Hole],
) -> None:
    """Punch spot-local holes into a 5-zone sheet (always dark there)."""
    height, width = sheet.shape[-2:]
    ys, xs = torch.meshgrid(
        torch.arange(height, dtype=torch.float32),
        torch.arange(width, dtype=torch.float32),
        indexing="ij",
    )
    color = torch.tensor(_HOLE_DARK).float().reshape(3, 1) / 255
    for hole in holes:
        cx, cy = centers_px[hole.spot].tolist()
        x = cx + hole.x * rim_px
        y = cy + hole.y * rim_px
        mask = (xs - x) ** 2 + (ys - y) ** 2 <= hole_radius_px**2
        sheet[:, mask] = color


def build_sequence(
    face_type: str,
    *,
    canvas: int = 512,
    rectified: int = 256,
    face_size: int = 512,
    spot_size: int = 256,
) -> Sequence:
    """Build one deterministic four-end sequence for ``face_type``."""
    if face_type not in FACE_TYPES:
        raise ValueError(f"unknown face type: {face_type!r}")
    if face_type == "single":
        base = paint_face(face_size)
        centers_px = None
        rim_px = (face_size - 1) / 2
        source_size = (face_size, face_size)
        schedule = _SINGLE_NEW_HOLES
    else:
        base, centers_px = paint_sheet(spot_size, face_type)
        rim_px = (spot_size - 1) / 2
        source_size = (base.shape[2], base.shape[1])
        schedule = _MULTI_NEW_HOLES

    ends = []
    cumulative: list[Hole] = []
    for end_index in range(END_COUNT):
        new_holes = [Hole(*values) for values in schedule[end_index]]
        cumulative = [*cumulative, *new_holes]
        source = base.clone()
        if face_type == "single":
            centers = torch.tensor(
                [
                    [
                        (hole.x + 1) / 2 * (face_size - 1),
                        (hole.y + 1) / 2 * (face_size - 1),
                    ]
                    for hole in cumulative
                ]
            )
            source = punch_holes(
                source,
                centers,
                face_size * _SHAFT_MM / _FACE_40_CM / 2,
                zones=10,
            )
        else:
            _punch_sheet_holes(
                source,
                centers_px,
                rim_px,
                spot_size * _SHAFT_MM / _SPOT_20_CM / 2,
                cumulative,
            )

        source_to_photo = _camera_for_end(source_size, canvas, end_index)
        photo = _warp_to_photo(source, source_to_photo, canvas)
        to_source = torch.linalg.inv(source_to_photo)
        if face_type == "single":
            photo_to_spot = [_face_from_source(face_size) @ to_source]
        else:
            photo_to_spot = [
                _spot_from_source(centers_px[spot], rim_px) @ to_source
                for spot in range(3)
            ]
        ends.append(
            EndFrame(
                photo=photo,
                source_to_photo=source_to_photo,
                photo_to_spot=photo_to_spot,
                rectified=[
                    _rectify(photo, homography, rectified)
                    for homography in photo_to_spot
                ],
                holes=list(cumulative),
                new_holes=new_holes,
            )
        )
    return Sequence(face_type=face_type, ends=ends)


def _save_image(image: torch.Tensor, path: Path) -> None:
    array = (image.clamp(0, 1) * 255).round().to(torch.uint8)
    Image.fromarray(array.permute(1, 2, 0).numpy(), mode="RGB").save(path)


def write_sequence(
    sequence: Sequence, out_dir: Path, *, force: bool = False
) -> None:
    """Write one sequence, refusing to clobber a non-empty directory."""
    if out_dir.exists() and any(out_dir.iterdir()) and not force:
        raise FileExistsError(
            f"{out_dir} is not empty; pass --force to overwrite it"
        )
    out_dir.mkdir(parents=True, exist_ok=True)
    for index, end in enumerate(sequence.ends):
        _save_image(end.photo, out_dir / f"end_{index}.png")
        for spot, image in enumerate(end.rectified):
            _save_image(image, out_dir / f"end_{index}_spot_{spot}_rectified.png")
    (out_dir / "sequence.json").write_text(
        json.dumps(sequence.metadata(), indent=2) + "\n"
    )


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument(
        "--out",
        type=Path,
        default=Path(__file__).resolve().parent / "generated",
        help="output root (default: training/data/generated)",
    )
    parser.add_argument(
        "--faces",
        nargs="+",
        choices=FACE_TYPES,
        default=list(FACE_TYPES),
        help="which face fixtures to generate",
    )
    parser.add_argument("--canvas", type=int, default=512)
    parser.add_argument("--rectified", type=int, default=256)
    parser.add_argument("--face-size", type=int, default=512)
    parser.add_argument("--spot-size", type=int, default=256)
    parser.add_argument(
        "--force",
        action="store_true",
        help="overwrite non-empty output directories",
    )
    args = parser.parse_args()

    for face_type in args.faces:
        sequence = build_sequence(
            face_type,
            canvas=args.canvas,
            rectified=args.rectified,
            face_size=args.face_size,
            spot_size=args.spot_size,
        )
        out_dir = args.out / face_type
        write_sequence(sequence, out_dir, force=args.force)
        print(
            f"{face_type}: {len(sequence.ends)} ends, "
            f"holes={list(HOLES_PER_END)} -> {out_dir}"
        )


if __name__ == "__main__":
    main()