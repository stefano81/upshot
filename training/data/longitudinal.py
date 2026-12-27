"""Longitudinal synthetic practice rounds for continuity, alignment and
hole detection.

Each round is one physical face photographed from an empty baseline
through several ends. Holes accumulate; the camera moves only slightly
between ends. Across rounds the generator varies the hole layout, base
camera pose, perspective, exposure, background and static wear, so the
same face identity is useful for:

- **face continuity**: ``round_id``/``face_id`` groups the ends and
  ``previous_sample_id`` links the same spot across adjacent ends;
- **face alignment / perspective**: every photo carries exact per-spot
  rim keypoints and the photo→spot homography;
- **hole detection**: every rectified spot carries all cumulative and
  newly added hole centers.

Splits are assigned to whole rounds, never individual ends, so a face
cannot leak across train/validation/test. Rounds 10 and 11 of each
face are ``val`` and ``test`` once the dataset has them; smaller runs
use their last two rounds. Every other round is ``train``.

Run from ``training/``::

    uv run python -m data.longitudinal
    uv run python -m data.longitudinal --rounds 6 --ends 6 --holes-per-end 3
    uv run python -m data.longitudinal --base real --rounds 6 --no-damage
    uv run python -m data.longitudinal --out /tmp/longitudinal --faces single

The default output is ``training/data/generated/longitudinal/``
(``longitudinal-real/`` with ``--base real``)::

    manifest.json          dataset-level configuration and round index
    samples.jsonl          one alignment/detection sample per end and spot
    <face>/round_NNN/      photos, rectified spots and sequence.json

Existing non-empty output is left alone unless ``--force`` is given.
"""

from __future__ import annotations

import argparse
import json
import math
import random
from dataclasses import dataclass
from pathlib import Path

import torch
import torch.nn.functional as F

from data.generate_sequences import (
    FACE_TYPES,
    Hole,
    _apply_h,
    _face_from_source,
    _fit_quad,
    _rectify,
    _save_image,
    _source_corners,
    _spot_from_source,
)
from data.real_bases import (
    RealBaseLibrary,
    discover_real_bases,
    load_base_annotations,
    make_real_base,
)
from data.synthetic import (
    _FACE_40_CM,
    _HOLE_DARK,
    _homography_from_pairs,
    _random_background,
    _SHAFT_MM,
    _SPOT_20_CM,
    camera_round_trip,
    paint_crease,
    paint_face,
    paint_sheet,
    paint_tear,
    punch_holes,
    warped_rim_extremes,
)


@dataclass(frozen=True)
class CameraPose:
    """One end's camera: rotation, scale, translation and keystone."""

    rotation_deg: float
    scale: float
    tx: float
    ty: float
    keystone_x: float
    keystone_y: float


@dataclass(frozen=True)
class RoundSpec:
    """The seeded identity of one physical face and its practice round."""

    round_id: str
    round_index: int
    face_type: str
    split: str
    seed: int
    end_count: int
    holes_per_end: int
    max_radius: float
    brightness: float
    contrast: float
    damage: bool
    base_pose: CameraPose

    @property
    def directory(self) -> str:
        return f"{self.face_type}/round_{self.round_index:03d}"


@dataclass
class SpotFrame:
    """One spot's rectified image and exact labels for one end."""

    spot: int
    rectified: torch.Tensor
    photo_to_spot: torch.Tensor
    rim_keypoints_px: torch.Tensor
    holes: list[Hole]
    new_holes: list[Hole]


@dataclass
class LongitudinalEnd:
    """One photographed end of a practice round."""

    index: int
    photo: torch.Tensor
    source_to_photo: torch.Tensor
    spots: list[SpotFrame]
    holes: list[Hole]
    new_holes: list[Hole]


