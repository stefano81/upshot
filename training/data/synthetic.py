"""Synthetic training data — the Dart `paintFace` fixture promoted
to a generator (docs/TRAINING.md, "Data" sections).

Task A (`ArrowSynthetic`): rectified faces at recognition
resolution, holes punched at true scale, crease negatives, the
camera model (Gaussian blur + JPEG round-trip) and impulse noise.
Task B (`RimSynthetic`): whole scenes — a painted face embedded in
a random background under a random rotation/scale/keystone warp —
with EXACT rim-keypoint labels (the four canonical rim points
mapped through the same homography as the pixels).

Deterministic per index under the dataset's seed, so a training
run is reproducible regardless of DataLoader order. The camera
round-trip and painting run through PIL to match the Dart
fixture's soften pipeline exactly.
"""

from __future__ import annotations

import io
import math

import numpy
import torch
import torch.nn.functional as F
from PIL import Image, ImageFilter
from torch.utils.data import Dataset

from common.augment import salt_and_pepper

# WA 10-zone colors, value 10 (gold, innermost) → 1 (white, rim).
_ZONE_COLORS = [
    (255, 214, 10),
    (255, 214, 10),
    (227, 28, 35),
    (227, 28, 35),
    (0, 158, 224),
    (0, 158, 224),
    (24, 24, 24),
    (24, 24, 24),
    (248, 248, 242),
    (248, 248, 242),
]
_BOSS_COLOR = (112, 102, 92)
_HOLE_DARK = (28, 25, 22)
_HOLE_LIGHT = (196, 176, 148)  # boss showing through the black zone
_CREASE_COLOR = (205, 200, 192)
# Arrow geometry: shaft diameter 9.3 mm against a 40 cm face.
_SHAFT_MM = 9.3
_FACE_40_CM = 400.0


def _to_pil(image: torch.Tensor) -> Image.Image:
    """(3, H, W) float [0, 1] → RGB PIL image."""
    array = (image.clamp(0, 1) * 255).round().to(torch.uint8)
    return Image.fromarray(array.permute(1, 2, 0).numpy(), mode="RGB")


def _to_tensor(image: Image.Image) -> torch.Tensor:
    """RGB PIL image → (3, H, W) float [0, 1]."""
    array = torch.from_numpy(numpy.asarray(image).copy())
    return array.permute(2, 0, 1).float() / 255.0


def camera_round_trip(image: torch.Tensor) -> torch.Tensor:
    """The Dart fixture's soften: Gaussian blur (σ=1) then a JPEG
    round-trip at quality 85."""
    pil = _to_pil(image).filter(ImageFilter.GaussianBlur(radius=1))
    buffer = io.BytesIO()
    pil.save(buffer, format="JPEG", quality=85)
    buffer.seek(0)
    return _to_tensor(Image.open(buffer).convert("RGB"))


def load_image(path) -> torch.Tensor:
    """Any decodable image file → (3, H, W) float [0, 1]."""
    return _to_tensor(Image.open(path).convert("RGB"))


def paint_face(size: int, zones: int = 10) -> torch.Tensor:
    """A rectified WA face: (3, size, size) float [0, 1], boss
    filling the corners, rings painted rim → center like the Dart
    `paintFace` (zone z spans radii [z/zones, (z+1)/zones])."""
    center = (size - 1) / 2
    ys, xs = torch.meshgrid(
        torch.arange(size, dtype=torch.float32),
        torch.arange(size, dtype=torch.float32),
        indexing="ij",
    )
    radius = torch.sqrt((xs - center) ** 2 + (ys - center) ** 2) / center
    image = torch.zeros(3, size, size)
    image[:, radius > 1.0] = (
        torch.tensor(_BOSS_COLOR).float().reshape(3, 1) / 255
    )
    for zone in range(zones - 1, -1, -1):
        mask = radius <= (zone + 1) / zones
        color = torch.tensor(_ZONE_COLORS[zone]).float().reshape(3, 1) / 255
        image[:, mask] = color
    return image


def punch_holes(
    image: torch.Tensor, centers_px: torch.Tensor, hole_radius_px: float
) -> torch.Tensor:
    """Holes at true scale: near-black on the light zones, light
    boss-through on the black zone (values 4–3)."""
    size = image.shape[-1]
    center = (size - 1) / 2
    ys, xs = torch.meshgrid(
        torch.arange(size, dtype=torch.float32),
        torch.arange(size, dtype=torch.float32),
        indexing="ij",
    )
    for x, y in centers_px.tolist():
        dist = torch.sqrt((xs - x) ** 2 + (ys - y) ** 2)
        mask = dist <= hole_radius_px
        if not mask.any():
            continue
        radial = math.hypot(x - center, y - center) / center
        value = 10 - min(9, int(radial * 10))
        color = _HOLE_LIGHT if 3 <= value <= 4 else _HOLE_DARK
        image[:, mask] = torch.tensor(color).float().reshape(3, 1) / 255
    return image


