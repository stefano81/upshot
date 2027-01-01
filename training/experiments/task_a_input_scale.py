"""Does running the model on an upscaled face recover small holes?

The audit found most misses are real but tiny holes (4-6 px at 512). The
network is fully convolutional, so the rectified face can be upsampled
before inference and the peaks mapped back. No retraining.

Usage (from training/):
  uv run python -m experiments.task_a_input_scale --scales 1 1.5 2
"""

from __future__ import annotations

import argparse
import json
from pathlib import Path

import numpy as np
import torch
import torch.nn.functional as F

from data.annotated_dataset import AnnotatedRectifiedDataset
from experiments.task_a_comparison import decode_peaks
from experiments.task_a_real_finetune import load_model
from experiments.task_a_tta_ensemble import (
    FLOOR,
    INCOMPLETE_ID,
    THRESHOLDS,
    image_counts,
    pooled,
)
from tools.photo_disjoint import assert_disjoint

REPO = Path(__file__).resolve().parents[2]
DEBUG = REPO / "debug_out"
DEFAULT_MODEL = DEBUG / "task-a-real-paste" / "base-seed1" / "model.pt"
DEFAULT_BASES = DEBUG / "annotation" / "bases"
DEFAULT_PACK = DEBUG / "annotation" / "eval-a4-photo-disjoint" / "manifest.json"
DEFAULT_OUT = DEBUG / "task-a-input-scale"
DENSE = {"eval-018", "eval-041"}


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
    parser.add_argument("--scales", type=float, nargs="+", default=[1.0, 1.5, 2.0])
    parser.add_argument("--mode", choices=("bicubic", "bilinear"), default="bicubic")
    args = parser.parse_args()
    if not args.allow_shared_photos:
        assert_disjoint(args.bases / "manifest.json", args.pack)
    args.out.mkdir(parents=True, exist_ok=True)

    torch.set_num_threads(4)
    model = load_model(args.model, torch.device("cpu")).eval()
    dataset = AnnotatedRectifiedDataset(args.pack, status="ok", inside_face=False)

    ids: list[str] = []
    counts = {s: [] for s in args.scales}
    for index, (item, _) in enumerate(dataset.samples):
        if item["id"] == INCOMPLETE_ID:
            continue
        image, centers, provenance = dataset[index]
        ids.append(str(item["id"]))
        for scale in args.scales:
            x = image.unsqueeze(0)
            if scale != 1.0:
                x = F.interpolate(
                    x, scale_factor=scale, mode=args.mode, align_corners=False
                )
            with torch.no_grad():
                heat, offset = model(x)
            # decode_peaks returns coordinates in the network input frame.
            prediction = [
                (px / scale, py / scale, c)
                for px, py, c in decode_peaks(heat[0, 0], offset[0], FLOOR)
            ]
            counts[scale].append(
                [image_counts(prediction, centers, provenance, t) for t in THRESHOLDS]
            )

    dense = np.array([i in DENSE for i in ids])
    report = {}
    for scale in args.scales:
        arr = np.array(counts[scale])  # faces x thresholds x 3
        rows = {}
        for ti, t in enumerate(THRESHOLDS):
            rows[f"{t:.2f}"] = {
                "all": pooled(arr[:, ti]),
                "sparse": pooled(arr[~dense, ti]),
                "dense": pooled(arr[dense, ti]),
            }
        report[str(scale)] = rows
        best = max(rows, key=lambda k: rows[k]["all"]["f1"])
        print(f"scale {scale}:")
        for t, r in rows.items():
            print(
                f"  thr {t}  all F1 {r['all']['f1']:.3f} "
                f"(P {r['all']['precision']:.2f} R {r['all']['recall']:.2f})  "
                f"sparse F1 {r['sparse']['f1']:.3f} "
                f"(P {r['sparse']['precision']:.2f} R {r['sparse']['recall']:.2f})  "
                f"dense R {r['dense']['recall']:.2f}"
                + ("  <- best" if t == best else "")
            )
    (args.out / "report.json").write_text(json.dumps(report, indent=1))
    np.savez(
        args.out / "counts.npz",
        ids=np.array(ids),
        **{f"scale_{s}": np.array(counts[s]) for s in args.scales},
    )


if __name__ == "__main__":
    main()
