"""Task A: current TinyFpn readout vs frozen foundation-feature readouts.

Issue #130 asks whether the state-of-the-art recipe — frozen
self-supervised features plus a high-resolution readout — beats the
current :class:`ArrowHeatmapNet` on puncture detection. This harness runs
three architectures under one split and one production-equivalent decode:

- ``current`` — the shipping TinyFpn + stride-2 heatmap/offset, trained
  with the fixed sigma the shipped artifact uses;
- ``current-scale`` — the same architecture with per-face Gaussian sigma
  (the scale-aware control; identical to ``current`` when the physical
  face size is unknown);
- ``dino-bilinear`` — frozen DINOv2-S/14 features, bilinearly upsampled;
- ``dino-anyup`` — the same frozen features with AnyUp guided upsampling.

The two DINO variants share their trainable head and their PCA feature
projection; only the upsampling changes. DINOv2-S is the public,
runnable stand-in for the issue's DINOv3 reference (the DINOv3 weights
are gated). The harness says so in its output: this is a test of the
*approach*, not a reproduction of Shepherd's ViT-L numbers.

Fairness controls:

- one source-disjoint split for every model;
- one decode, ported from ``lib/recognition/learned_engine.dart`` (3×3
  local maxima, strict threshold, offset refine, no extra NMS);
- checkpoint and decode threshold chosen on validation, then frozen for
  the test set;
- the synthetic generator paints at the app's native recognition
  resolution and then downsamples, so 80/122 cm holes really are 6/4 px
  at the model input.

Data stays outside git. Real caches are optional and explicitly treated
as proxy-label evidence, never as a shipping verdict.

Usage (from training/):
  uv run python -m experiments.task_a_comparison --epochs 2 \
      --train-length 64 --val-length 32 --test-length 32
  uv run python -m experiments.task_a_comparison \
      --real-cache ../debug_out/trained/all-taska-cache.pt \
      --epochs 30 --device mps
"""

from __future__ import annotations

import argparse
import gc
import json
import math
import random
import time
from dataclasses import dataclass
from pathlib import Path

import numpy as np
import torch
import torch.nn.functional as F
from torch import nn
from torch.utils.data import DataLoader, Dataset, Subset

from arrow_engine.loss import (
    ArrowLoss,
    heatmap_focal_loss,
    offset_l1_loss,
    render_gaussian_targets,
)
from arrow_engine.model import ArrowHeatmapNet
from common.trainer import Trainer
from data.external import collate_arrow
from data.synthetic import ArrowScaleSynthetic

REPO = Path(__file__).resolve().parents[2]
DEFAULT_OUT = REPO / "debug_out" / "task-a-sota"
DEFAULT_ANYUP = REPO / "debug_out" / "third_party" / "anyup"
DINO_MODEL = "facebook/dinov2-small"
IMAGENET_MEAN = (0.485, 0.456, 0.406)
IMAGENET_STD = (0.229, 0.224, 0.225)
STRIDE = 2


class CachedTensorDataset(Dataset):
    """A local ``{split: {images, centers}}`` tensor cache.

    The existing v6 cache stores uint8 CHW images and variable-length
    center tensors. Its labels are fletching-shifted proxies, so callers
    must label the resulting metrics accordingly.
    """

    def __init__(self, path: Path, split: str, provenance: str = "proxy"):
        payload = torch.load(path, map_location="cpu", weights_only=True)
        part = payload[split]
        self.images = part["images"]
        self.centers = part["centers"]
        self.provenance = provenance
        if len(self.images) != len(self.centers):
            raise ValueError(f"{path}:{split} images/centers length mismatch")

    def __len__(self) -> int:
        return len(self.images)

    def __getitem__(self, index: int):
        image = self.images[index]
        if image.dtype == torch.uint8:
            image = image.float() / 255.0
        centers = self.centers[index].float().reshape(-1, 2)
        return image, centers, self.provenance


class MaterializedDataset(Dataset):
    """One-time, in-memory materialization of a deterministic dataset.

    The synthetic generator's JPEG/blur/resize work is useful once, not
    once per epoch per model. Materializing to uint8 preserves the exact
    byte-domain pixels while making repeated training runs cheap.
    """

    def __init__(self, base: Dataset, name: str = "dataset"):
        self.samples = []
        for index in range(len(base)):
            image, centers, provenance = base[index]
            if image.dtype != torch.uint8:
                image = (
                    image.clamp(0, 1).mul(255).round().to(torch.uint8)
                )
            self.samples.append((image, centers, provenance))
            if (index + 1) % 256 == 0 or index + 1 == len(base):
                print(
                    f"  materialized {name}: {index + 1}/{len(base)}",
                    flush=True,
                )

    def __len__(self) -> int:
        return len(self.samples)

    def __getitem__(self, index: int):
        image, centers, provenance = self.samples[index]
        return image.float() / 255.0, centers, provenance


