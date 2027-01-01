"""Does pasting real hole crops make synthetic data realistic?

Fine-tunes the synthetic-trained starting checkpoint on generated data
only — no real *image* is trained on — then scores it on the reviewed
eval pack (source-disjoint from every crop's source) with the same
decode, NMS, matching and thresholds as ``task_a_tta_ensemble``.

Arms (``--arm``):

- ``start``: the starting checkpoint, no training (the floor).
- ``disc``: the control — the same amount of the existing disc-style
  synthetic data.
- ``paste``: real hole crops pasted on the synthetic faces.
- ``paste_arrows``: crops plus arrows standing in the face.

The reference ceiling is the shipped model fine-tuned on real images
(F1 0.379 at 0.25 on the 33 complete faces).

Usage (from training/):
  uv run python -m experiments.task_a_paste_finetune --arm paste
  uv run python -m experiments.task_a_paste_finetune --compare disc paste
"""

from __future__ import annotations

import argparse
import json
import shutil
from pathlib import Path

import numpy as np
import torch

from common.trainer import Trainer
from data.annotated_dataset import AnnotatedRectifiedDataset
from data.hole_paste import build_crop_library
from data.synthetic import ArrowScaleSynthetic
from experiments.task_a_comparison import (
    MaterializedDataset,
    loader_for,
    predict_at_input_size,
    scale_aware_arrow_loss,
    set_seed,
)
from experiments.task_a_real_finetune import (
    DEFAULT_CHECKPOINT,
    item_group,
    load_model,
)
from tools.photo_disjoint import assert_disjoint
from experiments.task_a_tta_ensemble import (
    FLOOR,
    INCOMPLETE_ID,
    THRESHOLDS,
    bootstrap_difference,
    group_sums,
    image_counts,
    pooled,
)

REPO = Path(__file__).resolve().parents[2]
DEBUG = REPO / "debug_out"
DEFAULT_BASES = DEBUG / "annotation" / "bases"
DEFAULT_PACK = DEBUG / "annotation" / "eval-a4-photo-disjoint" / "manifest.json"
DEFAULT_OUT = DEBUG / "task-a-paste-finetune"
REFERENCE_THRESHOLD = 0.25
ARMS = ("start", "disc", "paste", "paste_arrows")


def build_training_set(args: argparse.Namespace) -> MaterializedDataset:
    common = {
        "length": args.length,
        "faces": ("40", "spot20"),
        "holes_range": (2, 16),
        "seed": args.seed,
    }
    if args.arm == "disc":
        base = ArrowScaleSynthetic(**common)
    else:
        manifests = sorted(args.bases.glob("dart-pack-*/manifest.json"))
        crops = build_crop_library(manifests)
        if not crops:
            raise ValueError(
                f"no real hole crops under {args.bases}; the {args.arm} "
                "arm would silently become a synthetic control"
            )
        print(f"{len(crops)} crops from {len({c.source for c in crops})} sources")
        base = ArrowScaleSynthetic(
            **common,
            hole_crops=crops,
            hole_crop_min_strength=args.min_strength,
            arrows_share=0.5 if args.arm == "paste_arrows" else 0.0,
        )
    return MaterializedDataset(base, f"{args.arm}-train")


def train(args: argparse.Namespace, out: Path) -> Path:
    set_seed(args.seed)
    device = torch.device(args.device)
    loader = loader_for(
        build_training_set(args), args.batch, args.workers, shuffle=True
    )
    model = load_model(args.checkpoint, device)

    def loss_step(current, batch):
        images, centers, provenances = batch
        images = images.to(device)
        centers = centers.to(device)
        heat, offset = current(images)
        return scale_aware_arrow_loss(
            heat, offset, centers, images.shape[-1], provenances
        )

    trainer = Trainer(
        model,
        loss_step,
        lr=args.lr,
        epochs=args.epochs,
        device=args.device,
        checkpoint_dir=out,
    )
    trainer.fit(loader)
    shutil.copyfile(out / "last.pt", out / "model.pt")
    return out / "model.pt"


def score(
    model_path: Path, pack: Path, input_size: int = 512
) -> dict:
    """Per-image (tp, fp, fn) at every threshold on the complete faces.

    ``input_size=1024`` approximates the shipped full-size path: the
    rectified 512 face is bicubic-upscaled, decoded, and mapped back to
    the 512 frame before matching. The Dart 1024 harness remains the
    authority for arm selection because its cubic kernel differs.
    """
    torch.set_num_threads(4)
    model = load_model(model_path, torch.device("cpu")).eval()
    dataset = AnnotatedRectifiedDataset(pack, status="ok", inside_face=False)
    counts: dict[float, list[list[int]]] = {t: [] for t in THRESHOLDS}
    groups: list[str] = []
    for index, (item, _) in enumerate(dataset.samples):
        if item["id"] == INCOMPLETE_ID:
            continue
        image, centers, provenance = dataset[index]
        prediction = predict_at_input_size(
            model, image, input_size, threshold=FLOOR
        )
        groups.append(item_group(item))
        for threshold in THRESHOLDS:
            counts[threshold].append(
                image_counts(prediction, centers, provenance, threshold)
            )
    return {
        "counts": np.array([counts[t] for t in THRESHOLDS]),
        "groups": groups,
    }


