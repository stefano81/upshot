"""Are the false positives real, unlabelled holes?

Runs one fine-tuned checkpoint over the reviewed eval faces with the
shipped decode, 5 mm duplicate suppression and 12 px greedy matching, then
writes contact sheets of unmatched predictions (FP), matched ones (TP) and
missed labels (FN) as raw crops, so each can be judged by eye.

Usage (from training/):
  uv run python -m experiments.task_a_fp_audit
"""

from __future__ import annotations

import argparse
import json
import random
from pathlib import Path

import numpy as np
import torch
from PIL import Image, ImageDraw

from data.annotated_dataset import AnnotatedRectifiedDataset
from experiments.task_a_comparison import decode_peaks
from experiments.task_a_real_finetune import (
    load_model,
    metric_args,
    nms_radius,
    suppress_duplicates,
)
from experiments.task_a_tta_ensemble import FLOOR, INCOMPLETE_ID
from tools.photo_disjoint import assert_disjoint

REPO = Path(__file__).resolve().parents[2]
DEBUG = REPO / "debug_out"
DEFAULT_MODEL = DEBUG / "task-a-real-paste" / "base-seed1" / "model.pt"
DEFAULT_BASES = DEBUG / "annotation" / "bases"
DEFAULT_PACK = DEBUG / "annotation" / "eval-a4-photo-disjoint" / "manifest.json"
DEFAULT_OUT = DEBUG / "task-a-fp-audit"
CROP = 48
ZOOM = 3
COLUMNS = 8
ROWS = 5


def greedy_match(preds: list[tuple], truth: np.ndarray, tolerance: float):
    """One-to-one greedy matching by ascending distance."""
    pairs = sorted(
        (float(np.hypot(p[0] - t[0], p[1] - t[1])), i, j)
        for i, p in enumerate(preds)
        for j, t in enumerate(truth)
    )
    used_p: set[int] = set()
    used_t: set[int] = set()
    for dist, i, j in pairs:
        if dist > tolerance:
            break
        if i in used_p or j in used_t:
            continue
        used_p.add(i)
        used_t.add(j)
    return used_p, used_t


def crop_tile(image: Image.Image, x: float, y: float, ring: bool) -> Image.Image:
    half = CROP // 2
    padded = Image.new("RGB", (image.width + CROP, image.height + CROP))
    padded.paste(image, (half, half))
    box = (round(x), round(y), round(x) + CROP, round(y) + CROP)
    tile = padded.crop(box).resize((CROP * ZOOM, CROP * ZOOM), Image.LANCZOS)
    if ring:
        # Ring leaves the centre pixels unobscured.
        draw = ImageDraw.Draw(tile)
        c = CROP * ZOOM / 2
        r = 15 * ZOOM
        draw.ellipse((c - r, c - r, c + r, c + r), outline=(255, 0, 255))
    return tile