class FeatureDataset(Dataset):
    """Memory-mapped cached features + labels captured once.

    Capturing labels in ``__init__`` is important: a foundation model
    must not regenerate the base image (JPEG/blur/downscale) merely to
    recover its centers on every epoch.
    """

    def __init__(
        self,
        base: Dataset,
        feature_dir: Path,
        indices: list[int],
    ):
        self.paths = [feature_dir / f"{i:06d}.npy" for i in indices]
        missing = [path for path in self.paths if not path.exists()]
        if missing:
            raise FileNotFoundError(f"{len(missing)} feature files missing")
        self.labels = []
        for index in indices:
            _, centers, provenance = base[index]
            self.labels.append((centers, provenance))

    def __len__(self) -> int:
        return len(self.labels)

    def __getitem__(self, index: int):
        centers, provenance = self.labels[index]
        features = torch.from_numpy(
            np.load(self.paths[index]).astype(np.float32)
        )
        return features, centers, provenance


@dataclass
class PCAProjector:
    """A train-fitted linear channel reduction for frozen features."""

    mean: torch.Tensor
    components: torch.Tensor  # (out_channels, in_channels)

    def transform(self, features: torch.Tensor) -> torch.Tensor:
        """(C,H,W) or (B,C,H,W) → (K,H,W) or (B,K,H,W)."""
        batched = features.ndim == 4
        if not batched:
            features = features.unsqueeze(0)
        b, _, h, w = features.shape
        flat = features.flatten(2).transpose(1, 2)  # B,HW,C
        projected = (flat - self.mean) @ self.components.T
        projected = projected.transpose(1, 2).reshape(b, -1, h, w)
        return projected if batched else projected.squeeze(0)

    def save(self, path: Path) -> None:
        torch.save(
            {"mean": self.mean, "components": self.components}, path
        )

    @classmethod
    def load(cls, path: Path) -> PCAProjector:
        state = torch.load(path, map_location="cpu", weights_only=True)
        return cls(mean=state["mean"], components=state["components"])


class FoundationExtractor:
    """Frozen DINOv2-S/14 with optional AnyUp guided upsampling.

    DINOv2's patch-14 grid does not divide 512. The image is resized to
    504 (exactly 36×36 patches) for the backbone; AnyUp receives the
    original 512 image as its high-resolution guide and returns a 256×256
    feature map, matching the current model's stride-2 output.
    """

    def __init__(
        self,
        anyup_repo: Path,
        device: str = "cpu",
        dino_model: str = DINO_MODEL,
    ):
        self.device = torch.device(device)
        self.anyup_repo = anyup_repo
        self._dino = None
        self._anyup = None
        self.dino_model = dino_model
        self.mean = torch.tensor(IMAGENET_MEAN).view(1, 3, 1, 1)
        self.std = torch.tensor(IMAGENET_STD).view(1, 3, 1, 1)

    def _load_dino(self):
        if self._dino is None:
            from transformers import AutoModel

            self._dino = AutoModel.from_pretrained(self.dino_model)
            self._dino.eval().to(self.device)
            for parameter in self._dino.parameters():
                parameter.requires_grad_(False)
        return self._dino

    def _load_anyup(self):
        if self._anyup is None:
            if not self.anyup_repo.exists():
                raise FileNotFoundError(
                    f"AnyUp checkout not found at {self.anyup_repo}; clone "
                    "https://github.com/wimmerth/anyup there or pass "
                    "--anyup-repo"
                )
            self._anyup = torch.hub.load(
                str(self.anyup_repo),
                "anyup",
                source="local",
                use_natten=False,
                device="cpu",
            )
            self._anyup.eval()
            for parameter in self._anyup.parameters():
                parameter.requires_grad_(False)
        return self._anyup

    @torch.no_grad()
    def raw(self, image: torch.Tensor, variant: str) -> torch.Tensor:
        """(3,512,512) in [0,1] → frozen (384,h,w) features."""
        if image.ndim != 3 or image.shape[0] != 3:
            raise ValueError(f"expected CHW RGB, got {tuple(image.shape)}")
        x = image.unsqueeze(0).float()
        if x.shape[-2:] != (512, 512):
            x = F.interpolate(
                x, size=(512, 512), mode="bilinear", align_corners=False
            )
        mean = self.mean.to(x.device)
        std = self.std.to(x.device)
        guide = (x - mean) / std

        dino_input = F.interpolate(
            x, size=(504, 504), mode="bilinear", align_corners=False
        )
        dino_input = ((dino_input - mean) / std).to(self.device)
        tokens = self._load_dino()(
            dino_input, return_dict=True
        ).last_hidden_state
        patch_tokens = tokens[:, 1:, :]
        count = patch_tokens.shape[1]
        side = math.isqrt(count)
        if side * side != count:
            raise RuntimeError(f"non-square DINO token grid: {count}")
        features = patch_tokens.transpose(1, 2).reshape(
            1, -1, side, side
        )
        if variant == "dino-bilinear":
            return features[0].cpu()
        if variant != "dino-anyup":
            raise ValueError(f"unknown foundation variant {variant!r}")
        anyup = self._load_anyup()
        upsampled = anyup(
            guide.cpu(),
            features.cpu(),
            output_size=(256, 256),
            q_chunk_size=128,
        )
        return upsampled[0].cpu()


