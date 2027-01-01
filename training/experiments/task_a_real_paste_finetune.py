"""Does pasting extra real holes onto the real training faces help?

The paste-only experiment (``task_a_paste_finetune``) showed that real
hole crops on flat painted faces do not transfer. This keeps the real
backgrounds: the final-fit recipe (every reviewed base, balanced
synthetic replay, dihedral augmentation) is run twice, once as is and
once with extra holes pasted onto clean paper of each real face on
every pass. Both are scored on the eval pack with the same decode and
thresholds; the run refuses to start while the pack shares a photograph
with the bases (``tools.photo_disjoint``). Scoring defaults to the
shipped 1024 full-size input path (the Python cubic is an
approximation; arm decisions belong on the Dart 1024 harness).

Arms (``--arm``): ``base`` (the recipe, no paste), ``paste``, and
``zoom`` (random zoom of the real faces, so small and large holes both
appear at the trained size).

Usage (from training/):
  uv run python -m experiments.task_a_real_paste_finetune --arm base --seed 1
  uv run python -m experiments.task_a_real_paste_finetune --arm paste --seed 1
"""

from __future__ import annotations

import argparse
import json
import math
import shutil
from pathlib import Path

import numpy as np
import torch
from torch.utils.data import ConcatDataset, Dataset

from common.trainer import Trainer
from data.annotated_dataset import (
    AnnotatedRectifiedDataset,
    DihedralArrowDataset,
)
from data.hole_paste import (
    build_crop_library,
    is_plain_paper,
    paste_holes,
)
from data.synthetic import _SHAFT_MM, ArrowScaleSynthetic
from data.zoom_augment import ZoomedArrowDataset
from experiments.task_a_comparison import (
    MaterializedDataset,
    loader_for,
    scale_aware_arrow_loss,
    set_seed,
)
from experiments.task_a_paste_finetune import (
    DEFAULT_BASES,
    DEFAULT_PACK,
    score,
    summarize,
)
from experiments.task_a_real_finetune import DEFAULT_CHECKPOINT, load_model
from tools.photo_disjoint import assert_disjoint

REPO = Path(__file__).resolve().parents[2]
DEFAULT_OUT = REPO / "debug_out" / "task-a-real-paste"


class PastedRealDataset(Dataset):
    """Real faces with extra real holes pasted onto clean paper.

    Randomness follows a per-instance call counter, so use it with
    ``num_workers=0``. New holes keep at least three hole diameters from
    every existing label and only land where the paper around them is
    plain, so no label ends up on a ring line, shaft or old hole.
    """

    def __init__(self, base, crops, *, extra=(2, 8), min_strength=0.5, seed=0):
        self.base = base
        self.crops = crops
        self.extra = extra
        self.min_strength = min_strength
        self.seed = seed
        self.calls = 0

    def __len__(self) -> int:
        return len(self.base)

    def __getitem__(self, index: int):
        image, centers, provenance = self.base[index]
        generator = torch.Generator().manual_seed(self.seed + self.calls)
        self.calls += 1
        size = image.shape[-1]
        diameter_cm = 20 if "spot" in provenance else 40
        hole_diameter = size * _SHAFT_MM / (diameter_cm * 10)
        wanted = int(
            torch.randint(self.extra[0], self.extra[1] + 1, (1,), generator=generator)
        )
        middle = (size - 1) / 2
        existing = centers.reshape(-1, 2)
        sites: list[list[float]] = []
        for _ in range(wanted * 12):
            if len(sites) >= wanted:
                break
            radius = 0.9 * middle * math.sqrt(float(torch.rand(1, generator=generator)))
            angle = 2 * math.pi * float(torch.rand(1, generator=generator))
            x = middle + radius * math.cos(angle)
            y = middle + radius * math.sin(angle)
            taken = torch.cat([existing, torch.tensor(sites).reshape(-1, 2)])
            if len(taken):
                gap = torch.sqrt(((taken - torch.tensor([x, y])) ** 2).sum(dim=1))
                if float(gap.min()) < 3 * hole_diameter:
                    continue
            if is_plain_paper(image, x, y, hole_diameter):
                sites.append([x, y])
        if not sites:
            return image, centers, provenance
        image, kept = paste_holes(
            image.clone(),
            torch.tensor(sites),
            self.crops,
            hole_diameter,
            generator,
            min_strength=self.min_strength,
        )
        return image, torch.cat([existing, kept]), provenance


