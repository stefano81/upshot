"""Build the real hole-crop library and render a contact sheet.

Crops come only from the training bases (never the eval pack), so a
model trained on this data stays source-disjoint from the eval faces.

Usage (from training/):
  uv run python -m experiments.task_a_hole_paste_preview
"""

from __future__ import annotations

import argparse
from pathlib import Path

import torch
from PIL import Image, ImageDraw

from data.hole_paste import build_crop_library
from data.synthetic import ArrowScaleSynthetic, _to_pil

REPO = Path(__file__).resolve().parents[2]
DEFAULT_BASES = REPO / "debug_out" / "annotation" / "bases"
DEFAULT_OUT = REPO / "debug_out" / "task-a-hole-paste"


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--bases", type=Path, default=DEFAULT_BASES)
    parser.add_argument("--out", type=Path, default=DEFAULT_OUT)
    parser.add_argument("--arrows", type=float, default=0.5)
    parser.add_argument("--seed", type=int, default=3)
    parser.add_argument("--min-strength", type=float, default=0.5)
    args = parser.parse_args()

    manifests = sorted(args.bases.glob("dart-pack-*/manifest.json"))
    crops = build_crop_library(manifests)
    luminance = torch.tensor([c.background for c in crops])
    print(
        f"{len(crops)} crops from {len({c.source for c in crops})} sources; "
        f"paper luminance min/median/max "
        f"{luminance.min():.2f}/{luminance.median():.2f}/{luminance.max():.2f}"
    )
    args.out.mkdir(parents=True, exist_ok=True)
    torch.save(crops, args.out / "crops.pt")

    dataset = ArrowScaleSynthetic(
        8,
        faces=("40", "spot20"),
        holes_range=(4, 12),
        seed=args.seed,
        hole_crops=crops,
        hole_crop_tolerance=0.25,
        hole_crop_min_strength=args.min_strength,
        arrows_share=args.arrows,
    )
    sheet = Image.new("RGB", (4 * 384, 2 * 384))
    for index in range(len(dataset)):
        image, centers, _ = dataset[index]
        pil = _to_pil(image)
        draw = ImageDraw.Draw(pil)
        for x, y in centers.tolist():
            draw.ellipse((x - 12, y - 12, x + 12, y + 12), outline=(0, 255, 0))
        sheet.paste(pil.resize((384, 384)), ((index % 4) * 384, (index // 4) * 384))
    sheet.save(args.out / "sheet.jpg", quality=88)
    print(f"wrote {args.out / 'sheet.jpg'}")


if __name__ == "__main__":
    main()