class _FoundationBlock(nn.Module):
    """A small residual conv block at the 256² readout resolution."""

    def __init__(self, channels: int):
        super().__init__()
        self.conv1 = nn.Conv2d(channels, channels, 3, padding=1, bias=False)
        self.norm1 = nn.GroupNorm(8, channels)
        self.conv2 = nn.Conv2d(channels, channels, 3, padding=1, bias=False)
        self.norm2 = nn.GroupNorm(8, channels)
        self.activation = nn.SiLU(inplace=True)

    def forward(self, x: torch.Tensor) -> torch.Tensor:
        residual = x
        x = self.activation(self.norm1(self.conv1(x)))
        x = self.norm2(self.conv2(x))
        return self.activation(x + residual)


class FoundationHeatmapNet(nn.Module):
    """The trainable head shared by both foundation-feature variants.

    The first pilot used a 3.8k-parameter head, which confounded the
    representation comparison: the incumbent has 398,707 trainable
    parameters. This version keeps the head in the same capacity class
    (~300k at the defaults) and uses the CenterNet-style heatmap bias
    initialization from the reference recipe.
    """

    def __init__(
        self,
        in_channels: int = 64,
        hidden: int = 128,
        blocks: int = 1,
    ):
        super().__init__()
        self.input = nn.Conv2d(in_channels, hidden, 1, bias=False)
        self.blocks = nn.Sequential(
            *[_FoundationBlock(hidden) for _ in range(blocks)]
        )
        self.heatmap = nn.Conv2d(hidden, 1, 1)
        self.offset = nn.Conv2d(hidden, 2, 1)
        nn.init.constant_(self.heatmap.bias, -2.19)  # sigmoid ≈ 0.1
        nn.init.zeros_(self.offset.weight)
        nn.init.zeros_(self.offset.bias)

    def forward(self, features: torch.Tensor):
        if features.shape[-2:] != (256, 256):
            features = F.interpolate(
                features,
                size=(256, 256),
                mode="bilinear",
                align_corners=False,
            )
        x = self.blocks(self.input(features))
        return torch.sigmoid(self.heatmap(x)), self.offset(x)


def set_seed(seed: int) -> None:
    torch.manual_seed(seed)
    np.random.seed(seed)
    random.seed(seed)


def fit_projector(
    extractor: FoundationExtractor,
    variant: str,
    train: Dataset,
    path: Path,
    *,
    sample_images: int = 48,
    samples_per_image: int = 512,
    out_channels: int = 64,
    seed: int = 0,
) -> PCAProjector:
    """Fits the channel reduction on TRAIN images only."""
    if path.exists():
        return PCAProjector.load(path)
    rng = np.random.default_rng(seed)
    samples = []
    for index in range(min(sample_images, len(train))):
        image, _, _ = train[index]
        raw = extractor.raw(image, variant)
        flat = raw.flatten(1).T.numpy()
        take = min(samples_per_image, len(flat))
        chosen = rng.choice(len(flat), size=take, replace=False)
        samples.append(flat[chosen])
    if not samples:
        raise ValueError("cannot fit a projector on an empty training set")
    matrix = torch.from_numpy(np.concatenate(samples)).float()
    mean = matrix.mean(dim=0, keepdim=True)
    centered = matrix - mean
    # q is the requested output rank; the caller keeps it below the
    # feature dimension (384 for DINOv2-S).
    _, _, v = torch.pca_lowrank(
        centered, q=out_channels, center=False, niter=4
    )
    projector = PCAProjector(mean=mean, components=v.T.contiguous())
    path.parent.mkdir(parents=True, exist_ok=True)
    projector.save(path)
    return projector


