"""The zone-nest seed adapter: the v2 pool's nested zone boxes in,
task-B rim examples out — the bootstrap's second pseudo-label
source after the external circle labels.

Privacy contract: like the external pool, the v2 COCO lives
OUTSIDE this repo and is never committed — this module takes its
root path (or the ``UPSHOT_ZONE_COCO`` environment variable, read
by the ``__main__`` metrics and the env-gated test) and encodes
nothing about any specific pool.

The v2 pool annotates each photo with a nest of axis-aligned zone
boxes — category names ``'1'`` (innermost color-ring boundary)
through ``'5'`` (the rim) — plus ``'0'`` arrow boxes; anything
else the export carries (an unused ``'arrow'`` category, stray
``'6'`` boxes) is ignored. A 10-zone single's color-ring
boundaries sit at 0.2/0.4/0.6/0.8/1.0 of the face radius, so a
full nest's box sizes scale ~1:2:3:4:5. Every image is a
Roboflow-augmented variant whose annotations are correct for its
own pixels, so unlike the external pool there is no source dedup
— each image is its own example.

A record is USABLE as a rim seed when the nest is complete enough
(>= 4 zone boxes), straight-on (all zone centers within 8 px of
each other — under perspective the nested rings' centers drift
apart, so agreement bounds the tilt) and sanely proportioned
(outermost/innermost size in 3..7, monotone in the zone index).
The rim labels are the outermost box's edge midpoints: for a
straight-on circular target those ARE the rim extremes. The
outermost box's aspect is the residual-foreshortening flag —
recorded, not gated (see ``ZoneRecord.aspect``).

Task B (``ZoneSeedRim``): one example per usable record — the
photo letterboxed exactly like the external adapter's (same
``letterbox``, so the two pools mix without a coordinate seam),
the four rim keypoints in normalized letterbox coordinates like
``RimExternal``'s labels, provenance ``"zones"`` — plus a TYPE
CHECK: each zone's measured size fraction must approximate its
10-zone table entry within a tolerance, dropping nests that are
not 10-zone singles (e.g. a rimless 1:2:3:4 nest) or are sloppily
boxed, with every drop counted by reason.
"""

from __future__ import annotations

import json
import math
from dataclasses import dataclass
from pathlib import Path

import torch
from torch.utils.data import Dataset

from data.external import letterbox
from data.synthetic import load_image

# Zone category names, innermost ring first; '5' is the rim.
ZONE_NAMES = ("1", "2", "3", "4", "5")
ARROW_NAME = "0"
# The 10-zone table: each color-ring boundary's diameter as a
# fraction of the rim's ('5' IS the rim, so its entry is 1).
RING_FRACTIONS = {"1": 0.2, "2": 0.4, "3": 0.6, "4": 0.8, "5": 1.0}
# Usability gates: at least MIN_ZONES zone boxes, every pair of
# zone centers within CENTER_TOLERANCE_PX, outermost/innermost
# size within RATIO_RANGE and sizes monotone in the zone index.
MIN_ZONES = 4
CENTER_TOLERANCE_PX = 8.0
RATIO_RANGE = (3.0, 7.0)
# Type check: each zone's size fraction must sit within this of
# its table entry (the measured pool sits inside ~0.017 at p99;
# wrong-type nests miss by 0.1+).
FRACTION_TOLERANCE = 0.05

_ZONE_INDEX = {name: index for index, name in enumerate(ZONE_NAMES)}


def _center(box: tuple[float, float, float, float]) -> tuple[float, float]:
    return (box[0] + box[2] / 2, box[1] + box[3] / 2)


def _size(box: tuple[float, float, float, float]) -> float:
    """The box's mean side — its "diameter". Fractions are ratios,
    so any consistent measure works; the mean absorbs mild aspect
    the way a single side would not."""
    return (box[2] + box[3]) / 2