def paint_crease(image: torch.Tensor, generator: torch.Generator) -> torch.Tensor:
    """A crease negative: a light streak across the face — the
    hole-shaped damage the learned engine must NOT fire on."""
    size = image.shape[-1]
    x0 = _rand(generator, 0.0, size)
    y0 = _rand(generator, 0.0, size)
    angle = _rand(generator, 0.0, 2 * math.pi)
    length = size * _rand(generator, 0.3, 0.7)
    color = torch.tensor(_CREASE_COLOR).float() / 255
    steps = max(int(length), 2)
    for step in range(steps):
        t = step / (steps - 1)
        x = int(round(x0 + math.cos(angle) * length * t))
        y = int(round(y0 + math.sin(angle) * length * t))
        for px in (x, x + 1):
            if 0 <= px < size and 0 <= y < size:
                image[:, y, px] = color
    return image


def _rand(generator: torch.Generator, low: float, high: float) -> float:
    return low + float(torch.rand(1, generator=generator)) * (high - low)


class ArrowSynthetic(Dataset):
    """Task A examples: rectified faces, holes at true scale,
    optional crease negatives, camera model, impulse noise.

    ``hole_diameter_px`` defaults to the 40 cm face's scale at
    ``size`` (9.3 mm shaft) — the recognition contract's 8–13 px
    band is covered by varying ``size`` or the override.
    """

    def __init__(
        self,
        length: int,
        size: int = 512,
        hole_diameter_px: float | None = None,
        holes_range: tuple[int, int] = (2, 8),
        crease_share: float = 0.3,
        impulse_share: float = 0.0,
        seed: int = 0,
    ):
        self.length = length
        self.size = size
        self.hole_diameter_px = (
            hole_diameter_px
            if hole_diameter_px is not None
            else size * _SHAFT_MM / _FACE_40_CM
        )
        self.holes_range = holes_range
        self.crease_share = crease_share
        self.impulse_share = impulse_share
        self.seed = seed

    def __len__(self) -> int:
        return self.length

    def __getitem__(self, index: int) -> tuple[torch.Tensor, torch.Tensor]:
        generator = torch.Generator().manual_seed(self.seed * 100003 + index)
        image = paint_face(self.size)
        count = int(
            torch.randint(
                self.holes_range[0],
                self.holes_range[1] + 1,
                (1,),
                generator=generator,
            )
        )
        center = (self.size - 1) / 2
        margin = self.hole_diameter_px
        centers = []
        while len(centers) < count:
            x = _rand(generator, margin, self.size - margin)
            y = _rand(generator, margin, self.size - margin)
            # Holes live on the paper (line-cutter grace at the rim),
            # never fully off the face.
            if math.hypot(x - center, y - center) <= 0.93 * center:
                centers.append([x, y])
        centers_px = torch.tensor(centers)
        image = punch_holes(image, centers_px, self.hole_diameter_px / 2)
        if float(torch.rand(1, generator=generator)) < self.crease_share:
            image = paint_crease(image, generator)
        image = camera_round_trip(image)
        if self.impulse_share > 0:
            image = salt_and_pepper(
                image.unsqueeze(0), self.impulse_share, generator
            ).squeeze(0)
        return image, centers_px


def _homography_from_pairs(src: torch.Tensor, dst: torch.Tensor) -> torch.Tensor:
    """3×3 homography mapping four src points to four dst points
    (pixel-center coordinates, h[2, 2] = 1)."""
    a = torch.zeros(8, 8)
    b = torch.zeros(8)
    for i, ((x, y), (u, v)) in enumerate(zip(src.tolist(), dst.tolist())):
        a[2 * i] = torch.tensor([x, y, 1, 0, 0, 0, -u * x, -u * y])
        b[2 * i] = u
        a[2 * i + 1] = torch.tensor([0, 0, 0, x, y, 1, -v * x, -v * y])
        b[2 * i + 1] = v
    h = torch.linalg.solve(a, b)
    return torch.cat([h, torch.tensor([1.0])]).reshape(3, 3)


def _apply_h(h: torch.Tensor, points: torch.Tensor) -> torch.Tensor:
    """Maps (N, 2) points through h (pixel-center coordinates)."""
    ones = torch.ones(points.shape[0], 1)
    hom = torch.cat([points, ones], dim=1) @ h.T
    return hom[:, :2] / hom[:, 2:3]


def _fit_quad(dst: torch.Tensor, canvas: int, margin: float = 2.0) -> torch.Tensor:
    """Shrinks the quad about its centroid until it fits the canvas
    — the homography is built from the FITTED quad, so labels stay
    exact and inside [0, 1] (the model's whole output range)."""
    centroid = dst.mean(dim=0)
    scale = 1.0
    for point in dst:
        offset = point - centroid
        for component in range(2):
            if offset[component] > 0:
                allowed = (canvas - 1 - margin - centroid[component]) / offset[
                    component
                ]
            elif offset[component] < 0:
                allowed = (margin - centroid[component]) / offset[component]
            else:
                continue
            scale = min(scale, float(allowed))
    if scale >= 1.0:
        return dst
    return centroid + (dst - centroid) * max(scale, 0.05)