def cache_features(
    extractor: FoundationExtractor,
    variant: str,
    base: Dataset,
    projector: PCAProjector,
    feature_dir: Path,
) -> FeatureDataset:
    """Extracts/projects every example once; subsequent runs reuse it."""
    feature_dir.mkdir(parents=True, exist_ok=True)
    indices = list(range(len(base)))
    missing = [
        i for i in indices
        if not (feature_dir / f"{i:06d}.npy").exists()
    ]
    if missing:
        started = time.time()
        for done, index in enumerate(missing, 1):
            image, _, _ = base[index]
            raw = extractor.raw(image, variant)
            projected = projector.transform(raw).numpy().astype(np.float16)
            np.save(feature_dir / f"{index:06d}.npy", projected)
            if done % 50 == 0 or done == len(missing):
                elapsed = time.time() - started
                print(
                    f"  {variant}: cached {done}/{len(missing)} "
                    f"({elapsed:.0f}s)",
                    flush=True,
                )
    return FeatureDataset(base, feature_dir, indices)


def provenance_face_mm(provenance: str) -> float | None:
    """Physical face diameter for the synthetic provenance labels."""
    if provenance == "synthetic-spot20cm":
        return 200.0
    for cm in (40, 60, 80, 122):
        if provenance == f"synthetic-{cm}cm":
            return float(cm * 10)
    return None


def sigma_for_provenance(provenance: str) -> float:
    """Gaussian sigma in stride-2 cells, matched to the hole radius.

    A hole of diameter D input pixels has radius D/4 cells at stride 2.
    Real proxy labels carry no physical scale, so they keep the shipped
    2.5-cell default.
    """
    face_mm = {
        "real-single": 400.0,
        "real-spot": 200.0,
    }.get(provenance) or provenance_face_mm(provenance)
    if face_mm is None:
        return 2.5
    hole_diameter_px = 512 * 9.3 / face_mm
    return max(0.75, min(6.0, hole_diameter_px / 4))


def scale_aware_arrow_loss(
    pred_heatmap: torch.Tensor,
    pred_offset: torch.Tensor,
    centers_px: torch.Tensor,
    size: int,
    provenances: list[str],
) -> tuple[torch.Tensor, dict[str, float]]:
    """ArrowLoss with a per-example sigma, aggregated by peak count."""
    heat_total = pred_heatmap.new_zeros(())
    offset_total = pred_heatmap.new_zeros(())
    peaks_total = 0.0
    for index, provenance in enumerate(provenances):
        sigma = sigma_for_provenance(provenance)
        target_h, target_o, mask = render_gaussian_targets(
            centers_px[index : index + 1], size, STRIDE, sigma
        )
        peaks = float(mask.sum())
        if peaks == 0:
            continue
        heat = heatmap_focal_loss(
            pred_heatmap[index : index + 1], target_h
        )
        offset = offset_l1_loss(
            pred_offset[index : index + 1], target_o, mask
        )
        heat_total = heat_total + heat * peaks
        offset_total = offset_total + offset * peaks
        peaks_total += peaks
    if peaks_total == 0:
        zero = pred_heatmap.new_zeros(())
        return zero, {"heatmap": 0.0, "offset": 0.0}
    heat = heat_total / peaks_total
    offset = offset_total / peaks_total
    return heat + offset, {"heatmap": heat.item(), "offset": offset.item()}


