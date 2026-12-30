"""Task B export: the regression rim head to LiteRT.

The app-facing artifact takes the letterboxed photo as NHWC float32
``[1, size, size, 3]`` (RGB bytes / 255) and returns the four rim
keypoints as ``[1, 4, 2]`` normalized (x, y) pairs in photo-frame
top/right/bottom/left order. The Dart side maps them back through
the letterbox transform and builds the homography.

Usage (from training/):
  uv run python -m rim_estimator.export CKPT OUT [--size 512]
"""

from __future__ import annotations

import argparse
import hashlib
import json
from importlib import metadata
from pathlib import Path

import numpy as np
import torch

import litert_torch

from rim_estimator.coordinate_head import RimRegressionNet

REPO_ROOT = Path(__file__).resolve().parents[2]


def load_checkpoint(
    path: Path, width: float = 1.0, hidden: int = 64
) -> tuple[RimRegressionNet, dict]:
    state = torch.load(path, map_location="cpu", weights_only=True)
    provenance: dict = {}
    if isinstance(state, dict) and "model" in state:
        for key in ("epoch", "val_loss", "val_metric"):
            if key in state:
                provenance[key] = state[key]
        state = state["model"]
    model = RimRegressionNet(width=width, hidden=hidden)
    model.load_state_dict(state)
    model.eval()
    return model, provenance


def export_checkpoint(
    checkpoint: Path,
    output: Path,
    *,
    size: int = 512,
    width: float = 1.0,
    hidden: int = 64,
    num_inputs: int = 8,
    seed: int = 7,
    tolerance: float = 1e-5,
) -> dict:
    model, provenance = load_checkpoint(checkpoint, width=width, hidden=hidden)
    wrapped = litert_torch.to_channel_last_io(model, args=[0])
    wrapped.eval()
    sample = torch.zeros(1, size, size, 3)
    edge = litert_torch.convert(wrapped, (sample,))
    output.parent.mkdir(parents=True, exist_ok=True)
    edge.export(str(output))

    reloaded = litert_torch.Model.load(str(output))
    generator = torch.Generator().manual_seed(seed)
    max_dev = 0.0
    with torch.no_grad():
        for _ in range(num_inputs):
            pixels = torch.rand(1, size, size, 3, generator=generator)
            expected = model(pixels.permute(0, 3, 1, 2)).numpy()
            actual = np.asarray(reloaded(pixels))
            if actual.shape != (1, 4, 2):
                raise RuntimeError(f"keypoint shape {actual.shape}")
            max_dev = max(max_dev, float(np.abs(actual - expected).max()))
    validation = {
        "inputs": num_inputs,
        "seed": seed,
        "max_abs_dev": max_dev,
        "tolerance": tolerance,
        "passed": max_dev <= tolerance,
    }
    sidecar = {
        "model": "RimRegressionNet",
        "task": "B — single-face rim alignment",
        "input": {
            "shape": [1, size, size, 3],
            "dtype": "float32",
            "layout": "nhwc",
            "domain": "rgb bytes / 255",
        },
        "output": {
            "shape": [1, 4, 2],
            "layout": "keypoint, xy",
            "order": "top, right, bottom, left",
            "range": "normalized [0, 1] letterbox coordinates",
        },
        "provenance": {
            "checkpoint": str(checkpoint),
            **provenance,
            "params": sum(p.numel() for p in model.parameters()),
            "width": width,
            "hidden": hidden,
            "input_size": size,
            "torch": torch.__version__,
            "litert_torch": metadata.version("litert-torch"),
            "artifact_bytes": output.stat().st_size,
            "artifact_sha256": hashlib.sha256(output.read_bytes()).hexdigest(),
        },
        "validation": validation,
    }
    output.with_suffix(".json").write_text(
        json.dumps(sidecar, indent=2) + "\n"
    )
    if not validation["passed"]:
        raise RuntimeError(f"export validation failed: {validation}")
    return sidecar


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("checkpoint", type=Path)
    parser.add_argument("output", type=Path)
    parser.add_argument("--size", type=int, default=512)
    parser.add_argument("--width", type=float, default=1.0)
    parser.add_argument("--hidden", type=int, default=64)
    parser.add_argument("--num-inputs", type=int, default=8)
    parser.add_argument("--seed", type=int, default=7)
    parser.add_argument("--tolerance", type=float, default=1e-5)
    args = parser.parse_args()
    sidecar = export_checkpoint(
        args.checkpoint,
        args.output,
        size=args.size,
        width=args.width,
        hidden=args.hidden,
        num_inputs=args.num_inputs,
        seed=args.seed,
        tolerance=args.tolerance,
    )
    print(
        f"{args.output} ({sidecar['provenance']['artifact_bytes']:,} bytes) — "
        f"max dev {sidecar['validation']['max_abs_dev']:.3e}"
    )


if __name__ == "__main__":
    main()