def _random_background(size: int, generator: torch.Generator) -> torch.Tensor:
    """A smooth random color field — club-wall-ish, never face-like."""
    small = torch.rand(3, 4, 4, generator=generator)
    field = F.interpolate(small.unsqueeze(0), size=(size, size), mode="bilinear")
    return field.squeeze(0)


class RimSynthetic(Dataset):
    """Task B examples: a face in a scene under a random
    rotation/scale/keystone warp, exact rim-keypoint labels.

    The four canonical rim points (top, right, bottom, left of the
    outer ring) map through the SAME homography as the pixels, so
    the labels are exact by construction — including under
    keystone, where no bbox-derived label could be.
    """

    def __init__(
        self,
        length: int,
        canvas: int = 512,
        face_size_range: tuple[int, int] = (200, 420),
        rotation_deg: float = 20.0,
        keystone: float = 0.15,
        impulse_share: float = 0.0,
        seed: int = 0,
    ):
        self.length = length
        self.canvas = canvas
        self.face_size_range = face_size_range
        self.rotation_deg = rotation_deg
        self.keystone = keystone
        self.impulse_share = impulse_share
        self.seed = seed

    def __len__(self) -> int:
        return self.length

    def __getitem__(self, index: int) -> tuple[torch.Tensor, torch.Tensor]:
        generator = torch.Generator().manual_seed(self.seed * 100003 + index)
        face_size = int(
            torch.randint(
                self.face_size_range[0],
                self.face_size_range[1] + 1,
                (1,),
                generator=generator,
            )
        )
        face = paint_face(face_size)
        # A few holes for realism; the labels are the rim only.
        hole_count = int(torch.randint(1, 5, (1,), generator=generator))
        hole_radius = face_size * _SHAFT_MM / _FACE_40_CM / 2
        holes = torch.tensor(
            [
                [
                    _rand(generator, 40.0, face_size - 40.0),
                    _rand(generator, 40.0, face_size - 40.0),
                ]
                for _ in range(hole_count)
            ]
        )
        face = punch_holes(face, holes, hole_radius)

        # Destination quad: the face's square corners placed with
        # rotation, scale and per-corner keystone jitter, then
        # fitted to the canvas.
        cx = _rand(generator, self.canvas * 0.3, self.canvas * 0.7)
        cy = _rand(generator, self.canvas * 0.3, self.canvas * 0.7)
        half = face_size / 2
        angle = math.radians(_rand(generator, -self.rotation_deg, self.rotation_deg))
        cos, sin = math.cos(angle), math.sin(angle)
        dst = []
        for dx, dy in [(-half, -half), (half, -half), (half, half), (-half, half)]:
            jx = _rand(generator, -self.keystone, self.keystone) * face_size
            jy = _rand(generator, -self.keystone, self.keystone) * face_size
            dst.append([cx + cos * dx - sin * dy + jx, cy + sin * dx + cos * dy + jy])
        src = torch.tensor(
            [
                [0.0, 0.0],
                [float(face_size - 1), 0.0],
                [float(face_size - 1), float(face_size - 1)],
                [0.0, float(face_size - 1)],
            ]
        )
        dst = _fit_quad(torch.tensor(dst), self.canvas)
        h = _homography_from_pairs(src, dst)

        # Warp: sample the face where the inverse mapping lands
        # inside it; the random background shows elsewhere.
        background = _random_background(self.canvas, generator)
        grid_y, grid_x = torch.meshgrid(
            torch.arange(self.canvas, dtype=torch.float32),
            torch.arange(self.canvas, dtype=torch.float32),
            indexing="ij",
        )
        pixels = torch.stack([grid_x.reshape(-1), grid_y.reshape(-1)], dim=1)
        source = _apply_h(torch.linalg.inv(h), pixels)
        inside = (
            (source[:, 0] >= 0)
            & (source[:, 0] <= face_size - 1)
            & (source[:, 1] >= 0)
            & (source[:, 1] <= face_size - 1)
        )
        # grid_sample takes normalized coordinates (align_corners
        # keeps the pixel-center convention the labels use).
        norm = source.clone()
        norm[:, 0] = 2 * source[:, 0] / (face_size - 1) - 1
        norm[:, 1] = 2 * source[:, 1] / (face_size - 1) - 1
        warped = F.grid_sample(
            face.unsqueeze(0),
            norm.reshape(1, self.canvas, self.canvas, 2),
            mode="bilinear",
            padding_mode="zeros",
            align_corners=True,
        ).squeeze(0)
        alpha = inside.reshape(1, self.canvas, self.canvas).float()
        scene = warped * alpha + background * (1 - alpha)
        scene = camera_round_trip(scene)
        if self.impulse_share > 0:
            scene = salt_and_pepper(
                scene.unsqueeze(0), self.impulse_share, generator
            ).squeeze(0)

        # Labels: the canonical rim points through the same h.
        center = (face_size - 1) / 2
        rim = torch.tensor(
            [
                [center, 0.0],                      # top
                [float(face_size - 1), center],     # right
                [center, float(face_size - 1)],     # bottom
                [0.0, center],                      # left
            ]
        )
        keypoints = _apply_h(h, rim) / (self.canvas - 1)
        return scene, keypoints
