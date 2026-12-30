"""Export the learned ring-edge net to LiteRT with fixed square shapes.

The artifact takes the letterboxed photo as NHWC float32
``[1, S, S, 3]`` (RGB bytes / 255, the ``- 0.5`` centring is inside)
and returns sigmoid probabilities as NHWC ``[1, S/2, S/2, 5]``: one
soft edge map per printed boundary, radii 0.2, 0.4, 0.6, 0.8, 1.0.
Two sizes are exported: 640 for the photo pass and 384 for the pass
over the rectified face.

Letterbox convention (the Dart side must reproduce it): scale so the
long side equals S (PIL bilinear), put the resized image at the
top-left, fill the right and bottom by replicating the last row and
column.

Usage (from training/):
  uv run python -m experiments.task_b_ring_edge_export export
  uv run python -m experiments.task_b_ring_edge_export golden
"""

from __future__ import annotations

import argparse
import hashlib
import json
from importlib import metadata
from pathlib import Path

import numpy as np
import torch
from PIL import Image
from torch import nn

import litert_torch
from experiments.task_b_ring_edge_head import RADII, load_net

REPO = Path(__file__).resolve().parents[2]
OUT = REPO / "debug_out" / "task-b-ring-edge-export"
PHOTOS = REPO / "debug_photos" / "archery-target-fita-60cm"
SIZES = (640, 384)
GOLDEN_PHOTOS = (116, 441, 475, 12, 165, 476)


class Exported(nn.Module):
    """RGB / 255 in, probabilities out."""

    def __init__(self, net: nn.Module) -> None:
        super().__init__()
        self.net = net

    def forward(self, x: torch.Tensor) -> torch.Tensor:
        return torch.sigmoid(self.net(x - 0.5))


def letterbox(arr: np.ndarray, size: int) -> tuple[np.ndarray, float]:
    """Square ``size`` canvas, image top-left, edge-replicated padding."""
    height, width = arr.shape[:2]
    scale = size / max(height, width)
    new_w, new_h = max(1, round(width * scale)), max(1, round(height * scale))
    image = Image.fromarray(arr).resize((new_w, new_h), Image.Resampling.BILINEAR)
    canvas = np.pad(
        np.asarray(image),
        ((0, size - new_h), (0, size - new_w), (0, 0)),
        mode="edge",
    )
    return canvas, scale


def photo_paths(count: int) -> list[Path]:
    paths = sorted(PHOTOS.glob("*.jpeg"), key=lambda p: int(p.stem))
    step = max(1, len(paths) // count)
    return paths[::step][:count]


def export() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    net, _ = load_net(torch.device("cpu"))
    net.eval()
    exported = Exported(net).eval()
    wrapped = litert_torch.to_channel_last_io(exported, args=[0], outputs=[0])
    report: dict[str, object] = {}
    for size in SIZES:
        sample = torch.zeros(1, size, size, 3)
        edge = litert_torch.convert(wrapped, (sample,))
        path = OUT / f"ring_edge_{size}.litert"
        edge.export(str(path))
        reloaded = litert_torch.Model.load(str(path))
        random_dev, photo_dev, photo_mean = 0.0, 0.0, []
        generator = torch.Generator().manual_seed(7)
        with torch.no_grad():
            for _ in range(4):
                pixels = torch.rand(1, size, size, 3, generator=generator)
                expected = exported(pixels.permute(0, 3, 1, 2)).permute(0, 2, 3, 1)
                actual = torch.from_numpy(np.asarray(reloaded(pixels)))
                random_dev = max(random_dev, float((actual - expected).abs().max()))
            for photo in photo_paths(20):
                canvas, _ = letterbox(
                    np.asarray(Image.open(photo).convert("RGB")), size
                )
                pixels = torch.from_numpy(canvas.astype(np.float32) / 255)[None]
                expected = exported(pixels.permute(0, 3, 1, 2)).permute(0, 2, 3, 1)
                actual = torch.from_numpy(np.asarray(reloaded(pixels)))
                diff = (actual - expected).abs()
                photo_dev = max(photo_dev, float(diff.max()))
                photo_mean.append(float(diff.mean()))
        report[str(size)] = {
            "artifact": path.name,
            "bytes": path.stat().st_size,
            "sha256": hashlib.sha256(path.read_bytes()).hexdigest(),
            "output_shape": list(actual.shape),
            "random_max_abs_dev": random_dev,
            "photo_max_abs_dev": photo_dev,
            "photo_mean_abs_dev": float(np.mean(photo_mean)),
        }
        print(size, json.dumps(report[str(size)]))
    report["radii"] = list(RADII)
    report["torch"] = torch.__version__
    report["litert_torch"] = metadata.version("litert-torch")
    (OUT / "export.json").write_text(json.dumps(report, indent=2) + "\n")


def golden() -> None:
    folder = OUT / "golden"
    folder.mkdir(parents=True, exist_ok=True)
    net, _ = load_net(torch.device("cpu"))
    exported = Exported(net).eval()
    for number in GOLDEN_PHOTOS:
        arr = np.asarray(Image.open(PHOTOS / f"{number}.jpeg").convert("RGB"))
        canvas, scale = letterbox(arr, 640)
        with torch.no_grad():
            pixels = torch.from_numpy(canvas.astype(np.float32) / 255)[None]
            prob = exported(pixels.permute(0, 3, 1, 2))[0].permute(1, 2, 0).numpy()
        np.save(folder / f"{number}_input.npy", canvas)
        np.save(folder / f"{number}_prob.npy", prob.astype(np.float32))
        (folder / f"{number}.json").write_text(
            json.dumps(
                {"source_size": [arr.shape[1], arr.shape[0]], "scale": scale},
                indent=2,
            )
        )
        print(number, canvas.shape, prob.shape)
    (folder / "README.md").write_text(
        "Golden files for the Dart port of the ring-edge net.\n\n"
        "- `N_input.npy`: uint8 640x640x3 letterboxed photo. Convention: scale so\n"
        "  the long side is 640 (PIL bilinear), image at the top-left, right and\n"
        "  bottom padded by replicating the last column and row.\n"
        "- `N_prob.npy`: float32 320x320x5 probabilities from the PyTorch module\n"
        "  (radii 0.2, 0.4, 0.6, 0.8, 1.0). Network input is rgb/255 (the net\n"
        "  subtracts 0.5 itself).\n"
        "- `N.json`: source size and the scale used.\n"
    )


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("command", choices=("export", "golden"))
    args = parser.parse_args()
    {"export": export, "golden": golden}[args.command]()


if __name__ == "__main__":
    main()