def decode_peaks(
    heatmap: torch.Tensor,
    offset: torch.Tensor,
    threshold: float,
) -> list[tuple[float, float, float]]:
    """The Dart production decode, vectorized.

    3×3 local maxima (ties included), strict threshold, offset refine,
    ×2 for stride. Deliberately no extra NMS and no bounds rejection:
    those exist in the old Python research decoder but not in the app.
    """
    heat = heatmap.detach().float().cpu()
    off = offset.detach().float().cpu()
    pooled = F.max_pool2d(
        heat.unsqueeze(0).unsqueeze(0), 3, stride=1, padding=1
    )[0, 0]
    ys, xs = torch.where((heat > threshold) & (heat == pooled))
    if len(xs) == 0:
        return []
    confidence = heat[ys, xs]
    px = (xs.float() + 0.5 + off[0, ys, xs]) * STRIDE
    py = (ys.float() + 0.5 + off[1, ys, xs]) * STRIDE
    order = torch.argsort(confidence, descending=True)
    return [
        (float(px[i]), float(py[i]), float(confidence[i]))
        for i in order.tolist()
    ]


def match_counts(
    predictions: list[tuple[float, float, float]],
    truth: torch.Tensor,
    tolerance_px: float,
) -> tuple[int, int, int, list[float]]:
    """Greedy one-to-one matching by ascending distance (the app's
    research-harness convention), returning TP/FP/FN and TP distances."""
    if not predictions or len(truth) == 0:
        return 0, len(predictions), len(truth), []
    pred = torch.tensor([(p[0], p[1]) for p in predictions])
    truth = truth.detach().float().cpu().reshape(-1, 2)
    # collate_arrow pads shorter center lists with (-1, -1). Those are
    # batch slots, not missed holes; counting them made recall depend on
    # the other images' hole counts in the same batch.
    truth = truth[(truth[:, 0] >= 0) & (truth[:, 1] >= 0)]
    # Same greedy rule as the old pair-sorting implementation, without
    # materializing P×T Python tuples: repeatedly take the current global
    # minimum, then mask its row and column. T is small (arrows per end),
    # so this is a handful of tensor reductions even when P is large.
    distances = torch.cdist(truth, pred)
    work = distances.clone()
    work[work > tolerance_px] = math.inf
    matched_distances = []
    for _ in range(min(len(truth), len(pred))):
        flat = int(torch.argmin(work))
        if not math.isfinite(float(work.view(-1)[flat])):
            break
        i, j = divmod(flat, len(pred))
        matched_distances.append(float(distances[i, j]))
        work[i, :] = math.inf
        work[:, j] = math.inf
    tp = len(matched_distances)
    return tp, len(predictions) - tp, len(truth) - tp, matched_distances


def tolerance_for(provenance: str, args) -> tuple[float, float | None]:
    """Returns (tolerance_px, face_mm) for one example."""
    face_mm = provenance_face_mm(provenance)
    if face_mm is None:
        return args.match_px, None
    return args.match_mm * 511.0 / face_mm, face_mm


def resize_for_inference(image: torch.Tensor, size: int) -> torch.Tensor:
    """Resize a CHW or BCHW image to the artifact's input side.

    Matches the app's convention: cubic when upscaling, bilinear when
    downscaling. PyTorch's bicubic kernel is not the Dart package's
    Catmull-Rom kernel, so 1024 Python scores are an approximation of
    the deployment path; arm decisions belong on the Dart harness.
    """
    if image.shape[-1] == size and image.shape[-2] == size:
        return image
    batched = image.ndim == 4
    x = image if batched else image.unsqueeze(0)
    mode = "bicubic" if size > image.shape[-1] else "bilinear"
    out = F.interpolate(
        x, size=(size, size), mode=mode, align_corners=False
    ).clamp(0, 1)
    return out if batched else out.squeeze(0)


@torch.no_grad()
def predict_at_input_size(
    model, image: torch.Tensor, size: int, threshold: float = 0.05
) -> list[tuple[float, float, float]]:
    """Decode one CHW image at ``size``, returning points in its frame."""
    source_size = image.shape[-1]
    heat, offset = model(resize_for_inference(image, size).unsqueeze(0))
    scale = source_size / size
    return [
        (x * scale, y * scale, confidence)
        for x, y, confidence in decode_peaks(
            heat[0, 0], offset[0], threshold=threshold
        )
    ]


@torch.no_grad()
def collect_predictions(model, name, loader, device, input_size=None):
    """Decodes every example once at a low floor; thresholds are applied
    later by filtering, so a threshold sweep is cheap.

    ``input_size`` runs the artifact's resized input while mapping
    predictions back to the loader's frame, so matching tolerances keep
    their original physical meaning.
    """
    model.eval()
    predictions = []
    truths = []
    provenances = []
    for features, centers, provs in loader:
        features = features.to(device)
        source_size = features.shape[-1]
        if input_size is not None:
            features = resize_for_inference(features, input_size)
        heat, offset = model(features)
        for index, provenance in enumerate(provs):
            decoded = decode_peaks(heat[index, 0], offset[index], threshold=0.05)
            if input_size is not None:
                scale = source_size / input_size
                decoded = [
                    (x * scale, y * scale, confidence)
                    for x, y, confidence in decoded
                ]
            predictions.append(decoded)
            truths.append(centers[index])
            provenances.append(provenance)
    return predictions, truths, provenances


