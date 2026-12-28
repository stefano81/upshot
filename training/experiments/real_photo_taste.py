"""A taste of the new Task B pipeline on real photographs (#183's
zero-shot transfer, ahead of #180's formal benchmark).

Real-photo bases with recorded ground truth (the reviewed-image
evaluation pack): photographs of actual target faces, the
photo→spot-normalized homography and the four rim extremes
recorded per sample. The pack's holes are synthetic — the face,
rim and paper texture are real, which is what Task B sees.

Three rows on the same photos:

- ``gt-cardinal`` — the production math on the *recorded* rim
  extremes (cardinal DLT): the convention's systematic error on
  real warp statistics, no head in the loop;
- ``oracle-rays`` — exact ring points sampled from the recorded
  homography through the incidence solver: the solver's sanity
  floor on real geometry;
- ``simcc-16`` — the M-point head, trained on synthetic scenes
  only (the reported #183 configuration), predicting on real
  photos zero-shot; predictions through the same incidence
  solver. The new pipeline end-to-end.
- ``simcc-16-ft`` (with --finetune-epochs) — the same head after
  fine-tuning on the pack's train split: real photos only (no
  synthetic mixing — shared BatchNorm statistics were measured to
  hurt both domains), ray-point labels derived exactly from the
  recorded homographies, faces grouped by round so the held-out
  rounds stay held out. The plan's pretrain→fine-tune recipe,
  applied to the measured synthetic→real gap.

Overlays (predicted points, fitted rim, ground-truth rim) are
written for human eyeballs — the harness reports numbers, the
overlays carry the visual verdict.

Usage (from training/):
  uv run python -m experiments.real_photo_taste
  uv run python -m experiments.real_photo_taste --finetune-epochs 6
"""

from __future__ import annotations

import argparse
import json
import math
from pathlib import Path

import numpy
import torch
from PIL import Image, ImageDraw
from torch.utils.data import DataLoader

from common.calibration_geometry import (
    CARDINAL,
    cardinal_from_points,
    fit_incidence,
    ring_radial_error,
    zone_area_change,
)
from common.trainer import Trainer
from data.synthetic import RingPointsSynthetic
from rim_estimator.coordinate_head import (
    CoordinateLoss,
    RimCoordinateNet,
)

REPO = Path(__file__).resolve().parents[2]
DEFAULT_PACK = REPO / "training" / "data" / "generated" / (
    "experiment-real-512"
)
DEFAULT_OUT = REPO / "debug_out" / "real-taste"


def load_photo(path: Path) -> torch.Tensor:
    """(3, 512, 512) float [0, 1] — the training convention."""
    array = torch.from_numpy(
        numpy.asarray(Image.open(path).convert("RGB")).copy()
    )
    return array.permute(2, 0, 1).float() / 255.0


def ray_points_from_homography(
    photo_to_spot: torch.Tensor, radius: float, count: int
) -> torch.Tensor:
    """[count] photo points on the recorded ring: the unit circle
    sampled at the ray convention's angles, mapped photo-ward
    through the inverse of the recorded photo→spot transform."""
    angles = -math.pi / 2 + torch.linspace(
        0, 2 * math.pi, count + 1, dtype=torch.float64
    )[:-1]
    circle = torch.stack(
        [radius * angles.cos(), radius * angles.sin()], dim=1
    )
    hom = torch.cat(
        [circle, torch.ones(count, 1, dtype=torch.float64)], dim=1
    )
    mapped = hom @ torch.linalg.inv(photo_to_spot).T
    return mapped[:, :2] / mapped[:, 2:3]


def evaluate_estimate(
    photo_to_spot: torch.Tensor, estimate: torch.Tensor, inner: float
) -> dict[str, float]:
    """Ring error and zone change of a photo→face estimate against
    the recorded ground truth."""
    face_to_photo = torch.linalg.inv(photo_to_spot)
    errors = [
        float(ring_radial_error(face_to_photo, estimate, radius).abs().max())
        for radius in (1.0, inner)
    ]
    return {
        "ring_err": max(errors),
        "zone": zone_area_change(face_to_photo, estimate),
    }


