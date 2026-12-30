"""Task A export: ArrowHeatmapNet checkpoints to LiteRT.

The shipping path for the learned hole detector (docs/TRAINING.md,
"Architecture decision": PyTorch → litert-torch → flutter_litert).
The artifact takes the rectified face as NHWC float32
``[1, size, size, 3]`` — RGB bytes / 255, the layout the app-side
seam (lib/recognition/learned_engine.dart, ``ArrowNetInference``)
feeds — and returns the two heads NCHW: heatmap
``[1, 1, size/2, size/2]`` (sigmoid) and offset
``[1, 2, size/2, size/2]`` (channel 0 = x, 1 = y, cell units), the
flat layouts the Dart decode consumes.

Validation: ``num_inputs`` deterministic inputs (seeded uniform
pixels — the normalized-image domain) run through BOTH the torch
model and the artifact reloaded from disk, so the round-trip covers
serialization too; the max absolute deviation per output must stay
under ``tolerance``. Float32 rounding alone measures ≈1e-7 (same
operands, reordered ops); 1e-5 default leaves headroom for op
fusion across converter builds while still catching any real
conversion bug — a layout or channel swap deviates by O(1).

Quantization note (2026-12-22): torch-side ``model.half()`` was
tried and rejected — the converter cannot legalize ``tfl.pad``
in float16 (litert-torch 0.11), so a fully-halved graph does not
convert. The size lever that keeps the float32 interface (and the
Dart seam's ``Float32List``) is post-training weight quantization
of the converted artifact — a separate toolpath, not a flag here.

Writes the artifact plus a JSON sidecar (shapes, decode parameters,
checkpoint provenance, deviations) next to it (``.json`` suffix).

Usage (from training/):
  uv run python -m arrow_engine.export [CKPT] [OUT]
      [--size 512] [--width 1.0] [--num-inputs 12] [--tolerance 1e-5]
"""

from __future__ import annotations

import hashlib
import json
from importlib import metadata
from pathlib import Path

import numpy as np
import torch

import litert_torch

from arrow_engine.model import ArrowHeatmapNet

REPO_ROOT = Path(__file__).resolve().parents[2]
DEFAULT_CHECKPOINT = REPO_ROOT / "debug_out" / "trained" / "taska2" / "best.pt"
DEFAULT_OUTPUT = REPO_ROOT / "debug_out" / "trained" / "taska2.litert"

#: The decode constants — must match the Dart port
#: (lib/recognition/learned_engine.dart) and the validated Python
#: reference decode (peak threshold strict, window includes the cell
#: itself, centers (cell + 0.5 + offset) × stride).
STRIDE = 2
PEAK_THRESHOLD = 0.5
LOCAL_MAX_WINDOW = 3


def load_checkpoint(
    path: Path, width: float = 1.0
) -> tuple[ArrowHeatmapNet, dict]:
    """Loads a trainer checkpoint (or bare state dict), eval mode."""
    state = torch.load(path, map_location="cpu", weights_only=True)
    provenance: dict = {}
    if isinstance(state, dict) and "model" in state:
        for key in ("epoch", "val_loss", "val_metric"):
            if key in state:
                provenance[key] = state[key]
        state = state["model"]
    model = ArrowHeatmapNet(width)
    model.load_state_dict(state)
    model.eval()
    return model, provenance


def export_model(model: ArrowHeatmapNet, size: int):
    """Converts to LiteRT with the app-facing layout: NHWC input,
    NCHW outputs (the library's own channel-last wrapper owns the
    input transpose, so the graph starts with a supported permute)."""
    wrapped = litert_torch.to_channel_last_io(model, args=[0])
    wrapped.eval()
    sample = torch.zeros(1, size, size, 3)
    return litert_torch.convert(wrapped, (sample,))


def validate_export(
    model: ArrowHeatmapNet,
    artifact: Path,
    size: int,
    num_inputs: int,
    seed: int,
) -> dict:
    """Torch-vs-artifact max absolute deviation per output, on
    deterministic uniform inputs (the /255 pixel domain), the
    artifact loaded back from disk."""
    grid = size // STRIDE
    reloaded = litert_torch.Model.load(str(artifact))
    generator = torch.Generator().manual_seed(seed)
    max_heat = 0.0
    max_offset = 0.0
    with torch.no_grad():
        for _ in range(num_inputs):
            pixels = torch.rand(1, size, size, 3, generator=generator)
            heat, offset = model(pixels.permute(0, 3, 1, 2))
            lite_heat, lite_offset = reloaded(pixels)
            lite_heat = np.asarray(lite_heat)
            lite_offset = np.asarray(lite_offset)
            if lite_heat.shape != (1, 1, grid, grid):
                raise RuntimeError(f"heatmap shape {lite_heat.shape}")
            if lite_offset.shape != (1, 2, grid, grid):
                raise RuntimeError(f"offset shape {lite_offset.shape}")
            max_heat = max(
                max_heat, float(np.abs(lite_heat - heat.numpy()).max())
            )
            max_offset = max(
                max_offset, float(np.abs(lite_offset - offset.numpy()).max())
            )
    return {
        "inputs": num_inputs,
        "seed": seed,
        "max_abs_dev_heatmap": max_heat,
        "max_abs_dev_offset": max_offset,
    }