def metrics_at_threshold(
    collected,
    threshold: float,
    args,
) -> dict:
    predictions, truths, provenances = collected
    totals = {"tp": 0, "fp": 0, "fn": 0}
    distances_px = []
    distances_mm = []
    by_provenance: dict[str, dict] = {}
    for pred, truth, provenance in zip(predictions, truths, provenances):
        kept = [p for p in pred if p[2] > threshold]
        tolerance_px, face_mm = tolerance_for(provenance, args)
        tp, fp, fn, matched = match_counts(kept, truth, tolerance_px)
        totals["tp"] += tp
        totals["fp"] += fp
        totals["fn"] += fn
        distances_px.extend(matched)
        if face_mm is not None:
            distances_mm.extend(d * face_mm / 511.0 for d in matched)
        bucket = by_provenance.setdefault(
            provenance, {"tp": 0, "fp": 0, "fn": 0}
        )
        bucket["tp"] += tp
        bucket["fp"] += fp
        bucket["fn"] += fn

    def summarize(tp, fp, fn):
        precision = tp / max(tp + fp, 1)
        recall = tp / max(tp + fn, 1)
        f1 = 2 * precision * recall / max(precision + recall, 1e-8)
        return {
            "tp": tp,
            "fp": fp,
            "fn": fn,
            "precision": precision,
            "recall": recall,
            "f1": f1,
        }

    result = summarize(totals["tp"], totals["fp"], totals["fn"])
    result["localization_px"] = (
        float(np.mean(distances_px)) if distances_px else None
    )
    result["localization_mm"] = (
        float(np.mean(distances_mm)) if distances_mm else None
    )
    result["by_provenance"] = {
        key: summarize(value["tp"], value["fp"], value["fn"])
        for key, value in sorted(by_provenance.items())
    }
    return result


def choose_threshold(collected, args) -> tuple[float, dict]:
    best_threshold = 0.5
    best_metrics = None
    for threshold in (0.05, 0.1, 0.15, 0.2, 0.25, 0.3, 0.4, 0.5, 0.6, 0.7):
        metrics = metrics_at_threshold(collected, threshold, args)
        if best_metrics is None:
            best_metrics = metrics
            best_threshold = threshold
            continue
        candidate = (
            metrics["f1"],
            metrics["precision"],
            metrics["recall"],
            threshold,
        )
        incumbent = (
            best_metrics["f1"],
            best_metrics["precision"],
            best_metrics["recall"],
            best_threshold,
        )
        if candidate > incumbent:
            best_threshold = threshold
            best_metrics = metrics
    return best_threshold, best_metrics


def forward_batch(
    model, name, batch, device, scale_sigma: bool, target_size: int
):
    inputs, centers, provenances = batch
    inputs = inputs.to(device)
    centers = centers.to(device)
    heat, offset = model(inputs)
    if scale_sigma:
        return scale_aware_arrow_loss(
            heat, offset, centers, target_size, provenances
        )
    loss_fn = ArrowLoss(sigma_cells=2.5)
    return loss_fn(heat, offset, centers, target_size)


def loader_for(dataset, batch, workers, shuffle):
    return DataLoader(
        dataset,
        batch_size=batch,
        shuffle=shuffle,
        num_workers=workers,
        persistent_workers=workers > 0,
        collate_fn=collate_arrow,
    )


def is_foundation(name: str) -> bool:
    return name.startswith("dino-")


def make_model(name: str):
    if name.startswith("current"):
        return ArrowHeatmapNet()
    if is_foundation(name):
        return FoundationHeatmapNet()
    raise ValueError(f"unknown model {name!r}")