@dataclass
class ZoneRecord:
    """One photo and its zone nest plus arrows, as annotated."""

    path: Path
    split: str
    width: int
    height: int
    # (name, box) per zone, box = (x, y, w, h) in photo pixels; the
    # names are ZONE_NAMES entries. Kept as a list — a duplicated
    # name (two targets) must fail the gates, not silently
    # overwrite.
    zones: list[tuple[str, tuple[float, float, float, float]]]
    # Arrow boxes ('0'), (x, y, w, h) in photo pixels.
    arrows: list[tuple[float, float, float, float]]

    @property
    def nest(self) -> list[tuple[float, float, float, float]]:
        """The zone boxes sorted by size, innermost first."""
        return sorted((box for _, box in self.zones), key=_size)

    @property
    def outermost(self) -> tuple[float, float, float, float]:
        """The rim box — the biggest zone box."""
        return self.nest[-1]

    @property
    def center(self) -> tuple[float, float]:
        """The nesting center: the outermost box's center, so the
        center and the rim keypoints share one annotation's
        geometry (the gates guarantee the nest agrees within
        8 px)."""
        return _center(self.outermost)

    @property
    def aspect(self) -> float:
        """The outermost box's max/min side — the residual
        foreshortening left in the seed (1.0 = a straight-on
        circular rim; strong tilt or shear reads ~2)."""
        box = self.outermost
        return max(box[2], box[3]) / min(box[2], box[3])


def drop_reason(record: ZoneRecord) -> str | None:
    """The first usability gate a record fails, or None when it is
    usable: 'few-zones', 'centers' or 'ratios'."""
    if len(record.zones) < MIN_ZONES:
        return "few-zones"
    centers = [_center(box) for _, box in record.zones]
    for i in range(len(centers)):
        for j in range(i + 1, len(centers)):
            distance = math.hypot(
                centers[i][0] - centers[j][0], centers[i][1] - centers[j][1]
            )
            if distance > CENTER_TOLERANCE_PX:
                return "centers"
    sizes = [_size(box) for _, box in record.zones]
    if not RATIO_RANGE[0] <= max(sizes) / min(sizes) <= RATIO_RANGE[1]:
        return "ratios"
    by_index = sorted(record.zones, key=lambda nb: _ZONE_INDEX[nb[0]])
    if any(
        _size(by_index[i][1]) >= _size(by_index[i + 1][1])
        for i in range(len(by_index) - 1)
    ):
        return "ratios"
    return None


def type_error(record: ZoneRecord) -> float:
    """The worst deviation of the measured ring fractions from the
    10-zone table — the type check's distance. The comparison is
    per ring NAME, so a missing rim inflates the remaining
    fractions and the nest fails on its own outermost ring."""
    outer = _size(record.outermost)
    return max(
        abs(_size(box) / outer - RING_FRACTIONS[name])
        for name, box in record.zones
    )


def load_zone_images(root: str | Path) -> list[ZoneRecord]:
    """Parses the train/valid/test splits; per image collects the
    zone nest ('1'..'5') and the arrow boxes ('0')."""
    root = Path(root)
    records: list[ZoneRecord] = []
    for split in ("train", "valid", "test"):
        json_path = root / split / "_annotations.coco.json"
        if not json_path.exists():
            continue
        coco = json.loads(json_path.read_text())
        names = {c["id"]: c["name"] for c in coco["categories"]}
        by_image: dict[int, list[dict]] = {}
        for ann in coco["annotations"]:
            by_image.setdefault(ann["image_id"], []).append(ann)
        for image in coco["images"]:
            zones: list[tuple[str, tuple[float, float, float, float]]] = []
            arrows: list[tuple[float, float, float, float]] = []
            for ann in by_image.get(image["id"], []):
                name = names[ann["category_id"]]
                box = tuple(float(value) for value in ann["bbox"])
                if name in ZONE_NAMES:
                    zones.append((name, box))
                elif name == ARROW_NAME:
                    arrows.append(box)
            records.append(
                ZoneRecord(
                    path=root / split / image["file_name"],
                    split=split,
                    width=int(image["width"]),
                    height=int(image["height"]),
                    zones=zones,
                    arrows=arrows,
                )
            )
    return records


def rim_midpoints(
    box: tuple[float, float, float, float],
) -> list[tuple[float, float]]:
    """A box's edge midpoints in rim-label order: top, right,
    bottom, left."""
    x, y, w, h = box
    return [
        (x + w / 2, y),  # top
        (x + w, y + h / 2),  # right
        (x + w / 2, y + h),  # bottom
        (x, y + h / 2),  # left
    ]


