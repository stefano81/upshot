"""Synthetic training data — the Dart `paintFace` fixture promoted
to a generator (docs/TRAINING.md, "Data" sections).

Task A (`ArrowSynthetic`): rectified faces at recognition
resolution, holes punched at true scale, crease negatives, the
camera model (Gaussian blur + JPEG round-trip) and impulse noise.
The hardened mix (2026-12-21, the real-photo eval's diagnosed
gaps): half the faces are 5-zone SPOTS at the 20 cm scale (holes
~2× the 40 cm face's), a quarter of the images carry a wide-tear
negative, and a quarter of the holes straddle ring boundaries —
linebreakers — with a share of the tears crossing the rim.
Task B (`RimSynthetic`): whole scenes — a painted face embedded in
a random background under a random rotation/scale/keystone warp —
with EXACT rim-keypoint labels in the PHOTO-FRAME convention: the
topmost/rightmost/bottommost/leftmost points of the warped rim
(`warped_rim_extremes`), the same convention as the manual taps and
the zone-seed boxes. A painted face is rotationally symmetric, so
labels that track the face frame (the canonical rim points through
the homography) name structure the photo does not show — the model
can only hit them by hallucinating rotation (the step-1 transfer
test's finding); the photo-frame extremes name only observable
structure. At zero rotation and keystone the two conventions
coincide.
Task B sheets (`SheetSynthetic`): the same scene treatment for
printed 3-spot sheets — three 5-zone spots on white paper at the
printed 2.1-radii spacing, vertical column and apex-up triangle,
one detection instance with three exact keypoint sets (#64). The
sheet labels are in the SAME photo-frame convention as the
single-face scenes: each spot's warped rim's
topmost/rightmost/bottommost/leftmost points (`warped_rim_extremes`
per spot through the scene's homography) — the manual-tap and
zone-seed convention, the structure a photo actually shows.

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
from PIL import Image, ImageDraw, ImageFilter
from torch.utils.data import Dataset

from common.augment import salt_and_pepper
from data.arrow_overlay import paint_arrows
from data.hole_paste import HoleCrop, paste_holes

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
_BLACK_ZONE = (24, 24, 24)
_HOLE_DARK = (28, 25, 22)
_HOLE_LIGHT = (196, 176, 148)  # boss showing through the black zone
_CREASE_COLOR = (205, 200, 192)
# Wide-tear geometry (the adjudicated 3-spot tear): a gash
# mid-9-to-mid-9 long and X-circle wide, in fractions of the face
# radius so the same tear teaches both face types; a light
# torn-paper flap around a dark core, both edged dark.
_TEAR_HALF_EXTENT = (0.30, 0.42)  # of the face radius (mid-9 ≈ 0.37)
_TEAR_HALF_WIDTH = (0.07, 0.12)  # of the face radius (X circle ≈ 0.10)
_TEAR_RIM_SHARE = 0.35  # tears placed to cross the face rim
_TEAR_FLAP_COLOR = (235, 228, 195)
_TEAR_CORE_COLOR = (34, 30, 26)
# Arrow geometry: shaft diameter 9.3 mm against a 40 cm face.
_SHAFT_MM = 9.3
_FACE_40_CM = 400.0
# Printed 3-spot sheet geometry, mirroring the app's TargetFace:
# spot centers sit 2.1 spot radii apart (rims nearly touch), in a
# vertical column or an apex-up triangle; the spots printed on the
# 40 cm triple sheets are 20 cm across.
_SHEET_SPACING_RADII = 2.1
_SPOT_20_CM = 200.0
_PAPER_COLOR = (248, 248, 242)  # sheet paper — the sequence's face-white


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


def paint_face(
    size: int,
    zones: int = 10,
    outside: tuple[int, int, int] | None = None,
) -> torch.Tensor:
    """A rectified WA face: (3, size, size) float [0, 1], rings
    painted rim → center like the Dart `paintFace` (zone z spans
    radii [z/zones, (z+1)/zones]). ``outside`` fills beyond the rim
    — the boss by default; the spot variant passes the sheet's
    paper."""
    center = (size - 1) / 2
    ys, xs = torch.meshgrid(
        torch.arange(size, dtype=torch.float32),
        torch.arange(size, dtype=torch.float32),
        indexing="ij",
    )
    radius = torch.sqrt((xs - center) ** 2 + (ys - center) ** 2) / center
    image = torch.zeros(3, size, size)
    beyond = outside if outside is not None else _BOSS_COLOR
    image[:, radius > 1.0] = (
        torch.tensor(beyond).float().reshape(3, 1) / 255
    )
    for zone in range(zones - 1, -1, -1):
        mask = radius <= (zone + 1) / zones
        color = torch.tensor(_ZONE_COLORS[zone]).float().reshape(3, 1) / 255
        image[:, mask] = color
    return image


def punch_holes(
    image: torch.Tensor,
    centers_px: torch.Tensor,
    hole_radius_px: float,
    zones: int = 10,
) -> torch.Tensor:
    """Holes at true scale: near-black on the light zones, light
    boss-through on a black zone (values 4–3) — the ring table at
    ``zones`` decides; 5-zone spots have no black ring, so their
    holes are always dark."""
    if not 1 <= zones <= len(_ZONE_COLORS):
        raise ValueError(f"zones must be within [1, {len(_ZONE_COLORS)}]")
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
        ring = min(zones - 1, int(radial * zones))
        color = _HOLE_LIGHT if _ZONE_COLORS[ring] == _BLACK_ZONE else _HOLE_DARK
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


def paint_tear(image: torch.Tensor, generator: torch.Generator) -> torch.Tensor:
    """A wide-tear negative (the adjudicated 3-spot damage): an
    irregular gash — mid-9-to-mid-9 long, X-circle wide — a light
    torn-paper flap around a dark core, the whole boundary edged
    dark. Long high-contrast edges are exactly what the learned
    engine must NOT fire on; the synthetic creases cover the thin
    end of that class, this covers the wide end. A share of the
    tears is placed to cross the face rim, carrying the same
    evidence to the rim's own edge."""
    size = image.shape[-1]
    radius = (size - 1) / 2
    half_extent = radius * _rand(generator, *_TEAR_HALF_EXTENT)
    half_width = radius * _rand(generator, *_TEAR_HALF_WIDTH)
    angle = _rand(generator, 0.0, 2 * math.pi)
    cos_a, sin_a = math.cos(angle), math.sin(angle)
    # Placement: on the face's middle (within 0.4 radii), or — for
    # _TEAR_RIM_SHARE of tears — out at the rim, so the gash cuts
    # across it. The central cap keeps those two classes disjoint.
    if _rand(generator, 0.0, 1.0) < _TEAR_RIM_SHARE:
        distance = radius * _rand(generator, 0.75, 0.95)
    else:
        distance = radius * 0.4 * math.sqrt(_rand(generator, 0.0, 1.0))
    azimuth = _rand(generator, 0.0, 2 * math.pi)
    cx = radius + math.cos(azimuth) * distance
    cy = radius + math.sin(azimuth) * distance
    flap = tuple(
        int(round(v + _rand(generator, -8.0, 8.0))) for v in _TEAR_FLAP_COLOR
    )
    core = tuple(
        int(round(v + _rand(generator, -6.0, 6.0))) for v in _TEAR_CORE_COLOR
    )
    # The gash outline: stations along the axis, each with its own
    # width and a wobbling center line; the dark core rides one
    # side of the flap, offset by `shift`.
    left: list[tuple[float, float]] = []
    right: list[tuple[float, float]] = []
    core_left: list[tuple[float, float]] = []
    core_right: list[tuple[float, float]] = []
    shift = 0.35 * half_width
    stations = 9
    for station in range(stations):
        t = -1.0 + 2.0 * station / (stations - 1)
        wobble = _rand(generator, -0.2, 0.2) * half_width
        width = half_width * _rand(generator, 0.55, 1.0)
        ax = cx + cos_a * t * half_extent - sin_a * wobble
        ay = cy + sin_a * t * half_extent + cos_a * wobble
        left.append((ax - sin_a * width, ay + cos_a * width))
        right.append((ax + sin_a * width, ay - cos_a * width))
        core_left.append(
            (
                ax - sin_a * (shift + 0.45 * width),
                ay + cos_a * (shift + 0.45 * width),
            )
        )
        core_right.append(
            (
                ax - sin_a * (shift - 0.45 * width),
                ay + cos_a * (shift - 0.45 * width),
            )
        )
    pil = _to_pil(image)
    draw = ImageDraw.Draw(pil)
    outline = left + right[::-1] + [left[0]]
    draw.polygon(outline, fill=flap)
    draw.line(outline, fill=core, width=3, joint="curve")
    draw.polygon(core_left + core_right[::-1], fill=core)
    return _to_tensor(pil)