@dataclass
class Round:
    """A complete same-face practice round."""

    spec: RoundSpec
    ends: list[LongitudinalEnd]
    canvas: int
    rectified: int

    def metadata(self) -> dict[str, object]:
        return {
            "version": 1,
            "round_id": self.spec.round_id,
            "face_id": self.spec.round_id,
            "face_type": self.spec.face_type,
            "split": self.spec.split,
            "seed": self.spec.seed,
            "canvas": self.canvas,
            "rectified": self.rectified,
            "end_count": self.spec.end_count,
            "holes_per_end": self.spec.holes_per_end,
            "hole_counts": [len(end.holes) for end in self.ends],
            # The flat arrays keep the small-fixture sequence.json shape.
            "holes": [
                [hole.to_json() for hole in end.holes] for end in self.ends
            ],
            "new_holes": [
                [hole.to_json() for hole in end.new_holes] for end in self.ends
            ],
            "source_to_photo": [
                end.source_to_photo.tolist() for end in self.ends
            ],
            "photo_to_spot": [
                [spot.photo_to_spot.tolist() for spot in end.spots]
                for end in self.ends
            ],
            "ends": [
                {
                    "index": end.index,
                    "photo": f"end_{end.index}.png",
                    "holes": [hole.to_json() for hole in end.holes],
                    "new_holes": [hole.to_json() for hole in end.new_holes],
                    "source_to_photo": end.source_to_photo.tolist(),
                    "spots": [
                        {
                            "spot": spot.spot,
                            "rectified": (
                                f"end_{end.index}_spot_{spot.spot}_rectified.png"
                            ),
                            "photo_to_spot": spot.photo_to_spot.tolist(),
                            "rim_keypoints_px": spot.rim_keypoints_px.tolist(),
                            "rim_keypoints_norm": (
                                spot.rim_keypoints_px / (self.canvas - 1)
                            ).tolist(),
                            "holes": [[h.x, h.y] for h in spot.holes],
                            "hole_centers_px": _hole_centers_px(
                                spot.holes, self.rectified
                            ),
                            "new_holes": [[h.x, h.y] for h in spot.new_holes],
                            "new_hole_centers_px": _hole_centers_px(
                                spot.new_holes, self.rectified
                            ),
                        }
                        for spot in end.spots
                    ],
                }
                for end in self.ends
            ],
        }

    def samples(self) -> list[dict[str, object]]:
        """One alignment/detection sample per end and spot."""
        samples = []
        for end in self.ends:
            for spot in end.spots:
                sample_id = (
                    f"{self.spec.round_id}_e{end.index:02d}_s{spot.spot}"
                )
                previous = (
                    f"{self.spec.round_id}_e{end.index - 1:02d}_s{spot.spot}"
                    if end.index
                    else None
                )
                samples.append(
                    {
                        "sample_id": sample_id,
                        "round_id": self.spec.round_id,
                        "face_id": self.spec.round_id,
                        "face_type": self.spec.face_type,
                        "split": self.spec.split,
                        "end_index": end.index,
                        "spot": spot.spot,
                        "image": (
                            f"{self.spec.directory}/"
                            f"end_{end.index}_spot_{spot.spot}_rectified.png"
                        ),
                        "photo": f"{self.spec.directory}/end_{end.index}.png",
                        "previous_sample_id": previous,
                        "photo_to_spot": spot.photo_to_spot.tolist(),
                        "rim_keypoints_px": spot.rim_keypoints_px.tolist(),
                        "rim_keypoints_norm": (
                            spot.rim_keypoints_px / (self.canvas - 1)
                        ).tolist(),
                        "holes": [[h.x, h.y] for h in spot.holes],
                        "hole_centers_px": _hole_centers_px(
                            spot.holes, self.rectified
                        ),
                        "new_holes": [[h.x, h.y] for h in spot.new_holes],
                        "new_hole_centers_px": _hole_centers_px(
                            spot.new_holes, self.rectified
                        ),
                    }
                )
        return samples