def cross_residuals(
    points: list[tuple[float, float]] | tuple[tuple[float, float], ...],
) -> tuple[float, float]:
    """The four rim points' cross self-check, given in top/right/
    bottom/left order: (the worst |cosine| between adjacent arms,
    the worst length gap between opposite arms), arms measured
    from the points' mean. Both are zero for a box's edge
    midpoints — a scrambled or dragged label reads nonzero — and
    both survive the letterbox (uniform scale + translation). The
    adjacent arms are legitimately w/2 vs h/2 long on a real box:
    that ratio is the foreshortening signal ``ZoneRecord.aspect``
    records, not a residual."""
    top, right, bottom, left = points
    cx = (top[0] + right[0] + bottom[0] + left[0]) / 4
    cy = (top[1] + right[1] + bottom[1] + left[1]) / 4
    arms = [
        (point[0] - cx, point[1] - cy)
        for point in (top, right, bottom, left)
    ]
    cosines = []
    for i in range(4):
        ax, ay = arms[i]
        bx, by = arms[(i + 1) % 4]
        cosines.append(
            abs(ax * bx + ay * by)
            / (math.hypot(ax, ay) * math.hypot(bx, by))
        )
    gaps = [
        abs(
            math.hypot(*arms[i]) - math.hypot(*arms[(i + 2) % 4])
        )
        for i in range(2)
    ]
    return max(cosines), max(gaps)


class ZoneSeedRim(Dataset):
    """Task-B examples from the zone nests: letterboxed photos, the
    outermost zone box's edge midpoints as rim keypoints,
    provenance ``"zones"``. ``skipped_by_reason`` surfaces every
    drop (the usability gates plus the type check); the tuple
    shape matches ``RimExternal``, so ``collate_rim`` applies."""

    def __init__(self, root: str | Path, size: int = 512):
        self.size = size
        self.records: list[ZoneRecord] = []
        self.skipped_by_reason: dict[str, int] = {}
        for record in load_zone_images(root):
            reason = drop_reason(record)
            if reason is None and type_error(record) > FRACTION_TOLERANCE:
                reason = "type"
            if reason is not None:
                self.skipped_by_reason[reason] = (
                    self.skipped_by_reason.get(reason, 0) + 1
                )
                continue
            self.records.append(record)

    def __len__(self) -> int:
        return len(self.records)

    @property
    def skipped(self) -> int:
        return sum(self.skipped_by_reason.values())

    def __getitem__(
        self, index: int
    ) -> tuple[torch.Tensor, torch.Tensor, str]:
        record = self.records[index]
        image = load_image(record.path)
        boxed, scale, pad_x, pad_y = letterbox(image, self.size)
        midpoints = rim_midpoints(record.outermost)
        # RimExternal's mapping, verbatim: photo pixels forward
        # through the letterbox, normalized by size − 1.
        keypoints = torch.tensor(
            [
                [
                    (px * scale + pad_x) / (self.size - 1),
                    (py * scale + pad_y) / (self.size - 1),
                ]
                for px, py in midpoints
            ]
        )
        return boxed, keypoints, "zones"


if __name__ == "__main__":
    import os
    import sys

    root = sys.argv[1] if len(sys.argv) > 1 else os.environ.get(
        "UPSHOT_ZONE_COCO"
    )
    if not root:
        sys.exit(
            "usage: python -m data.zone_seed PATH | UPSHOT_ZONE_COCO"
        )
    dataset = ZoneSeedRim(root)
    print(f"images: {len(dataset) + dataset.skipped}")
    print(f"usable task-B examples: {len(dataset)}")
    for reason, count in sorted(dataset.skipped_by_reason.items()):
        print(f"  dropped/{reason}: {count}")
    aspects = sorted(record.aspect for record in dataset.records)
    if aspects:
        def pct(share: float) -> float:
            return aspects[min(int(len(aspects) * share), len(aspects) - 1)]

        print(
            "outermost-box aspect (residual foreshortening): "
            f"min {aspects[0]:.3f} p50 {pct(0.5):.3f} p90 {pct(0.9):.3f} "
            f"max {aspects[-1]:.3f}"
        )
        print(
            f"  within 1.05: {sum(a <= 1.05 for a in aspects)} of "
            f"{len(aspects)}"
        )
    residuals = [
        cross_residuals(rim_midpoints(record.outermost))
        for record in dataset.records
    ]
    if residuals:
        print(
            "midpoint cross self-check: max adjacent-arm |cos| "
            f"{max(r[0] for r in residuals):.2e}, max opposite-arm gap "
            f"{max(r[1] for r in residuals):.2e} px"
        )