def _rand(generator: torch.Generator, low: float, high: float) -> float:
    return low + float(torch.rand(1, generator=generator)) * (high - low)


def _has_room(
    centers: list[list[float]], x: float, y: float, min_gap: float
) -> bool:
    """Whether ``(x, y)`` is at least ``min_gap`` from every centre."""
    return all(
        math.hypot(x - other_x, y - other_y) >= min_gap
        for other_x, other_y in centers
    )


def sheet_spot_centers(arrangement: str) -> list[tuple[float, float]]:
    """The printed 3-spot centers in sheet space (spot radii,
    origin at the spots' centroid, y screen-down) — mirrors the
    app's ``TargetFace.sheetSpotCentersCm`` and its reading order:
    top→middle→bottom for the vertical column, apex→base left→base
    right for the triangle."""
    spacing = _SHEET_SPACING_RADII
    if arrangement == "vertical":
        return [(0.0, spacing * (i - 1)) for i in range(3)]
    if arrangement == "triangular":
        height = spacing * math.sqrt(3) / 2
        return [
            (0.0, -2 * height / 3),  # apex
            (-spacing / 2, height / 3),  # base left
            (spacing / 2, height / 3),  # base right
        ]
    raise ValueError(f"unknown spot arrangement: {arrangement!r}")