def summarize(scored: dict) -> dict:
    sweep = {f"{t:.2f}": pooled(scored["counts"][i]) for i, t in enumerate(THRESHOLDS)}
    best = max(sweep, key=lambda key: sweep[key]["f1"])
    return {
        "at_0.25": sweep["0.25"],
        "best_threshold": float(best),
        "best": sweep[best],
        "sweep": sweep,
    }


def load_scored(directory: Path) -> dict:
    data = np.load(directory / "counts.npz", allow_pickle=False)
    return {"counts": data["counts"], "groups": list(data["groups"])}


def compare(base: Path, arm: Path, bootstrap: int) -> dict:
    first, second = load_scored(base), load_scored(arm)
    at = THRESHOLDS.index(REFERENCE_THRESHOLD)
    best_first = max(
        range(len(THRESHOLDS)), key=lambda i: pooled(first["counts"][i])["f1"]
    )
    best_second = max(
        range(len(THRESHOLDS)), key=lambda i: pooled(second["counts"][i])["f1"]
    )
    groups = first["groups"]
    return {
        "at_0.25": bootstrap_difference(
            group_sums(second["counts"][at], groups),
            group_sums(first["counts"][at], groups),
            bootstrap,
            0,
        ),
        "best_vs_best": bootstrap_difference(
            group_sums(second["counts"][best_second], groups),
            group_sums(first["counts"][best_first], groups),
            bootstrap,
            0,
        ),
    }


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--arm", choices=ARMS)
    parser.add_argument("--compare", nargs=2, metavar=("BASE", "ARM"))
    parser.add_argument("--bases", type=Path, default=DEFAULT_BASES)
    parser.add_argument("--pack", type=Path, default=DEFAULT_PACK)
    parser.add_argument("--out", type=Path, default=DEFAULT_OUT)
    parser.add_argument("--checkpoint", type=Path, default=DEFAULT_CHECKPOINT)
    parser.add_argument("--length", type=int, default=512)
    parser.add_argument("--epochs", type=int, default=12)
    parser.add_argument("--batch", type=int, default=4)
    parser.add_argument("--lr", type=float, default=5e-5)
    parser.add_argument("--min-strength", type=float, default=0.5)
    parser.add_argument("--seed", type=int, default=20261229)
    parser.add_argument(
        "--score-input-size",
        type=int,
        default=1024,
        help="artifact input side for scoring (1024 approximates the "
        "shipped full-size path; 512 is the legacy harness)",
    )
    parser.add_argument("--workers", type=int, default=0)
    parser.add_argument("--bootstrap", type=int, default=5000)
    parser.add_argument(
        "--allow-shared-photos",
        action="store_true",
        help="score on a pack that shares original photos with the bases",
    )
    parser.add_argument(
        "--device",
        default="mps" if torch.backends.mps.is_available() else "cpu",
    )
    args = parser.parse_args()

    if args.compare:
        base, arm = args.compare
        result = compare(args.out / base, args.out / arm, args.bootstrap)
        print(json.dumps(result, indent=2))
        return
    if not args.arm:
        parser.error("--arm or --compare is required")
    if not args.allow_shared_photos:
        assert_disjoint(args.bases / "manifest.json", args.pack)

    out = args.out / args.arm
    out.mkdir(parents=True, exist_ok=True)
    model_path = args.checkpoint if args.arm == "start" else train(args, out)
    scored = score(model_path, args.pack, input_size=args.score_input_size)
    np.savez(
        out / "counts.npz",
        counts=scored["counts"],
        groups=np.array(scored["groups"]),
    )
    summary = {
        **summarize(scored),
        "score_input_size": args.score_input_size,
    }
    (out / "results.json").write_text(json.dumps(summary, indent=2) + "\n")
    at, best = summary["at_0.25"], summary["best"]
    print(
        f"{args.arm}: F1 at 0.25 = {at['f1']:.3f} "
        f"(P {at['precision']:.2f} R {at['recall']:.2f}); "
        f"best {best['f1']:.3f} at {summary['best_threshold']}"
    )


if __name__ == "__main__":
    main()