def train_one(
    name: str,
    seed: int,
    train_base: Dataset,
    val_base: Dataset,
    test_base: Dataset,
    feature_root: Path | None,
    args,
) -> dict:
    set_seed(seed)
    device = torch.device(args.device)
    if is_foundation(name):
        assert feature_root is not None
        train = FeatureDataset(
            train_base,
            feature_root / name / "train",
            list(range(len(train_base))),
        )
        val = FeatureDataset(
            val_base,
            feature_root / name / "val",
            list(range(len(val_base))),
        )
        test = FeatureDataset(
            test_base,
            feature_root / name / "test",
            list(range(len(test_base))),
        )
    else:
        train, val, test = train_base, val_base, test_base
    train_loader = loader_for(train, args.batch, args.workers, shuffle=True)
    val_loader = loader_for(val, args.batch, args.workers, shuffle=False)
    test_loader = loader_for(test, args.batch, args.workers, shuffle=False)

    model = make_model(name).to(device)
    # current-scale is the scale-aware control; the foundation models use
    # it too. `current` reproduces the shipped fixed-sigma training.
    scale_sigma = name != "current"
    out = args.out / name / f"seed-{seed}"

    def loss_step(current, batch):
        return forward_batch(
            current, name, batch, device, scale_sigma, args.size
        )

    metric_val = val
    if len(metric_val) > args.metric_val_length:
        metric_val = Subset(metric_val, list(range(args.metric_val_length)))
    metric_val_loader = loader_for(
        metric_val, args.batch, args.workers, shuffle=False
    )

    def val_metric(current):
        collected = collect_predictions(
            current, name, metric_val_loader, device
        )
        _, metrics = choose_threshold(collected, args)
        return 1.0 - metrics["f1"]

    trainer = Trainer(
        model,
        loss_step,
        lr=args.lr,
        epochs=args.epochs,
        device=args.device,
        checkpoint_dir=out,
        val_metric=val_metric,
    )
    history = trainer.fit(train_loader, val_loader)
    best = out / "best.pt"
    if best.exists():
        state = torch.load(best, map_location="cpu", weights_only=True)
        model.load_state_dict(state["model"] if "model" in state else state)

    val_collected = collect_predictions(model, name, val_loader, device)
    threshold, val_metrics = choose_threshold(val_collected, args)
    test_collected = collect_predictions(model, name, test_loader, device)
    test_metrics = metrics_at_threshold(test_collected, threshold, args)
    test_at_05 = metrics_at_threshold(test_collected, 0.5, args)

    result = {
        "model": name,
        "seed": seed,
        "trainable_params": sum(
            p.numel() for p in model.parameters() if p.requires_grad
        ),
        "total_params": sum(p.numel() for p in model.parameters()),
        "scale_sigma": scale_sigma,
        "selected_threshold": threshold,
        "val": val_metrics,
        "test": test_metrics,
        "test_at_0.5": test_at_05,
        "best_epoch": (
            torch.load(best, map_location="cpu", weights_only=True).get("epoch")
            if best.exists()
            else None
        ),
    }
    out.mkdir(parents=True, exist_ok=True)
    (out / "metrics.json").write_text(json.dumps(result, indent=2) + "\n")
    (out / "history.json").write_text(
        json.dumps({"model": name, "seed": seed, "history": history}, indent=2)
        + "\n"
    )
    return result


def build_synthetic(args):
    train = MaterializedDataset(
        ArrowScaleSynthetic(length=args.train_length, seed=0), "train"
    )
    val = MaterializedDataset(
        ArrowScaleSynthetic(length=args.val_length, seed=123), "val"
    )
    test = MaterializedDataset(
        ArrowScaleSynthetic(length=args.test_length, seed=456), "test"
    )
    return (
        train,
        val,
        test,
        f"synthetic-scale-{args.train_length}-{args.val_length}-"
        f"{args.test_length}",
    )


def build_real(args):
    if args.real_cache is None:
        return None
    train = CachedTensorDataset(args.real_cache, "train", "proxy-v6-fletching")
    val = CachedTensorDataset(args.real_cache, "val", "proxy-v6-fletching")
    test = CachedTensorDataset(args.real_cache, "test", "proxy-v6-fletching")
    return train, val, test, args.real_cache.stem


def prepare_foundation_features(
    train, val, test, dataset_tag, args
) -> Path:
    feature_root = args.out / "features" / dataset_tag
    extractor = FoundationExtractor(
        anyup_repo=args.anyup_repo,
        device=args.feature_device,
    )
    for variant in ("dino-bilinear", "dino-anyup"):
        if variant not in args.models:
            continue
        print(f"preparing {variant} features", flush=True)
        projector_path = feature_root / variant / "projector.pt"
        projector = fit_projector(
            extractor,
            variant,
            train,
            projector_path,
            sample_images=args.pca_images,
            seed=args.seed,
        )
        for split, base in (("train", train), ("val", val), ("test", test)):
            cache_features(
                extractor,
                variant,
                base,
                projector,
                feature_root / variant / split,
            )
    return feature_root