def _hole_centers_px(holes: list[Hole], resolution: int) -> list[list[float]]:
    return [
        [
            (hole.x + 1) / 2 * (resolution - 1),
            (hole.y + 1) / 2 * (resolution - 1),
        ]
        for hole in holes
    ]


# Stable validation/test identities: adding training rounds must not
# move a face that was already evaluated into the training split.
VAL_ROUND = 10
TEST_ROUND = 11


def split_for(round_index: int, rounds: int) -> str:
    """Whole-round split with stable val/test rounds as the set grows."""
    if rounds < 3:
        raise ValueError("at least 3 rounds per face are needed for splits")
    if rounds <= TEST_ROUND:
        val_round, test_round = rounds - 2, rounds - 1
    else:
        val_round, test_round = VAL_ROUND, TEST_ROUND
    if round_index == test_round:
        return "test"
    if round_index == val_round:
        return "val"
    return "train"


def make_round_spec(
    face_type: str,
    round_index: int,
    split: str,
    *,
    seed: int,
    end_count: int,
    holes_per_end: int,
    canvas: int,
    damage: bool = True,
) -> RoundSpec:
    """Sample one round's identity; all of its ends share this spec."""
    if face_type not in FACE_TYPES:
        raise ValueError(f"unknown face type: {face_type!r}")
    rng = random.Random(seed)
    return RoundSpec(
        round_id=f"{face_type}_round_{round_index:03d}",
        round_index=round_index,
        face_type=face_type,
        split=split,
        seed=seed,
        end_count=end_count,
        holes_per_end=holes_per_end,
        max_radius=rng.uniform(0.72, 0.82),
        brightness=rng.uniform(0.85, 1.15),
        contrast=rng.uniform(0.85, 1.15),
        damage=damage,
        base_pose=CameraPose(
            rotation_deg=rng.uniform(-12, 12),
            scale=rng.uniform(0.82, 1.0),
            tx=rng.uniform(-0.035, 0.035) * canvas,
            ty=rng.uniform(-0.035, 0.035) * canvas,
            keystone_x=rng.uniform(-0.05, 0.05),
            keystone_y=rng.uniform(-0.05, 0.05),
        ),
    )


def _camera_from_pose(
    source_size: tuple[int, int], canvas: int, pose: CameraPose
) -> torch.Tensor:
    width, height = source_size
    src = _source_corners(width, height)
    margin = round(canvas * 0.06)
    fit = (
        min(
            (canvas - 2 * margin) / width,
            (canvas - 2 * margin) / height,
        )
        * pose.scale
    )
    angle = math.radians(pose.rotation_deg)
    cos, sin = math.cos(angle), math.sin(angle)
    keystone_x = pose.keystone_x * canvas
    keystone_y = pose.keystone_y * canvas
    cx = cy = (canvas - 1) / 2
    half_w, half_h = (width - 1) / 2, (height - 1) / 2

    dst = []
    for index, (dx, dy) in enumerate(
        [(-half_w, -half_h), (half_w, -half_h), (half_w, half_h), (-half_w, half_h)]
    ):
        x = cx + fit * (cos * dx - sin * dy) + pose.tx
        y = cy + fit * (sin * dx + cos * dy) + pose.ty
        x += -keystone_x if index in (0, 3) else keystone_x
        y += -keystone_y if index in (0, 1) else keystone_y
        dst.append([x, y])
    return _homography_from_pairs(src, _fit_quad(torch.tensor(dst), canvas))


def _warp_with_background(
    source: torch.Tensor,
    source_to_photo: torch.Tensor,
    canvas: int,
    background: torch.Tensor,
) -> torch.Tensor:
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
    return warped * alpha + background * (1 - alpha)


def _apply_appearance(
    image: torch.Tensor, brightness: float, contrast: float
) -> torch.Tensor:
    mean = image.mean(dim=(1, 2), keepdim=True)
    return ((image - mean) * contrast + mean).mul(brightness).clamp(0, 1)