def write_sheets(tiles: list[tuple[Image.Image, str]], out: Path, name: str):
    size = CROP * ZOOM
    per = COLUMNS * ROWS
    for sheet, start in enumerate(range(0, len(tiles), per)):
        canvas = Image.new("RGB", (COLUMNS * size, ROWS * size), (30, 30, 30))
        draw = ImageDraw.Draw(canvas)
        for k, (tile, label) in enumerate(tiles[start : start + per]):
            cx, cy = (k % COLUMNS) * size, (k // COLUMNS) * size
            canvas.paste(tile, (cx, cy))
            draw.rectangle((cx, cy, cx + 24, cy + 11), fill=(0, 0, 0))
            draw.text((cx + 1, cy), label, fill=(255, 255, 0))
        canvas.save(out / f"{name}-{sheet:02d}.jpg", quality=90)


def write_overlays(images: dict[str, Image.Image], records: list[dict], out: Path):
    """Full-face overlays: TP green, FP red, FN (missed label) yellow."""
    out.mkdir(parents=True, exist_ok=True)
    colours = {"tp": (0, 255, 0), "fp": (255, 0, 0), "fn": (255, 255, 0)}
    for key, image in images.items():
        canvas = image.copy()
        draw = ImageDraw.Draw(canvas)
        for r in records:
            if r["face"] != key:
                continue
            x, y = r["x"], r["y"]
            draw.ellipse((x - 7, y - 7, x + 7, y + 7), outline=colours[r["kind"]])
        canvas.save(out / f"{key}.png")
        image.save(out / f"{key}-raw.png")


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--model", type=Path, default=DEFAULT_MODEL)
    parser.add_argument("--pack", type=Path, default=DEFAULT_PACK)
    parser.add_argument("--bases", type=Path, default=DEFAULT_BASES)
    parser.add_argument(
        "--allow-shared-photos",
        action="store_true",
        help="score on a pack that shares original photos with the bases",
    )
    parser.add_argument("--out", type=Path, default=DEFAULT_OUT)
    parser.add_argument("--threshold", type=float, default=0.25)
    parser.add_argument("--sample", type=int, default=120)
    parser.add_argument("--seed", type=int, default=0)
    args = parser.parse_args()
    if not args.allow_shared_photos:
        assert_disjoint(args.bases / "manifest.json", args.pack)
    args.out.mkdir(parents=True, exist_ok=True)

    torch.set_num_threads(4)
    model = load_model(args.model, torch.device("cpu")).eval()
    dataset = AnnotatedRectifiedDataset(args.pack, status="ok", inside_face=False)
    tolerance = metric_args().match_px

    records: list[dict] = []
    images: dict[str, Image.Image] = {}
    for index, (item, _) in enumerate(dataset.samples):
        if item["id"] == INCOMPLETE_ID:
            continue
        image, centers, provenance = dataset[index]
        with torch.no_grad():
            heat, offset = model(image.unsqueeze(0))
        above = [
            p
            for p in decode_peaks(heat[0, 0], offset[0], FLOOR)
            if p[2] > args.threshold
        ]
        preds = suppress_duplicates(above, nms_radius(provenance))
        truth = centers.detach().float().cpu().reshape(-1, 2).numpy()
        truth = truth[(truth[:, 0] >= 0) & (truth[:, 1] >= 0)]
        used_p, used_t = greedy_match(preds, truth, tolerance)
        key = str(item["id"])
        array = (image.clamp(0, 1).permute(1, 2, 0).numpy() * 255).astype("uint8")
        images[key] = Image.fromarray(array)
        for i, p in enumerate(preds):
            near = (
                min(np.hypot(p[0] - t[0], p[1] - t[1]) for t in truth)
                if len(truth)
                else None
            )
            records.append(
                {
                    "kind": "tp" if i in used_p else "fp",
                    "face": key,
                    "provenance": provenance,
                    "x": p[0],
                    "y": p[1],
                    "conf": p[2],
                    "nearest_label_px": None if near is None else float(near),
                }
            )
        for j, t in enumerate(truth):
            if j not in used_t:
                records.append(
                    {
                        "kind": "fn",
                        "face": key,
                        "provenance": provenance,
                        "x": float(t[0]),
                        "y": float(t[1]),
                        "conf": 0.0,
                        "nearest_label_px": None,
                    }
                )

    (args.out / "records.json").write_text(json.dumps(records))
    write_overlays(images, records, args.out / "overlays")
    counts = {k: sum(r["kind"] == k for r in records) for k in ("tp", "fp", "fn")}
    print("counts", counts)

    fps = [r for r in records if r["kind"] == "fp"]
    near = [r["nearest_label_px"] for r in fps if r["nearest_label_px"] is not None]
    for lo, hi in ((12, 18), (18, 30), (30, 60), (60, 1e9)):
        n = sum(lo <= d < hi for d in near)
        print(f"FP with nearest label {lo}-{hi} px: {n}")
    conf = np.array([r["conf"] for r in fps])
    for lo, hi in ((0.25, 0.35), (0.35, 0.5), (0.5, 1.01)):
        print(f"FP conf {lo}-{hi}: {int(((conf >= lo) & (conf < hi)).sum())}")

    rng = random.Random(args.seed)
    for kind in ("fp", "tp", "fn"):
        pool = [r for r in records if r["kind"] == kind]
        picked = rng.sample(pool, min(args.sample, len(pool)))
        tiles = [
            (
                crop_tile(images[r["face"]], r["x"], r["y"], ring=True),
                f"{n}",
            )
            for n, r in enumerate(picked)
        ]
        write_sheets(tiles, args.out, kind)
        (args.out / f"{kind}-picked.json").write_text(json.dumps(picked))


if __name__ == "__main__":
    main()