def paint_sheet(
    spot_size: int,
    arrangement: str,
    paper_margin_radii: float = 0.4,
) -> tuple[torch.Tensor, torch.Tensor]:
    """A printed 3-spot sheet: white paper, three 5-zone spots —
    paint_face's rule at ``zones=5`` (gold to 0.4, red to 0.8, blue
    to the rim) — at the printed 2.1-radii spacing. Returns the
    (3, H, W) image and the spot centers in pixels (3, 2, reading
    order); each spot's rim radius is ``(spot_size − 1) / 2`` px,
    paint_face's convention.

    The rings are painted AT the analytic centers (no paste
    rounding), so pixels and keypoint labels derived from the same
    centers agree exactly."""
    centers = sheet_spot_centers(arrangement)
    rim = (spot_size - 1) / 2
    max_x = max(abs(x) for x, _ in centers) + 1.0 + paper_margin_radii
    max_y = max(abs(y) for _, y in centers) + 1.0 + paper_margin_radii
    width = int(math.ceil(2 * max_x * rim)) + 1
    height = int(math.ceil(2 * max_y * rim)) + 1
    image = torch.zeros(3, height, width)
    image[:, :] = torch.tensor(_PAPER_COLOR).float().reshape(3, 1, 1) / 255
    ys, xs = torch.meshgrid(
        torch.arange(height, dtype=torch.float32),
        torch.arange(width, dtype=torch.float32),
        indexing="ij",
    )
    centers_px = torch.tensor(
        [
            [(width - 1) / 2 + x * rim, (height - 1) / 2 + y * rim]
            for x, y in centers
        ]
    )
    for cx, cy in centers_px.tolist():
        dist = torch.sqrt((xs - cx) ** 2 + (ys - cy) ** 2)
        for zone in range(4, -1, -1):  # rim → center, paint_face's rule
            mask = dist <= (zone + 1) / 5 * rim
            image[:, mask] = (
                torch.tensor(_ZONE_COLORS[zone]).float().reshape(3, 1) / 255
            )
    return image, centers_px


class ArrowSynthetic(Dataset):
    """Task A examples: rectified faces, holes at true scale,
    negative damage, camera model, impulse noise.

    ``hole_diameter_px`` defaults to the 40 cm face's scale at
    ``size`` (9.3 mm shaft) — the recognition contract's 8–13 px
    band is covered by varying ``size`` or the override.

    The hardened mix (2026-12-21, the real-photo eval's diagnosed
    gaps — all shares are per-image/per-hole probabilities):

    - ``spot_share``: 5-zone spot faces (paint_face at ``zones=5``,
      the sheet's paper beyond the rim) with holes at the 20 cm
      spot's scale (~24 px at 512 — the real 3-spot rectification
      scale). The default 0.5 mirrors the real photo mix.
    - ``tear_share``: wide-tear negatives (``paint_tear``) — long
      high-contrast gashes, a share of them crossing the rim.
    - ``linebreaker_share``: holes straddling ring boundaries —
      the center lands on a k/zones radius (the rim included), so
      the ring line's contrast crosses the hole.

    Impulse noise: a fixed ``impulse_share`` for every image, or
    ``impulse_share_range`` for a per-image share drawn from the
    range (the robustness regime — training must span clean to
    worst-case, so the model learns salt specks are not holes
    without forgetting clean faces).
    """

    def __init__(
        self,
        length: int,
        size: int = 512,
        hole_diameter_px: float | None = None,
        holes_range: tuple[int, int] = (2, 8),
        crease_share: float = 0.3,
        spot_share: float = 0.5,
        tear_share: float = 0.25,
        linebreaker_share: float = 0.25,
        spot_hole_diameter_px: float | None = None,
        impulse_share: float = 0.0,
        impulse_share_range: tuple[float, float] | None = None,
        seed: int = 0,
    ):
        if impulse_share_range is not None:
            lo, hi = impulse_share_range
            if not 0.0 <= lo <= hi <= 1.0:
                raise ValueError(
                    "impulse_share_range must be within [0, 1], got "
                    f"{impulse_share_range!r}"
                )
        for share_name, share in (
            ("spot_share", spot_share),
            ("tear_share", tear_share),
            ("linebreaker_share", linebreaker_share),
        ):
            if not 0.0 <= share <= 1.0:
                raise ValueError(
                    f"{share_name} must be within [0, 1], got {share!r}"
                )
        self.length = length
        self.size = size
        self.hole_diameter_px = (
            hole_diameter_px
            if hole_diameter_px is not None
            else size * _SHAFT_MM / _FACE_40_CM
        )
        self.spot_hole_diameter_px = (
            spot_hole_diameter_px
            if spot_hole_diameter_px is not None
            else size * _SHAFT_MM / _SPOT_20_CM
        )
        self.holes_range = holes_range
        self.crease_share = crease_share
        self.spot_share = spot_share
        self.tear_share = tear_share
        self.linebreaker_share = linebreaker_share
        self.impulse_share = impulse_share
        self.impulse_share_range = impulse_share_range
        self.seed = seed

    def __len__(self) -> int:
        return self.length

    def __getitem__(self, index: int) -> tuple[torch.Tensor, torch.Tensor]:
        generator = torch.Generator().manual_seed(self.seed * 100003 + index)
        is_spot = float(torch.rand(1, generator=generator)) < self.spot_share
        zones = 5 if is_spot else 10
        if is_spot:
            image = paint_face(self.size, zones=5, outside=_PAPER_COLOR)
            diameter = self.spot_hole_diameter_px
        else:
            image = paint_face(self.size)
            diameter = self.hole_diameter_px
        hole_radius = diameter / 2
        count = int(
            torch.randint(
                self.holes_range[0],
                self.holes_range[1] + 1,
                (1,),
                generator=generator,
            )
        )
        # The tear goes down BEFORE the holes: arrows land in torn
        # paper too, and the labels must stay visible on top of it.
        if float(torch.rand(1, generator=generator)) < self.tear_share:
            image = paint_tear(image, generator)
        center = (self.size - 1) / 2
        margin = diameter
        centers = []
        min_gap = 3.0 * diameter
        attempts = 0
        while len(centers) < count:
            attempts += 1
            if attempts > count * 1000 + 1000:
                raise RuntimeError(
                    f"could not place {count} holes {min_gap:.1f}px apart"
                )
            if float(torch.rand(1, generator=generator)) < self.linebreaker_share:
                # A linebreaker: the hole straddles a ring boundary
                # at k/zones of the face radius — the rim included,
                # clamped onto the face so the label stays renderable.
                ring = (
                    int(
                        torch.randint(
                            1, zones + 1, (1,), generator=generator
                        )
                    )
                    / zones
                    * center
                )
                ring += _rand(generator, -0.3, 0.3) * hole_radius
                ring = min(max(ring, 0.5 * hole_radius), center)
                angle = _rand(generator, 0.0, 2 * math.pi)
                x = center + math.cos(angle) * ring
                y = center + math.sin(angle) * ring
            else:
                x = _rand(generator, margin, self.size - margin)
                y = _rand(generator, margin, self.size - margin)
                # Holes live on the paper (line-cutter grace at the
                # rim), never fully off the face.
                if math.hypot(x - center, y - center) > 0.93 * center:
                    continue
            if not _has_room(centers, x, y, min_gap):
                continue
            centers.append([x, y])
        centers_px = torch.tensor(centers)
        image = punch_holes(image, centers_px, hole_radius, zones=zones)
        if float(torch.rand(1, generator=generator)) < self.crease_share:
            image = paint_crease(image, generator)
        image = camera_round_trip(image)
        # The share is drawn LAST, from the image's own generator, so
        # adding a range leaves the hole/crease stream untouched.
        share = self.impulse_share
        if self.impulse_share_range is not None:
            share = _rand(generator, *self.impulse_share_range)
        if share > 0:
            image = salt_and_pepper(image.unsqueeze(0), share, generator).squeeze(0)
        return image, centers_px