def _damage_face(image: torch.Tensor, generator: torch.Generator) -> torch.Tensor:
    roll = float(torch.rand(1, generator=generator))
    if roll < 0.4:
        return image
    if roll < 0.75:
        return paint_crease(image, generator)
    return paint_tear(image, generator)


def _damage_sheet(
    sheet: torch.Tensor,
    centers_px: torch.Tensor,
    spot_size: int,
    generator: torch.Generator,
) -> None:
    """Apply static damage per spot; the sheet is cloned across ends."""
    for cx, cy in centers_px.tolist():
        roll = float(torch.rand(1, generator=generator))
        if roll < 0.5:
            continue
        x0 = round(cx - (spot_size - 1) / 2)
        y0 = round(cy - (spot_size - 1) / 2)
        patch = sheet[:, y0 : y0 + spot_size, x0 : x0 + spot_size].clone()
        if patch.shape != (3, spot_size, spot_size):
            continue
        if roll < 0.8:
            patch = paint_crease(patch, generator)
        else:
            patch = paint_tear(patch, generator)
        sheet[:, y0 : y0 + spot_size, x0 : x0 + spot_size] = patch


def _sample_new_holes(
    rng: random.Random,
    face_type: str,
    existing: list[Hole],
    count: int,
    end_index: int,
    max_radius: float,
) -> list[Hole]:
    """Sample non-overlapping holes, balanced across spots on 3-spots."""
    new: list[Hole] = []
    diameter = 0.0465 if face_type == "single" else 0.093
    min_distance = diameter * 0.9
    for index in range(count):
        spot = 0 if face_type == "single" else (end_index * count + index) % 3
        for _ in range(2000):
            radius = max_radius * math.sqrt(rng.random())
            angle = rng.random() * 2 * math.pi
            x = radius * math.cos(angle)
            y = radius * math.sin(angle)
            if all(
                math.hypot(x - hole.x, y - hole.y) >= min_distance
                for hole in [*existing, *new]
                if hole.spot == spot
            ):
                break
        else:
            raise RuntimeError(
                f"could not place hole {index} on {face_type} spot {spot}"
            )
        new.append(Hole(spot, x, y))
    return new


