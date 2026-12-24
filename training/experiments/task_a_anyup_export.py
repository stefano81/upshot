"""Export the full AnyUp teacher graph — research artifact only.

This is the reproducible "large" half of Task A's two-artifact story:
the DINOv2-S + AnyUp + head graph that produced the synthetic result.
It converts, but it is **not** an app artifact: the first export was
353 MB with an estimated 305 GFLOPs per inference. The app uses the
~1.6 MB distilled student produced by
``experiments.task_a_distillation`` instead.

Keeping this exporter makes the teacher reproducible for future
ablations and for regenerating soft targets; it is never bundled.

Usage (from training/):
  uv run python -m experiments.task_a_anyup_export \
      --teacher-checkpoint ../debug_out/task-a-sota-medium/dino-anyup/seed-20261224/best.pt \
      --projector ../debug_out/task-a-sota-medium/features/synthetic-scale-256-64-64/dino-anyup/projector.pt \
      --out ../debug_out/task-a-anyup-full.litert
"""

from __future__ import annotations

import argparse
import hashlib
import json
from pathlib import Path

import torch
import torch.nn.functional as F
from torch import nn

from experiments.task_a_comparison import (
    DEFAULT_ANYUP,
    DINO_MODEL,
    IMAGENET_MEAN,
    IMAGENET_STD,
    FoundationHeatmapNet,
    PCAProjector,
)

REPO = Path(__file__).resolve().parents[2]


class AnyUpExportGraph(nn.Module):
    """The full teacher as one static, exportable NCHW graph."""

    def __init__(
        self,
        dino: nn.Module,
        anyup: nn.Module,
        projector: PCAProjector,
        head: FoundationHeatmapNet,
    ):
        super().__init__()
        self.dino = dino
        self.anyup = anyup
        self.head = head
        self.register_buffer("pca_mean", projector.mean)
        self.register_buffer("pca_components", projector.components)
        self.register_buffer(
            "image_mean", torch.tensor(IMAGENET_MEAN).view(1, 3, 1, 1)
        )
        self.register_buffer(
            "image_std", torch.tensor(IMAGENET_STD).view(1, 3, 1, 1)
        )
        for parameter in self.parameters():
            parameter.requires_grad_(False)

    def forward(self, x: torch.Tensor):
        guide = (x - self.image_mean) / self.image_std
        small = F.interpolate(
            x, size=(504, 504), mode="bilinear", align_corners=False
        )
        small = (small - self.image_mean) / self.image_std
        tokens = self.dino(small, return_dict=True).last_hidden_state[:, 1:, :]
        batch, _, channels = tokens.shape
        features = tokens.transpose(1, 2).reshape(batch, channels, 36, 36)
        upsampled = self.anyup(
            guide,
            features,
            output_size=(256, 256),
            q_chunk_size=128,
        )
        batch, channels, height, width = upsampled.shape
        flat = upsampled.flatten(2).transpose(1, 2)
        projected = (flat - self.pca_mean) @ self.pca_components.T
        projected = projected.transpose(1, 2).reshape(
            batch, -1, height, width
        )
        return self.head(projected)


def build_graph(
    anyup_repo: Path,
    projector_path: Path,
    head_checkpoint: Path,
    dino_model: str,
) -> AnyUpExportGraph:
    from transformers import AutoModel

    dino = AutoModel.from_pretrained(dino_model).eval()
    anyup = torch.hub.load(
        str(anyup_repo),
        "anyup",
        source="local",
        use_natten=False,
        device="cpu",
    ).eval()
    projector = PCAProjector.load(projector_path)
    head = FoundationHeatmapNet()
    state = torch.load(head_checkpoint, map_location="cpu", weights_only=True)
    head.load_state_dict(state["model"] if "model" in state else state)
    return AnyUpExportGraph(dino, anyup, projector, head.eval())


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument(
        "--teacher-checkpoint",
        type=Path,
        required=True,
        help="AnyUp head checkpoint (best.pt from task_a_comparison)",
    )
    parser.add_argument(
        "--projector",
        type=Path,
        required=True,
        help="train-fitted PCA projector for the AnyUp features",
    )
    parser.add_argument("--anyup-repo", type=Path, default=DEFAULT_ANYUP)
    parser.add_argument("--dino-model", default=DINO_MODEL)
    parser.add_argument(
        "--out",
        type=Path,
        default=REPO / "debug_out" / "task-a-anyup-full.litert",
    )
    args = parser.parse_args()

    import litert_torch

    model = build_graph(
        args.anyup_repo,
        args.projector,
        args.teacher_checkpoint,
        args.dino_model,
    ).eval()
    sample = torch.rand(1, 3, 512, 512)
    with torch.no_grad():
        model(sample)
    edge = litert_torch.convert(model, (sample,))
    args.out.parent.mkdir(parents=True, exist_ok=True)
    edge.export(str(args.out))
    digest = hashlib.sha256(args.out.read_bytes()).hexdigest()
    sidecar = {
        "model": "AnyUpExportGraph",
        "warning": (
            "research teacher only — not an app artifact; use the "
            "distilled ArrowHeatmapNet student for the app"
        ),
        "dino_model": args.dino_model,
        "teacher_checkpoint": str(args.teacher_checkpoint),
        "projector": str(args.projector),
        "artifact_bytes": args.out.stat().st_size,
        "artifact_sha256": digest,
    }
    args.out.with_suffix(".json").write_text(
        json.dumps(sidecar, indent=2) + "\n"
    )
    print(
        f"{args.out} ({sidecar['artifact_bytes']:,} bytes) — "
        "research teacher only, not for the app"
    )


if __name__ == "__main__":
    main()