def fit_pipeline(
    points_px: torch.Tensor, inner: float, per_ring: int
) -> torch.Tensor:
    """The M-point incidence path: cardinal-subset initializer from
    the rim ring's cardinal-direction channels, geometric LM."""
    radii = torch.cat(
        [
            torch.full((per_ring,), 1.0, dtype=torch.float64),
            torch.full((per_ring,), inner, dtype=torch.float64),
        ]
    )
    channels = [0, per_ring // 4, per_ring // 2, 3 * per_ring // 4]
    subset = points_px.reshape(2, per_ring, 2)[0, channels]
    init = cardinal_from_points(subset)
    estimate, _ = fit_incidence(
        points_px, radii, init, restarts=1, iterations=150, geometric=True
    )
    return estimate


class RealPackTrain(torch.utils.data.Dataset):
    """The pack's train split as (photo, ray-point labels): real
    photographs, labels exact from the recorded homographies. The
    split policy holds out whole rounds, so fine-tuning faces and
    evaluation faces are disjoint."""

    def __init__(self, pack: Path, per_ring: int, inner: float):
        self.pack = pack
        self.per_ring = per_ring
        self.inner = inner
        self.samples = [
            json.loads(line)
            for line in open(pack / "samples.jsonl")
            if json.loads(line)["face_type"] == "single"
            and json.loads(line)["split"] == "train"
        ]

    def __len__(self) -> int:
        return len(self.samples)

    def __getitem__(self, index: int):
        sample = self.samples[index]
        photo = load_photo(self.pack / sample["photo"])
        photo_to_spot = torch.tensor(
            sample["photo_to_spot"], dtype=torch.float64
        )
        canvas = photo.shape[-1] - 1
        points = torch.stack(
            [
                ray_points_from_homography(photo_to_spot, radius, self.per_ring)
                for radius in (1.0, self.inner)
            ]
        ).float() / canvas
        return photo, points


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--epochs", type=int, default=8)
    parser.add_argument("--finetune-epochs", type=int, default=0)
    parser.add_argument("--finetune-lr", type=float, default=3e-4)
    parser.add_argument("--train-size", type=int, default=2400)
    parser.add_argument("--points-per-ring", type=int, default=8)
    parser.add_argument("--inner-radius", type=float, default=0.8)
    parser.add_argument("--pack", type=Path, default=DEFAULT_PACK)
    parser.add_argument("--out", type=Path, default=DEFAULT_OUT)
    parser.add_argument(
        "--device",
        default="mps" if torch.backends.mps.is_available() else "cpu",
    )
    args = parser.parse_args()

    torch.manual_seed(0)
    per_ring = args.points_per_ring
    points_total = 2 * per_ring

    # The head: identical configuration to the reported #183 run.
    train = RingPointsSynthetic(
        args.train_size, seed=0, points_per_ring=per_ring,
        inner_radius=args.inner_radius,
    )
    loader = DataLoader(train, batch_size=8, shuffle=True)
    model = RimCoordinateNet(points=points_total)
    loss_fn = CoordinateLoss(bins=512).to(args.device)

    def step(current, batch):
        images = batch[0].to(args.device)
        target = batch[1].to(args.device).reshape(images.shape[0], -1, 2)
        _, x_logits, y_logits = current(images)
        return loss_fn(x_logits, y_logits, target)

    Trainer(model, step, epochs=args.epochs, device=args.device).fit(loader)
    model.eval()

    # The real photos: single-face held-out samples.
    samples = [
        json.loads(line)
        for line in open(args.pack / "samples.jsonl")
    ]
    singles = [
        s
        for s in samples
        if s["face_type"] == "single" and s["split"] in ("val", "test")
    ]
    print(f"{len(singles)} held-out single-face real samples")

    rows: dict[str, list[dict[str, float]]] = {
        "gt-cardinal": [],
        "oracle-rays": [],
        "simcc-16": [],
    }
    fine_tuned = None
    if args.finetune_epochs > 0:
        rows["simcc-16-ft"] = []
    if args.finetune_epochs > 0:
        # Fine-tune on real photos only, from the pretrained state,
        # at a lower rate — then evaluate both states on the same
        # held-out samples.
        import copy

        fine_tuned = copy.deepcopy(model)
        real_train = RealPackTrain(args.pack, per_ring, args.inner_radius)
        print(f"fine-tuning on {len(real_train)} real train samples")
        real_loader = DataLoader(real_train, batch_size=8, shuffle=True)

        def real_step(current, batch):
            images = batch[0].to(args.device)
            target = batch[1].to(args.device).reshape(images.shape[0], -1, 2)
            _, x_logits, y_logits = current(images)
            return loss_fn(x_logits, y_logits, target)

        Trainer(
            fine_tuned,
            real_step,
            lr=args.finetune_lr,
            epochs=args.finetune_epochs,
            device=args.device,
        ).fit(real_loader)
        fine_tuned.eval()

    args.out.mkdir(parents=True, exist_ok=True)
    with torch.no_grad():
        for sample in singles:
            photo = load_photo(args.pack / sample["photo"])
            photo_to_spot = torch.tensor(
                sample["photo_to_spot"], dtype=torch.float64
            )
            rim_px = torch.tensor(
                sample["rim_keypoints_px"], dtype=torch.float64
            )
            inner = args.inner_radius

            # Production math on the recorded extremes.
            cardinal = cardinal_from_points(rim_px)
            rows["gt-cardinal"].append(
                evaluate_estimate(photo_to_spot, cardinal, inner)
            )

            # Solver floor on real geometry.
            oracle = torch.cat(
                [
                    ray_points_from_homography(photo_to_spot, 1.0, per_ring),
                    ray_points_from_homography(
                        photo_to_spot, inner, per_ring
                    ),
                ]
            )
            oracle_fit = fit_pipeline(oracle, inner, per_ring)
            rows["oracle-rays"].append(
                evaluate_estimate(photo_to_spot, oracle_fit, inner)
            )

            # The new pipeline, zero-shot and (when requested)
            # fine-tuned on the pack's train split.
            for name, head in (
                ("simcc-16", model),
                *(() if fine_tuned is None else (("simcc-16-ft", fine_tuned),)),
            ):
                pred = head(photo.unsqueeze(0).to(args.device))[0].cpu()
                pred_px = pred.reshape(-1, 2).double() * (photo.shape[-1] - 1)
                fitted = fit_pipeline(pred_px, inner, per_ring)
                rows[name].append(
                    evaluate_estimate(photo_to_spot, fitted, inner)
                )
                if name == "simcc-16":
                    zero_shot_fit = fitted
                    zero_shot_points = pred_px
            fitted = zero_shot_fit
            pred_px = zero_shot_points

            # Overlay: predictions and fitted rim against the
            # recorded rim, for the human eyeball.
            image = Image.open(args.pack / sample["photo"]).convert("RGB")
            draw = ImageDraw.Draw(image)
            face_to_photo = torch.linalg.inv(photo_to_spot)

            def draw_ring(homography, color, width):
                angles = torch.linspace(
                    0, 2 * math.pi, 97, dtype=torch.float64
                )
                circle = torch.stack(
                    [angles.cos(), angles.sin()], dim=1
                )
                hom = torch.cat(
                    [circle, torch.ones(97, 1, dtype=torch.float64)], dim=1
                )
                mapped = hom @ torch.linalg.inv(homography).T
                mapped = (mapped[:, :2] / mapped[:, 2:3]).tolist()
                draw.line(mapped, fill=color, width=width)

            draw_ring(photo_to_spot, (0, 200, 0), 3)
            draw_ring(fitted, (255, 0, 0), 3)
            for point in pred_px.tolist():
                draw.ellipse(
                    [point[0] - 4, point[1] - 4, point[0] + 4, point[1] + 4],
                    fill=(255, 0, 0),
                )
            for point in rim_px.tolist():
                draw.ellipse(
                    [point[0] - 3, point[1] - 3, point[0] + 3, point[1] + 3],
                    outline=(0, 200, 0),
                )
            image.save(args.out / f"{sample['sample_id']}.png")

    print(f"\n{'row':<12} {'ring mean':>10} {'ring p50':>10} {'zone mean':>10}")
    for name, metrics in rows.items():
        ring = sorted(m["ring_err"] for m in metrics)
        zone = sorted(m["zone"] for m in metrics)
        print(
            f"{name:<12} {sum(ring) / len(ring):>10.4f} "
            f"{ring[len(ring) // 2]:>10.4f} {sum(zone) / len(zone):>10.4f}"
        )
    print(f"\noverlays: {args.out}")


if __name__ == "__main__":
    main()