def summarize_comparison(results: list[dict]) -> dict:
    by_model: dict[str, list[dict]] = {}
    for result in results:
        by_model.setdefault(result["model"], []).append(result)
    summary = {}
    for model, rows in by_model.items():
        f1s = [row["test"]["f1"] for row in rows]
        summary[model] = {
            "runs": len(rows),
            "test_f1_mean": float(np.mean(f1s)),
            "test_f1_std": float(np.std(f1s)),
            "test_f1": f1s,
            "test_precision_mean": float(
                np.mean([row["test"]["precision"] for row in rows])
            ),
            "test_recall_mean": float(
                np.mean([row["test"]["recall"] for row in rows])
            ),
            "thresholds": [row["selected_threshold"] for row in rows],
            "trainable_params": rows[0]["trainable_params"],
        }
    return summary


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--real-cache", type=Path)
    parser.add_argument(
        "--models",
        default="current,current-scale,dino-bilinear,dino-anyup",
    )
    parser.add_argument("--epochs", type=int, default=30)
    parser.add_argument("--batch", type=int, default=8)
    parser.add_argument("--size", type=int, default=512)
    parser.add_argument("--lr", type=float, default=1e-3)
    parser.add_argument("--train-length", type=int, default=1024)
    parser.add_argument("--val-length", type=int, default=256)
    parser.add_argument("--test-length", type=int, default=256)
    parser.add_argument("--seed", type=int, default=20261224)
    parser.add_argument(
        "--seeds",
        default="",
        help="comma-separated seed list; overrides --seed",
    )
    parser.add_argument("--workers", type=int, default=0)
    parser.add_argument("--device", default=None)
    parser.add_argument("--feature-device", default="cpu")
    parser.add_argument("--anyup-repo", type=Path, default=DEFAULT_ANYUP)
    parser.add_argument("--pca-images", type=int, default=48)
    parser.add_argument("--metric-val-length", type=int, default=128)
    parser.add_argument("--match-mm", type=float, default=5.0)
    parser.add_argument("--match-px", type=float, default=12.0)
    parser.add_argument("--out", type=Path, default=DEFAULT_OUT)
    args = parser.parse_args()
    args.models = [
        name.strip() for name in args.models.split(",") if name.strip()
    ]
    if args.device is None:
        args.device = "mps" if torch.backends.mps.is_available() else "cpu"
    seeds = (
        [int(value) for value in args.seeds.split(",") if value.strip()]
        if args.seeds
        else [args.seed]
    )
    args.out.mkdir(parents=True, exist_ok=True)

    real = build_real(args)
    if real is None:
        train, val, test, dataset_tag = build_synthetic(args)
        dataset_kind = "synthetic"
    else:
        train, val, test, dataset_tag = real
        dataset_kind = "real-proxy"
    print(
        f"dataset {dataset_tag} ({dataset_kind}): "
        f"train {len(train)}, val {len(val)}, test {len(test)}",
        flush=True,
    )

    feature_root = None
    if any(is_foundation(name) for name in args.models):
        feature_root = prepare_foundation_features(
            train, val, test, dataset_tag, args
        )

    results = []
    for name in args.models:
        for seed in seeds:
            print(f"\n=== {name} seed {seed} ===", flush=True)
            result = train_one(
                name, seed, train, val, test, feature_root, args
            )
            result["dataset"] = dataset_tag
            result["dataset_kind"] = dataset_kind
            results.append(result)
            print(
                f"{name}: test F1 {result['test']['f1']:.3f} "
                f"(P {result['test']['precision']:.3f}, "
                f"R {result['test']['recall']:.3f}) "
                f"threshold {result['selected_threshold']:.2f}",
                flush=True,
            )
            (args.out / "comparison.json").write_text(
                json.dumps(
                    {
                        "dataset": dataset_tag,
                        "dataset_kind": dataset_kind,
                        "config": vars(args),
                        "results": results,
                        "summary": summarize_comparison(results),
                    },
                    indent=2,
                    default=str,
                )
                + "\n"
            )
            gc.collect()
            if torch.backends.mps.is_available():
                torch.mps.empty_cache()


if __name__ == "__main__":
    main()