def train(args: argparse.Namespace, out: Path) -> Path:
    set_seed(args.seed)
    device = torch.device(args.device)
    real = AnnotatedRectifiedDataset(args.bases / "manifest.json")
    replay = MaterializedDataset(
        ArrowScaleSynthetic(length=args.replay_length, seed=0), "synthetic-train"
    )
    source = real
    if args.arm == "paste":
        crops = build_crop_library(sorted(args.bases.glob("dart-pack-*/manifest.json")))
        if not crops:
            raise ValueError(
                f"no real hole crops under {args.bases}; the paste arm "
                "would silently become the base arm"
            )
        print(f"{len(crops)} crops from {len({c.source for c in crops})} sources")
        source = PastedRealDataset(
            real, crops, extra=(args.extra_low, args.extra_high), seed=args.seed
        )
    if args.arm == "zoom":
        source = ZoomedArrowDataset(
            real, max_zoom=args.max_zoom, share=args.zoom_share, seed=args.seed
        )
    train_set = DihedralArrowDataset(source, seed=args.seed)
    repeats = max(1, round(len(replay) / len(train_set)))
    loader = loader_for(
        ConcatDataset([train_set] * repeats + [replay]),
        args.batch,
        args.workers,
        shuffle=True,
    )
    print(
        f"{args.arm}: {len(real)} real images, {len(replay)} replay images, "
        f"{args.epochs} epochs"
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


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--arm", choices=("base", "paste", "zoom"), required=True)
    parser.add_argument("--seed", type=int, default=1)
    parser.add_argument("--bases", type=Path, default=DEFAULT_BASES)
    parser.add_argument("--pack", type=Path, default=DEFAULT_PACK)
    parser.add_argument("--out", type=Path, default=DEFAULT_OUT)
    parser.add_argument("--checkpoint", type=Path, default=DEFAULT_CHECKPOINT)
    parser.add_argument("--epochs", type=int, default=53)
    parser.add_argument("--replay-length", type=int, default=64)
    parser.add_argument("--batch", type=int, default=4)
    parser.add_argument("--lr", type=float, default=3e-5)
    parser.add_argument("--max-zoom", type=float, default=2.5)
    parser.add_argument("--zoom-share", type=float, default=0.7)
    parser.add_argument("--extra-low", type=int, default=2)
    parser.add_argument("--extra-high", type=int, default=8)
    parser.add_argument(
        "--score-input-size",
        type=int,
        default=1024,
        help="artifact input side for scoring (1024 approximates the "
        "shipped full-size path; 512 is the legacy harness)",
    )
    parser.add_argument("--workers", type=int, default=0)
    parser.add_argument(
        "--allow-shared-photos",
        action="store_true",
        help="train although the eval pack shares a photograph with the "
        "bases; the eval score is then not a held-out score",
    )
    parser.add_argument(
        "--device",
        default="mps" if torch.backends.mps.is_available() else "cpu",
    )
    args = parser.parse_args()
    if not args.allow_shared_photos:
        assert_disjoint(args.bases / "manifest.json", args.pack)

    out = args.out / f"{args.arm}-seed{args.seed}"
    out.mkdir(parents=True, exist_ok=True)
    model_path = train(args, out)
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
        f"{args.arm} seed {args.seed}: F1 at 0.25 = {at['f1']:.3f} "
        f"(P {at['precision']:.2f} R {at['recall']:.2f}); "
        f"best {best['f1']:.3f} at {summary['best_threshold']}"
    )


if __name__ == "__main__":
    main()