def export_checkpoint(
    checkpoint: Path,
    output: Path,
    *,
    size: int = 512,
    width: float = 1.0,
    num_inputs: int = 12,
    seed: int = 7,
    tolerance: float = 1e-5,
    peak_threshold: float = PEAK_THRESHOLD,
) -> dict:
    """The full flow: load, convert, write, reload, validate, sidecar.

    Returns the sidecar dict (also written next to the artifact).
    Raises ``RuntimeError`` when a deviation exceeds ``tolerance`` —
    after the sidecar is written with ``passed: false``, so the
    failure is inspectable.
    """
    if num_inputs < 8:
        raise ValueError(
            f"validate against at least 8 inputs, got {num_inputs}"
        )
    model, provenance = load_checkpoint(checkpoint, width)
    edge = export_model(model, size)

    output.parent.mkdir(parents=True, exist_ok=True)
    edge.export(str(output))

    validation = validate_export(model, output, size, num_inputs, seed)
    validation["tolerance"] = tolerance
    validation["passed"] = (
        validation["max_abs_dev_heatmap"] <= tolerance
        and validation["max_abs_dev_offset"] <= tolerance
    )

    try:
        checkpoint_name = str(checkpoint.relative_to(REPO_ROOT))
    except ValueError:
        checkpoint_name = str(checkpoint)
    sidecar = {
        "model": "ArrowHeatmapNet",
        "task": "A — hole detection on the rectified face",
        "input": {
            "shape": [1, size, size, 3],
            "dtype": "float32",
            "layout": "nhwc",
            "domain": "rgb bytes / 255",
        },
        "outputs": {
            "heatmap": {
                "shape": [1, 1, size // STRIDE, size // STRIDE],
                "layout": "nchw",
                "flat": "row-major cells: index = row * grid + col",
                "range": "sigmoid 0..1",
            },
            "offset": {
                "shape": [1, 2, size // STRIDE, size // STRIDE],
                "layout": "nchw",
                "flat": "plane-major: x plane first, y plane second",
                "channels": "0 = x (column), 1 = y (row); cell units",
            },
        },
        "decode": {
            "stride": STRIDE,
            "peak_threshold": peak_threshold,
            "local_max_window": LOCAL_MAX_WINDOW,
            "border": "clamp",
            "plateaus": "every cell >= its window max fires",
            "center_px": "(cell + 0.5 + offset) * stride",
            "face_coords": "2 * px / (size - 1) - 1",
        },
        "provenance": {
            "checkpoint": checkpoint_name,
            **provenance,
            "params": sum(p.numel() for p in model.parameters()),
            "width": width,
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
        raise RuntimeError(
            f"export validation failed: heatmap dev "
            f"{validation['max_abs_dev_heatmap']:.3e}, offset dev "
            f"{validation['max_abs_dev_offset']:.3e} > {tolerance:.1e}"
        )
    return sidecar


def main() -> None:
    import argparse

    parser = argparse.ArgumentParser(
        description="Export an ArrowHeatmapNet checkpoint to LiteRT."
    )
    parser.add_argument(
        "checkpoint",
        nargs="?",
        type=Path,
        default=DEFAULT_CHECKPOINT,
        help=f"default: {DEFAULT_CHECKPOINT.relative_to(REPO_ROOT)}",
    )
    parser.add_argument(
        "output",
        nargs="?",
        type=Path,
        default=DEFAULT_OUTPUT,
        help=f"default: {DEFAULT_OUTPUT.relative_to(REPO_ROOT)}",
    )
    parser.add_argument("--size", type=int, default=512)
    parser.add_argument("--width", type=float, default=1.0)
    parser.add_argument(
        "--num-inputs", type=int, default=12, help="validation inputs (>= 8)"
    )
    parser.add_argument("--seed", type=int, default=7)
    parser.add_argument("--tolerance", type=float, default=1e-5)
    args = parser.parse_args()

    sidecar = export_checkpoint(
        args.checkpoint,
        args.output,
        size=args.size,
        width=args.width,
        num_inputs=args.num_inputs,
        seed=args.seed,
        tolerance=args.tolerance,
    )
    validation = sidecar["validation"]
    print(
        f"{args.output} ({sidecar['provenance']['artifact_bytes']:,} bytes) — "
        f"max dev heatmap {validation['max_abs_dev_heatmap']:.3e}, "
        f"offset {validation['max_abs_dev_offset']:.3e} "
        f"(tolerance {validation['tolerance']:.1e}, "
        f"{validation['inputs']} inputs)"
    )


if __name__ == "__main__":
    main()