def recognition_resolution_px(
    diameter_cm: int,
    *,
    min_hole_diameter_px: int = 8,
    low: int = 512,
    high: int = 1600,
) -> int:
    """Mirrors the app's ``recognitionResolution`` for a face.

    The app rectifies at this native resolution, then the learned engine
    downscales to its fixed input. Keeping the two steps separate is what
    lets :class:`ArrowScaleSynthetic` reproduce the deployed hole scale.
    """
    face_diameter_mm = diameter_cm * 10
    return round(
        max(low, min(high, min_hole_diameter_px * face_diameter_mm / _SHAFT_MM))
    )


class ArrowScaleSynthetic(Dataset):
    """Task A examples spanning the app's deployed face-size range.

    Unlike :class:`ArrowSynthetic`, which paints directly at the model's
    input size, this generator paints at ``recognition_resolution_px`` for
    the selected physical face and then downsamples to ``output_size`` —
    exactly the app's rectify-then-resize path. A 122 cm face's 8 px hole
    therefore becomes ~3.9 px at a 512 input, while a 40 cm face stays at
    ~11.9 px and a 20 cm spot at ~23.8 px.

    Returns ``(image, centers_px, provenance)`` where provenance names the
    physical face (``synthetic-40cm`` and so on) so evaluation can report
    per-face metrics and convert pixels to millimetres.
    """

    def __init__(
        self,
        length: int,
        output_size: int = 512,
        faces: tuple[str, ...] = ("40", "60", "80", "122", "spot20"),
        holes_range: tuple[int, int] = (2, 8),
        crease_share: float = 0.3,
        tear_share: float = 0.25,
        linebreaker_share: float = 0.25,
        impulse_share_range: tuple[float, float] | None = (0.0, 0.1),
        seed: int = 0,
        hole_crops: list[HoleCrop] | None = None,
        hole_crop_tolerance: float = 0.25,
        hole_crop_min_strength: float = 0.0,
        arrows_share: float = 0.0,
    ):
        if not faces:
            raise ValueError("at least one face is required")
        if not 0.0 <= arrows_share <= 1.0:
            raise ValueError(f"arrows_share must be within [0, 1], got {arrows_share!r}")
        unknown = set(faces) - {"40", "60", "80", "122", "spot20"}
        if unknown:
            raise ValueError(f"unknown face labels: {sorted(unknown)}")
        for share_name, share in (
            ("crease_share", crease_share),
            ("tear_share", tear_share),
            ("linebreaker_share", linebreaker_share),
        ):
            if not 0.0 <= share <= 1.0:
                raise ValueError(f"{share_name} must be within [0, 1], got {share!r}")
        if impulse_share_range is not None:
            lo, hi = impulse_share_range
            if not 0.0 <= lo <= hi <= 1.0:
                raise ValueError(
                    f"impulse_share_range must be within [0, 1], got "
                    f"{impulse_share_range!r}"
                )
        self.length = length
        self.output_size = output_size
        self.faces = faces
        self.holes_range = holes_range
        self.crease_share = crease_share
        self.tear_share = tear_share
        self.linebreaker_share = linebreaker_share
        self.impulse_share_range = impulse_share_range
        self.seed = seed
        self.hole_crops = hole_crops
        self.hole_crop_tolerance = hole_crop_tolerance
        self.hole_crop_min_strength = hole_crop_min_strength
        self.arrows_share = arrows_share

    def __len__(self) -> int:
        return self.length

    def _real_holes(
        self,
        image: torch.Tensor,
        centers_px: torch.Tensor,
        hole_diameter: float,
        generator: torch.Generator,
    ) -> tuple[torch.Tensor, torch.Tensor]:
        """Real hole crops instead of discs, optionally with arrows
        standing in the face (the label is then the entry point, and
        holes an arrow covers lose theirs)."""
        image, kept = paste_holes(
            image,
            centers_px,
            self.hole_crops,
            hole_diameter,
            generator,
            tolerance=self.hole_crop_tolerance,
            min_strength=self.hole_crop_min_strength,
        )
        if len(kept) and float(torch.rand(1, generator=generator)) < self.arrows_share:
            count = int(torch.randint(1, min(6, len(kept)) + 1, (1,), generator=generator))
            order = torch.randperm(len(kept), generator=generator)
            image, rest, kept_entries = paint_arrows(
                image, kept[order[:count]], kept[order[count:]], hole_diameter, generator
            )
            kept = torch.cat([kept_entries, rest])
        return image, kept

    def __getitem__(self, index: int) -> tuple[torch.Tensor, torch.Tensor, str]:
        generator = torch.Generator().manual_seed(self.seed * 100003 + index)
        face = self.faces[
            int(torch.randint(len(self.faces), (1,), generator=generator))
        ]
        is_spot = face == "spot20"
        diameter_cm = 20 if is_spot else int(face)
        zones = 5 if is_spot else 10
        native = (
            self.output_size
            if is_spot
            else recognition_resolution_px(diameter_cm)
        )
        native = max(native, 64)
        if is_spot:
            image = paint_face(native, zones=5, outside=_PAPER_COLOR)
        else:
            image = paint_face(native)
        hole_diameter = native * _SHAFT_MM / (diameter_cm * 10)
        hole_radius = hole_diameter / 2

        count = int(
            torch.randint(
                self.holes_range[0],
                self.holes_range[1] + 1,
                (1,),
                generator=generator,
            )
        )
        if float(torch.rand(1, generator=generator)) < self.tear_share:
            image = paint_tear(image, generator)
        center = (native - 1) / 2
        margin = hole_diameter
        centers = []
        min_gap = 3.0 * hole_diameter
        attempts = 0
        while len(centers) < count:
            attempts += 1
            if attempts > count * 1000 + 1000:
                raise RuntimeError(
                    f"could not place {count} holes {min_gap:.1f}px apart"
                )
            if float(torch.rand(1, generator=generator)) < self.linebreaker_share:
                ring = (
                    int(
                        torch.randint(
                            1, zones + 1, (1,), generator=generator
                        )
                    )
                    / zones
                    * center
                )
                ring += _rand(generator, -0.3, 0.3) * hole_radius
                ring = min(max(ring, 0.5 * hole_radius), center)
                angle = _rand(generator, 0.0, 2 * math.pi)
                x = center + math.cos(angle) * ring
                y = center + math.sin(angle) * ring
            else:
                x = _rand(generator, margin, native - margin)
                y = _rand(generator, margin, native - margin)
                if math.hypot(x - center, y - center) > 0.93 * center:
                    continue
            if not _has_room(centers, x, y, min_gap):
                continue
            centers.append([x, y])
        centers_px = torch.tensor(centers)
        if self.hole_crops:
            image, centers_px = self._real_holes(
                image, centers_px, hole_diameter, generator
            )
        else:
            image = punch_holes(image, centers_px, hole_radius, zones=zones)
        if float(torch.rand(1, generator=generator)) < self.crease_share:
            image = paint_crease(image, generator)
        image = camera_round_trip(image)

        if native != self.output_size:
            resized = _to_pil(image).resize(
                (self.output_size, self.output_size),
                Image.Resampling.BILINEAR,
            )
            image = _to_tensor(resized)
            centers_px = centers_px * (
                (self.output_size - 1) / (native - 1)
            )

        if self.impulse_share_range is not None:
            share = _rand(generator, *self.impulse_share_range)
            if share > 0:
                image = salt_and_pepper(
                    image.unsqueeze(0), share, generator
                ).squeeze(0)
        label = "spot20cm" if is_spot else f"{diameter_cm}cm"
        return image, centers_px, f"synthetic-{label}"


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


