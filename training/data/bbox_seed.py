"""The target-bbox seed adapter: COCO pools that annotate each
photo with target boxes in, task-B rim examples out — photo-frame
pseudo-labels at box accuracy, deduplicated to scenes.

Privacy contract: like the other pools, the data lives OUTSIDE this
repo and is never committed — this module takes its root path (or
the ``UPSHOT_BBOX_COCO`` environment variable, read by the
``__main__`` metrics and the env-gated test) and encodes nothing
about any specific pool beyond the category name it is told to
read.

A record is usable when exactly one target box is annotated and the
box is non-degenerate; multi-target, zero-target and degenerate-box
photos are dropped and counted by reason. The rim labels are the
box's edge midpoints — the same photo-frame convention as the zone
seed's outermost box and the manual taps, so the pools mix without
a coordinate or semantics seam. Sources are deduplicated by stem
(the Roboflow ``.rf.<hash>`` suffix stripped, first occurrence
wins): augmented variants are flips of one scene, and scenes are
what transfer — the step-1 finding. ``BboxRecord.stem`` carries the
dedup key so training splits can group by it leak-free.

Task B (``BboxSeedRim``): one example per usable record — the photo
letterboxed exactly like the other adapters (the same
``letterbox``), the four rim keypoints in normalized letterbox
coordinates like ``ZoneSeedRim``'s labels, provenance ``"bbox"`` —
plus ``BboxRecord.aspect`` as the residual-foreshortening flag,
recorded for mix reporting, never gated on.
"""

from __future__ import annotations

import json
from dataclasses import dataclass
from pathlib import Path

import torch
from torch.utils.data import Dataset

from data.external import _source_name, letterbox
from data.synthetic import load_image
from data.zone_seed import rim_midpoints

# The splits a Roboflow-style COCO export carries, in walk order —
# first occurrence wins the stem.
_SPLITS = ("train", "valid", "test")


@dataclass
class BboxRecord:
    """One deduplicated source image and its single target box."""

    path: Path
    split: str
    # The dedup key — the export suffix stripped from the file name.
    stem: str
    # The target box (x, y, w, h) in photo pixels, and the photo size.
    box: tuple[float, float, float, float]
    width: int
    height: int

    @property
    def aspect(self) -> float:
        """The box's max/min side — residual foreshortening (1.0 = a
        straight-on circular rim; strong tilt or shear reads ~2)."""
        return max(self.box[2], self.box[3]) / min(self.box[2], self.box[3])


def load_target_boxes(
    root: str | Path, category: str = "target", dedup: bool = True
) -> tuple[list[BboxRecord], dict[str, int]]:
    """Parses the train/valid/test splits; keeps single-``category``
    images with a non-degenerate box. With ``dedup`` (the default),
    augmented variants collapse to one record per source stem (first
    occurrence wins); ``dedup=False`` keeps every variant for
    training. Returns the records in walk order and the drop
    histogram keyed by 'zero-target', 'multi-target', 'degenerate'
    and 'duplicate-stem'."""
    root = Path(root)
    records: list[BboxRecord] = []
    dropped: dict[str, int] = {}
    seen: set[str] = set()
    for split in _SPLITS:
        json_path = root / split / "_annotations.coco.json"
        if not json_path.exists():
            continue
        coco = json.loads(json_path.read_text())
        id_to_name = {c["id"]: c["name"] for c in coco["categories"]}
        try:
            target_id = next(
                i for i, n in id_to_name.items() if n == category
            )
        except StopIteration:
            raise StopIteration(
                f"no category named {category!r} in {json_path} "
                f"(found {sorted(id_to_name.values())})"
            ) from None
        by_image: dict[int, list[dict]] = {}
        for ann in coco["annotations"]:
            by_image.setdefault(ann["image_id"], []).append(ann)
        for image in coco["images"]:
            stem = _source_name(image["file_name"])
            if dedup:
                if stem in seen:
                    dropped["duplicate-stem"] = (
                        dropped.get("duplicate-stem", 0) + 1
                    )
                    continue
                seen.add(stem)
            boxes = [
                ann["bbox"]
                for ann in by_image.get(image["id"], [])
                if ann["category_id"] == target_id
            ]
            if len(boxes) == 0:
                dropped["zero-target"] = dropped.get("zero-target", 0) + 1
                continue
            if len(boxes) > 1:
                dropped["multi-target"] = dropped.get("multi-target", 0) + 1
                continue
            box = tuple(float(value) for value in boxes[0])
            if min(box[2], box[3]) <= 0:
                dropped["degenerate"] = dropped.get("degenerate", 0) + 1
                continue
            records.append(
                BboxRecord(
                    path=root / split / image["file_name"],
                    split=split,
                    stem=stem,
                    box=box,  # type: ignore[arg-type]
                    width=int(image["width"]),
                    height=int(image["height"]),
                )
            )
    return records, dropped


class BboxSeedRim(Dataset):
    """Task-B examples from single-target bbox annotations: the
    letterboxed photo, the target box's edge midpoints as rim
    keypoints, provenance ``"bbox"``. The tuple shape matches
    ``ZoneSeedRim`` and ``RimExternal``, so ``collate_rim`` applies;
    ``dropped_by_reason`` surfaces every drop. ``dedup=False`` keeps
    every augmented variant for training; the default collapses them
    to one record per source scene."""

    def __init__(
        self,
        root: str | Path,
        size: int = 512,
        category: str = "target",
        dedup: bool = True,
    ):
        self.size = size
        self.records, self.dropped_by_reason = load_target_boxes(
            root, category, dedup=dedup
        )

    def __len__(self) -> int:
        return len(self.records)

    @property
    def dropped(self) -> int:
        return sum(self.dropped_by_reason.values())

    def __getitem__(
        self, index: int
    ) -> tuple[torch.Tensor, torch.Tensor, str]:
        record = self.records[index]
        image = load_image(record.path)
        boxed, scale, pad_x, pad_y = letterbox(image, self.size)
        midpoints = rim_midpoints(record.box)
        # ZoneSeedRim's mapping, verbatim: photo pixels forward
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
        return boxed, keypoints, "bbox"


if __name__ == "__main__":
    import os
    import sys

    root = sys.argv[1] if len(sys.argv) > 1 else os.environ.get(
        "UPSHOT_BBOX_COCO"
    )
    if not root:
        sys.exit(
            "usage: python -m data.bbox_seed PATH | UPSHOT_BBOX_COCO"
        )
    dataset = BboxSeedRim(root)
    images = len(dataset) + dataset.dropped
    print(f"images: {images}")
    print(f"usable task-B examples (scenes): {len(dataset)}")
    for reason, count in sorted(dataset.dropped_by_reason.items()):
        print(f"  dropped/{reason}: {count}")
    print(
        "note: duplicate-stem counts every non-first variant; the "
        "other reasons count a stem's first occurrence only"
    )
    aspects = sorted(record.aspect for record in dataset.records)
    if aspects:
        def pct(share: float) -> float:
            return aspects[min(int(len(aspects) * share), len(aspects) - 1)]

        near = sum(a <= 1.05 for a in aspects)
        print(
            "target-box aspect (residual foreshortening): "
            f"min {aspects[0]:.3f} p10 {pct(0.1):.3f} p50 {pct(0.5):.3f} "
            f"p90 {pct(0.9):.3f} max {aspects[-1]:.3f}"
        )
        print(
            f"  near-square (<= 1.05): {near} of {len(aspects)} "
            f"({near / len(aspects):.1%})"
        )