def build_round(
    spec: RoundSpec,
    *,
    canvas: int = 512,
    rectified: int = 256,
    face_size: int = 512,
    spot_size: int = 256,
    base_mode: str = "synthetic",
    real_bases: RealBaseLibrary | None = None,
    real_subset: int = 7,
    real_texture_scale: float = 2.0,
    base_annotations: dict[str, dict[str, object]] | None = None,
) -> Round:
    """Build one complete same-face practice round.

    ``base_mode='real'`` composites local real-photo textures into the
    face/spot geometry. Real bases already carry natural wear, so the
    synthetic crease/tear pass is only applied to synthetic bases.

    Base, damage and background RNG streams are separate, so a real
    and a synthetic run with the same seed share holes, camera paths
    and backgrounds — only the base texture differs.
    """
    rng = random.Random(spec.seed)
    # The base texture gets its own stream: real and synthetic arms
    # must share the same holes, camera path, damage and background.
    base_rng = random.Random(spec.seed ^ 0xBA5E)
    torch_generator = torch.Generator().manual_seed(spec.seed)
    damage_generator = torch.Generator().manual_seed(spec.seed ^ 0xDA4A6E)
    if base_mode == "real":
        if real_bases is None:
            raise ValueError("real base mode needs a discovered library")
        base, centers_px, rim_px, source_size, spot_count = make_real_base(
            real_bases,
            spec.face_type,
            face_size=face_size,
            spot_size=spot_size,
            rng=base_rng,
            subset=real_subset,
            texture_scale=real_texture_scale,
            annotations=base_annotations,
        )
    elif base_mode == "synthetic":
        if spec.face_type == "single":
            base = paint_face(face_size)
            if spec.damage:
                base = _damage_face(base, damage_generator)
            centers_px = None
            rim_px = (face_size - 1) / 2
            source_size = (face_size, face_size)
            spot_count = 1
        else:
            base, centers_px = paint_sheet(spot_size, spec.face_type)
            if spec.damage:
                _damage_sheet(base, centers_px, spot_size, damage_generator)
            rim_px = (spot_size - 1) / 2
            source_size = (base.shape[2], base.shape[1])
            spot_count = 3
    else:
        raise ValueError(f"unknown base mode: {base_mode!r}")

    background = _random_background(canvas, torch_generator)
    cumulative: list[Hole] = []
    ends = []
    for end_index in range(spec.end_count):
        new_holes = (
            []
            if end_index == 0
            else _sample_new_holes(
                rng,
                spec.face_type,
                cumulative,
                spec.holes_per_end,
                end_index,
                spec.max_radius,
            )
        )
        cumulative = [*cumulative, *new_holes]
        source = base.clone()
        if spec.face_type == "single":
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

        pose = CameraPose(
            rotation_deg=spec.base_pose.rotation_deg + rng.uniform(-0.5, 0.5),
            scale=spec.base_pose.scale * rng.uniform(0.99, 1.01),
            tx=spec.base_pose.tx + rng.uniform(-3, 3),
            ty=spec.base_pose.ty + rng.uniform(-3, 3),
            keystone_x=spec.base_pose.keystone_x + rng.uniform(-0.004, 0.004),
            keystone_y=spec.base_pose.keystone_y + rng.uniform(-0.004, 0.004),
        )
        source_to_photo = _camera_from_pose(source_size, canvas, pose)
        photo = _warp_with_background(
            source, source_to_photo, canvas, background
        )
        photo = camera_round_trip(
            _apply_appearance(
                photo,
                spec.brightness * rng.uniform(0.97, 1.03),
                spec.contrast,
            )
        )
        to_source = torch.linalg.inv(source_to_photo)

        spots = []
        for spot in range(spot_count):
            if spec.face_type == "single":
                photo_to_spot = _face_from_source(face_size) @ to_source
                center = torch.tensor(
                    [(face_size - 1) / 2, (face_size - 1) / 2]
                )
                radius = (face_size - 1) / 2
            else:
                photo_to_spot = (
                    _spot_from_source(centers_px[spot], rim_px) @ to_source
                )
                center = centers_px[spot]
                radius = rim_px
            spots.append(
                SpotFrame(
                    spot=spot,
                    rectified=_rectify(photo, photo_to_spot, rectified),
                    photo_to_spot=photo_to_spot,
                    rim_keypoints_px=warped_rim_extremes(
                        source_to_photo, tuple(center.tolist()), radius
                    ),
                    holes=[hole for hole in cumulative if hole.spot == spot],
                    new_holes=[hole for hole in new_holes if hole.spot == spot],
                )
            )
        ends.append(
            LongitudinalEnd(
                index=end_index,
                photo=photo,
                source_to_photo=source_to_photo,
                spots=spots,
                holes=list(cumulative),
                new_holes=new_holes,
            )
        )
    return Round(spec=spec, ends=ends, canvas=canvas, rectified=rectified)


def _punch_sheet_holes(
    sheet: torch.Tensor,
    centers_px: torch.Tensor,
    rim_px: float,
    hole_radius_px: float,
    holes: list[Hole],
) -> None:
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


def write_round(round_: Round, out_root: Path, *, force: bool = False) -> None:
    """Write one round's images and ``sequence.json``."""
    out_dir = out_root / round_.spec.directory
    if out_dir.exists() and any(out_dir.iterdir()) and not force:
        raise FileExistsError(
            f"{out_dir} is not empty; pass --force to overwrite it"
        )
    out_dir.mkdir(parents=True, exist_ok=True)
    for end in round_.ends:
        _save_image(end.photo, out_dir / f"end_{end.index}.png")
        for spot in end.spots:
            _save_image(
                spot.rectified,
                out_dir / f"end_{end.index}_spot_{spot.spot}_rectified.png",
            )
    (out_dir / "sequence.json").write_text(
        json.dumps(round_.metadata(), indent=2) + "\n"
    )