def warped_rim_extremes(
    h: torch.Tensor,
    center: tuple[float, float],
    radius: float,
) -> torch.Tensor:
    """The photo-frame extremes of a rim circle under a homography.

    The rim is the circle of ``radius`` about ``center`` in source
    pixel coordinates; ``h`` maps source to photo pixels — the same
    map the pixels went through. Returns (4, 2) photo pixel
    coordinates ordered top, right, bottom, left: the topmost,
    rightmost, bottommost and leftmost points of the warped rim,
    i.e. the edge midpoints of its bounding box — the manual-tap and
    zone-seed convention, so the label names only structure
    observable in the photo.

    Exact from the warp: the circle's image is a conic, and each
    extreme is its tangent point with a horizontal or vertical
    tangent line. The implicit conic plus a tangent-condition line
    reduce to a quadratic (solved in closed form, float64). Raises
    ValueError when the warp's vanishing line cuts the rim (the
    conic is not an ellipse) — no photo-frame extremes exist there,
    and over RimSynthetic's warp ranges the margin is orders of
    magnitude wide (a keystone of 0.4 is where the horizon first
    comes into reach).
    """
    if radius <= 0:
        raise ValueError(f"radius must be positive, got {radius!r}")
    cx, cy = center
    # The circle's point-conic matrix in source coordinates:
    # X^T C0 X = 0 for X = (x, y, 1)^T.
    c0 = torch.tensor(
        [
            [1.0, 0.0, -cx],
            [0.0, 1.0, -cy],
            [-cx, -cy, cx * cx + cy * cy - radius * radius],
        ],
        dtype=torch.float64,
    )
    # Pushed to photo coordinates: C = h^{-T} C0 h^{-1}.
    inverse = torch.linalg.inv(h.double())
    conic = inverse.T @ c0 @ inverse
    # Standard form x^T-conic: A x² + B xy + C y² + D x + E y + F = 0.
    a, c = float(conic[0, 0]), float(conic[1, 1])
    b = float(2 * conic[0, 1])
    d, e = float(2 * conic[0, 2]), float(2 * conic[1, 2])
    f0 = float(conic[2, 2])
    if b * b - 4 * a * c >= 0:
        raise ValueError(
            "the warp bends the rim past a horizon (the image conic "
            "is not an ellipse); photo-frame extremes do not exist"
        )
    lead = 4 * a * c - b * b  # > 0 exactly when the conic is an ellipse

    def _roots(mid: float, const: float) -> tuple[float, float]:
        """The two roots of lead·t² + mid·t + const = 0, low first."""
        disc = mid * mid - 4 * lead * const
        if disc < 0:
            raise ValueError(
                "no real tangent points for the warped rim "
                "(degenerate conic); photo-frame extremes do not exist"
            )
        root = math.sqrt(disc)
        return (-mid - root) / (2 * lead), (-mid + root) / (2 * lead)

    # Vertical tangents (the leftmost/rightmost points): the conic
    # and its y-partial Bx + 2Cy + E = 0 together give
    # lead·x² + (4CD − 2BE)x + (4CF − E²) = 0.
    x_low, x_high = _roots(4 * c * d - 2 * b * e, 4 * c * f0 - e * e)
    left = (x_low, -(b * x_low + e) / (2 * c))
    right = (x_high, -(b * x_high + e) / (2 * c))
    # Horizontal tangents (the topmost/bottommost points): the conic
    # and its x-partial 2Ax + By + D = 0 together give
    # lead·y² + (4AE − 2BD)y + (4AF − D²) = 0.
    y_low, y_high = _roots(4 * a * e - 2 * b * d, 4 * a * f0 - d * d)
    top = (-(b * y_low + d) / (2 * a), y_low)
    bottom = (-(b * y_high + d) / (2 * a), y_high)
    return torch.tensor(
        [top, right, bottom, left], dtype=torch.float32
    )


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
    rotation/scale/keystone warp, exact rim-keypoint labels in the
    photo-frame convention.

    The labels are the warped rim's photo-frame extremes — the
    topmost/rightmost/bottommost/leftmost points of the warped rim
    (`warped_rim_extremes`), exact from the same homography the
    pixels went through, including under keystone where no
    bbox-derived label could be. This is the manual-tap and
    zone-seed convention: a painted face is rotationally symmetric,
    so its face-frame orientation is not observable in the photo —
    labels that track it teach rotation hallucination, not rim
    finding (the step-1 transfer test's zero-shot failure).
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
        # Labels: the warped rim's photo-frame extremes, the manual
        # -tap convention (rationale on _scene_and_warp).
        scene, h, face_size = self._scene_and_warp(index)
        center = (face_size - 1) / 2
        keypoints = warped_rim_extremes(h, (center, center), center) / (
            self.canvas - 1
        )
        return scene, keypoints

    def _scene_and_warp(
        self, index: int
    ) -> tuple[torch.Tensor, torch.Tensor, int]:
        """The rendered scene, the exact face→photo homography its
        pixels went through, and the face's pixel size — the shared
        construction behind every label convention (RimSynthetic's
        photo-frame extremes, RingPointsSynthetic's ray points).
        Deterministic per index: the same index in the
        same-configured dataset or subclass yields the identical
        scene and warp."""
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

        return scene, h, face_size


def _conic_ray_points(
    h: torch.Tensor,
    face_center: tuple[float, float],
    radius: float,
    count: int,
    anchor_deg: float = -90.0,
) -> torch.Tensor:
    """[count] points on the warped ring's image, at equal photo
    angles around the image conic's center from [anchor_deg] —
    #183's label convention.

    The most photo-observable ring sampling there is: the conic
    center and equal ray angles are image structure (unlike
    canonical phases, which a rotationally symmetric face does not
    show), every point is exactly on the ring (a ray from an
    ellipse's center meets it once in each direction), and at zero
    rotation and keystone the anchor-up set coincides with the
    top/right/bottom/left extremes — the convention degenerates to
    the production one in the frontal case. Closed form: along a
    ray from the center the conic equation reduces to
    t²·(dᵀAd) + q(center) = 0, so t = sqrt(−q(c)/(dᵀAd)). The
    algebra runs in float64 (photo-scale conics are ill-conditioned
    in float32); the return is float32 pixels, the label convention
    of the other datasets. Raises ValueError when the warped ring
    is not an ellipse (the vanishing line crosses it).
    """
    double_h = h.double()
    cx, cy = face_center
    circle = torch.tensor(
        [
            [1.0, 0.0, -cx],
            [0.0, 1.0, -cy],
            [-cx, -cy, cx * cx + cy * cy - radius * radius],
        ],
        dtype=torch.float64,
    )
    inverse = torch.linalg.inv(double_h)
    conic = inverse.T @ circle @ inverse
    block, linear = conic[:2, :2], conic[:2, 2]
    center = torch.linalg.solve(block, -linear)
    homogeneous = torch.cat([center, torch.ones(1, dtype=torch.float64)])
    at_center = float(homogeneous @ conic @ homogeneous)
    if at_center >= 0:
        raise ValueError(
            "the warped ring is not an ellipse; no ray points exist"
        )
    angles = math.radians(anchor_deg) + torch.linspace(
        0.0, 2 * math.pi, count + 1, dtype=torch.float64
    )[:-1]
    directions = torch.stack([angles.cos(), angles.sin()], dim=1)
    quadratic = (directions @ block * directions).sum(dim=1)
    distances = torch.sqrt(-at_center / quadratic)
    points = center + distances[:, None] * directions
    return points.to(torch.float32)


class RingPointsSynthetic(RimSynthetic):
    """Task B examples for the M-point ring convention (#183):
    the same scenes as [RimSynthetic] (identical index → identical
    scene and warp), labeled with [points_per_ring] ray points on
    the rim AND on an inner ring — the ≥6-per-ring sampling the
    geometry gate measured as the ambiguity threshold for the
    incidence solver, where 4-per-ring admits spurious branches.

    Labels: (2, points_per_ring, 2) floats in [0, 1] — ring 0 is
    the rim, ring 1 the inner ring at [inner_radius] of the face
    radius (the appearance profile's ranked candidate, 0.8 =
    the 10-zone black/white boundary by default). The exact
    face→photo homography rides along as the ground truth the
    through-solver evaluation needs. Channel k of each ring is the
    point at anchor + 2πk/M photo angle — a photo-observable
    target, so per-channel correspondence supervision is
    well-posed (no rotation hallucination), and the decoded set
    feeds the incidence solver directly.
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
        points_per_ring: int = 8,
        inner_radius: float = 0.8,
    ):
        super().__init__(
            length,
            canvas=canvas,
            face_size_range=face_size_range,
            rotation_deg=rotation_deg,
            keystone=keystone,
            impulse_share=impulse_share,
            seed=seed,
        )
        self.points_per_ring = points_per_ring
        self.inner_radius = inner_radius

    def __len__(self) -> int:
        return self.length

    def __getitem__(
        self, index: int
    ) -> tuple[torch.Tensor, torch.Tensor, torch.Tensor]:
        scene, h, face_size = self._scene_and_warp(index)
        center = (face_size - 1) / 2
        points = torch.stack(
            [
                _conic_ray_points(
                    h, (center, center), center * radius, self.points_per_ring
                )
                for radius in (1.0, self.inner_radius)
            ]
        ) / (self.canvas - 1)
        # The ground-truth homography, normalized to the unit-rim
        # convention the geometry library speaks: face space with
        # the rim at radius 1.0 (so the inner ring sits at
        # [inner_radius]). _scene_and_warp's h maps face *pixels*
        # (rim at `center` px); compose with the unit→pixel map.
        unit_from_pixels = torch.tensor(
            [
                [center, 0.0, center],
                [0.0, center, center],
                [0.0, 0.0, 1.0],
            ],
            dtype=torch.float32,
        )
        return scene, points, h @ unit_from_pixels


def _punch_sheet_holes(
    image: torch.Tensor,
    centers_px: torch.Tensor,
    rim_px: float,
    hole_radius_px: float,
    generator: torch.Generator,
) -> None:
    """0–2 arrow holes per spot, ON the spot and clear of the rim —
    realism only, the labels are the rims. 5-zone spots have no
    black zone, so holes are always the dark value."""
    height, width = image.shape[-2:]
    ys, xs = torch.meshgrid(
        torch.arange(height, dtype=torch.float32),
        torch.arange(width, dtype=torch.float32),
        indexing="ij",
    )
    dark = torch.tensor(_HOLE_DARK).float().reshape(3, 1) / 255
    for cx, cy in centers_px.tolist():
        count = int(torch.randint(0, 3, (1,), generator=generator))
        for _ in range(count):
            angle = _rand(generator, 0.0, 2 * math.pi)
            distance = _rand(generator, 0.1, 0.75) * rim_px
            x = cx + math.cos(angle) * distance
            y = cy + math.sin(angle) * distance
            mask = (xs - x) ** 2 + (ys - y) ** 2 <= hole_radius_px**2
            if mask.any():
                image[:, mask] = dark


class SheetSynthetic(Dataset):
    """Task B sheet scenes: a printed 3-spot sheet — three 5-zone
    spots on white paper at the printed 2.1-radii spacing, vertical
    column and apex-up triangle — embedded in a smooth random
    background under the same random rotation/scale/keystone warp
    and camera model the single-face scenes get (#64).

    The sheet is ONE detection instance with THREE keypoint sets:
    labels are (3, 4, 2) floats in [0, 1] — each spot's four
    photo-frame rim extremes (top, right, bottom, left; spots in
    the printed reading order), the topmost/rightmost/bottommost/
    leftmost points of the warped rim, exact from the same
    homography the pixels went through (`warped_rim_extremes` per
    spot — the manual-tap and zone-seed convention, the structure
    a photo actually shows; a painted spot is rotationally
    symmetric, so canonical points would name unobservable
    structure). Fixed-size labels, so the default collate stacks
    them and no renderer sentinels are needed.
    """

    def __init__(
        self,
        length: int,
        canvas: int = 512,
        spot_size_range: tuple[int, int] = (80, 160),
        rotation_deg: float = 20.0,
        keystone: float = 0.15,
        paper_margin_radii: float = 0.4,
        arrangements: tuple[str, ...] = ("vertical", "triangular"),
        impulse_share: float = 0.0,
        seed: int = 0,
    ):
        if not arrangements:
            raise ValueError("at least one spot arrangement is required")
        for arrangement in arrangements:
            sheet_spot_centers(arrangement)  # validates the names
        self.length = length
        self.canvas = canvas
        self.spot_size_range = spot_size_range
        self.rotation_deg = rotation_deg
        self.keystone = keystone
        self.paper_margin_radii = paper_margin_radii
        self.arrangements = arrangements
        self.impulse_share = impulse_share
        self.seed = seed

    def __len__(self) -> int:
        return self.length

    def __getitem__(self, index: int) -> tuple[torch.Tensor, torch.Tensor]:
        generator = torch.Generator().manual_seed(self.seed * 100003 + index)
        arrangement = self.arrangements[
            int(
                torch.randint(
                    0, len(self.arrangements), (1,), generator=generator
                )
            )
        ]
        spot_size = int(
            torch.randint(
                self.spot_size_range[0],
                self.spot_size_range[1] + 1,
                (1,),
                generator=generator,
            )
        )
        sheet, centers_px = paint_sheet(
            spot_size, arrangement, self.paper_margin_radii
        )
        height, width = sheet.shape[-2:]
        rim_px = (spot_size - 1) / 2
        _punch_sheet_holes(
            sheet,
            centers_px,
            rim_px,
            # 9.3 mm shaft against the 20 cm printed spot.
            spot_size * _SHAFT_MM / _SPOT_20_CM / 2,
            generator,
        )

        # Destination quad: the sheet rectangle's corners placed and
        # warped exactly like the single face's square, then fitted
        # to the canvas. Half-extents in the src's pixel convention
        # (W−1, not W) so the no-warp map is a pure similarity — a
        # square's W/(W−1) rounding is isotropic, a rectangle's
        # is not.
        cx = _rand(generator, self.canvas * 0.3, self.canvas * 0.7)
        cy = _rand(generator, self.canvas * 0.3, self.canvas * 0.7)
        half_w, half_h = (width - 1) / 2, (height - 1) / 2
        angle = math.radians(
            _rand(generator, -self.rotation_deg, self.rotation_deg)
        )
        cos, sin = math.cos(angle), math.sin(angle)
        dst = []
        for dx, dy in [
            (-half_w, -half_h),
            (half_w, -half_h),
            (half_w, half_h),
            (-half_w, half_h),
        ]:
            jx = _rand(generator, -self.keystone, self.keystone) * width
            jy = _rand(generator, -self.keystone, self.keystone) * height
            dst.append(
                [cx + cos * dx - sin * dy + jx, cy + sin * dx + cos * dy + jy]
            )
        src = torch.tensor(
            [
                [0.0, 0.0],
                [float(width - 1), 0.0],
                [float(width - 1), float(height - 1)],
                [0.0, float(height - 1)],
            ]
        )
        dst = _fit_quad(torch.tensor(dst), self.canvas)
        h = _homography_from_pairs(src, dst)

        # Warp: the sheet where the inverse mapping lands inside it;
        # the random background shows elsewhere — the single-face
        # path, with per-axis normalization for the rectangle.
        background = _random_background(self.canvas, generator)
        grid_y, grid_x = torch.meshgrid(
            torch.arange(self.canvas, dtype=torch.float32),
            torch.arange(self.canvas, dtype=torch.float32),
            indexing="ij",
        )
        pixels = torch.stack(
            [grid_x.reshape(-1), grid_y.reshape(-1)], dim=1
        )
        source = _apply_h(torch.linalg.inv(h), pixels)
        inside = (
            (source[:, 0] >= 0)
            & (source[:, 0] <= width - 1)
            & (source[:, 1] >= 0)
            & (source[:, 1] <= height - 1)
        )
        # grid_sample takes normalized coordinates (align_corners
        # keeps the pixel-center convention the labels use).
        norm = source.clone()
        norm[:, 0] = 2 * source[:, 0] / (width - 1) - 1
        norm[:, 1] = 2 * source[:, 1] / (height - 1) - 1
        warped = F.grid_sample(
            sheet.unsqueeze(0),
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

        # Labels: each spot's warped rim's photo-frame extremes —
        # the same convention as the manual taps, the zone-seed
        # boxes and RimSynthetic, exact from the same homography
        # the pixels went through (including under keystone, where
        # no bbox-derived label could be). One instance, three
        # keypoint sets.
        keypoints = (
            torch.stack(
                [
                    warped_rim_extremes(h, (cx, cy), rim_px)
                    for cx, cy in centers_px.tolist()
                ]
            )
            / (self.canvas - 1)
        )
        return scene, keypoints