def generate_dataset(
    *,
    out: Path,
    faces: tuple[str, ...] = FACE_TYPES,
    rounds: int = 42,
    ends: int = 7,
    holes_per_end: int = 3,
    seed: int = 20261226,
    canvas: int = 512,
    rectified: int = 256,
    face_size: int = 512,
    spot_size: int = 256,
    damage: bool = True,
    base_mode: str = "synthetic",
    real_root: Path | None = None,
    real_subset: int = 7,
    real_texture_scale: float = 2.0,
    base_annotations_path: Path | None = None,
    force: bool = False,
) -> dict[str, object]:
    """Generate the full dataset, one round in memory at a time."""
    if rounds < 3:
        raise ValueError("at least 3 rounds per face are needed for splits")
    if ends < 2:
        raise ValueError("a longitudinal round needs at least 2 ends")
    if holes_per_end < 1:
        raise ValueError("holes_per_end must be positive")
    if base_mode not in ("synthetic", "real"):
        raise ValueError(f"unknown base mode: {base_mode!r}")
    if real_subset < 1:
        raise ValueError("real_subset must be positive")
    if real_texture_scale < 0:
        raise ValueError("real_texture_scale must be non-negative")
    real_bases = None
    base_annotations = None
    if base_mode == "real" and base_annotations_path is not None:
        base_annotations = load_base_annotations(base_annotations_path)
    if base_mode == "real":
        if real_root is None:
            raise ValueError("real base mode needs --real-root")
        real_bases = discover_real_bases(real_root)
        missing = [
            face_type
            for face_type in faces
            if (face_type == "single" and not real_bases.single)
            or (face_type != "single" and not real_bases.sheets)
        ]
        if missing:
            raise ValueError(
                f"no real bases discovered for: {', '.join(missing)}"
            )
    if out.exists() and any(out.iterdir()) and not force:
        raise FileExistsError(
            f"{out} is not empty; pass --force to overwrite it"
        )
    out.mkdir(parents=True, exist_ok=True)

    round_entries = []
    sample_count = 0
    with (out / "samples.jsonl").open("w") as samples_file:
        for face_index, face_type in enumerate(faces):
            for round_index in range(rounds):
                spec = make_round_spec(
                    face_type,
                    round_index,
                    split_for(round_index, rounds),
                    seed=seed + face_index * 100000 + round_index,
                    end_count=ends,
                    holes_per_end=holes_per_end,
                    canvas=canvas,
                    damage=damage,
                )
                round_ = build_round(
                    spec,
                    canvas=canvas,
                    rectified=rectified,
                    face_size=face_size,
                    spot_size=spot_size,
                    base_mode=base_mode,
                    real_bases=real_bases,
                    real_subset=real_subset,
                    real_texture_scale=real_texture_scale,
                    base_annotations=base_annotations,
                )
                write_round(round_, out, force=force)
                round_entries.append(
                    {
                        "round_id": spec.round_id,
                        "face_type": face_type,
                        "split": spec.split,
                        "seed": spec.seed,
                        "path": spec.directory,
                        "end_count": ends,
                        "holes_per_end": holes_per_end,
                        "hole_counts": [len(end.holes) for end in round_.ends],
                    }
                )
                for sample in round_.samples():
                    samples_file.write(json.dumps(sample) + "\n")
                    sample_count += 1
                print(
                    f"{spec.round_id} [{spec.split}]: "
                    f"holes={[len(end.holes) for end in round_.ends]}"
                )

    manifest = {
        "version": 1,
        "seed": seed,
        "face_types": list(faces),
        "rounds_per_face": rounds,
        "ends_per_round": ends,
        "holes_per_end": holes_per_end,
        "canvas": canvas,
        "rectified": rectified,
        "damage": damage,
        "base_mode": base_mode,
        "real_bases": real_bases.counts() if real_bases else None,
        "real_subset": real_subset if base_mode == "real" else None,
        "real_texture_scale": (
            real_texture_scale if base_mode == "real" else None
        ),
        "annotated_bases": (
            len(base_annotations) if base_annotations else 0
        ),
        "split_policy": (
            "whole rounds; rounds 10/11 per face are val/test "
            "(last two when fewer than 12)"
        ),
        "coordinates": {
            "holes": "face-normalized, spot-local; radius 1 is the spot rim",
            "rim_keypoints": "photo pixels, order top/right/bottom/left",
            "photo_to_spot": "row-major 3x3, photo pixels to spot-normalized",
        },
        "rounds": round_entries,
        "sample_count": sample_count,
    }
    (out / "manifest.json").write_text(json.dumps(manifest, indent=2) + "\n")
    return manifest


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument(
        "--out",
        type=Path,
        default=None,
        help=(
            "output directory (default: generated/longitudinal, or "
            "generated/longitudinal-real with --base real)"
        ),
    )
    parser.add_argument(
        "--base",
        choices=("synthetic", "real"),
        default="synthetic",
        help="painted synthetic bases or local real-photo textures",
    )
    parser.add_argument(
        "--real-root",
        type=Path,
        default=Path(__file__).resolve().parents[2] / "debug_out",
        help="local calibration artifacts (default: debug_out)",
    )
    parser.add_argument(
        "--real-subset",
        type=int,
        default=7,
        help="real bases per residual median (default: 7)",
    )
    parser.add_argument(
        "--real-texture-scale",
        type=float,
        default=2.0,
        help="high-frequency real texture strength (default: 2.0)",
    )
    parser.add_argument(
        "--base-annotations",
        type=Path,
        default=None,
        help=(
            "annotator JSONL export; clean bases are used and their "
            "marked holes/damage are masked from the texture"
        ),
    )
    parser.add_argument(
        "--faces",
        nargs="+",
        choices=FACE_TYPES,
        default=list(FACE_TYPES),
    )
    parser.add_argument("--rounds", type=int, default=42, help="per face")
    parser.add_argument("--ends", type=int, default=7, help="per round")
    parser.add_argument("--holes-per-end", type=int, default=3)
    parser.add_argument("--seed", type=int, default=20261226)
    parser.add_argument("--canvas", type=int, default=512)
    parser.add_argument("--rectified", type=int, default=256)
    parser.add_argument("--face-size", type=int, default=512)
    parser.add_argument("--spot-size", type=int, default=256)
    parser.add_argument(
        "--no-damage",
        action="store_true",
        help="omit static creases/tears (holes still accumulate)",
    )
    parser.add_argument(
        "--force",
        action="store_true",
        help="overwrite files in a non-empty output directory",
    )
    args = parser.parse_args()

    out = args.out
    if out is None:
        name = "longitudinal-real" if args.base == "real" else "longitudinal"
        out = Path(__file__).resolve().parent / "generated" / name

    manifest = generate_dataset(
        out=out,
        faces=tuple(args.faces),
        rounds=args.rounds,
        ends=args.ends,
        holes_per_end=args.holes_per_end,
        seed=args.seed,
        canvas=args.canvas,
        rectified=args.rectified,
        face_size=args.face_size,
        spot_size=args.spot_size,
        damage=not args.no_damage,
        base_mode=args.base,
        real_root=args.real_root,
        real_subset=args.real_subset,
        real_texture_scale=args.real_texture_scale,
        base_annotations_path=args.base_annotations,
        force=args.force,
    )
    print(
        f"wrote {len(manifest['rounds'])} rounds / "
        f"{manifest['sample_count']} samples -> {out}"
    )


if __name__ == "__main__":
    main()