"""A minimal, dependency-light trainer.

AdamW + cosine LR, per-epoch validation, best/last checkpoints, one
printed history line per epoch (the repo's harness culture: numbers
to the console). Data-agnostic: the caller supplies iterables of
batches and a loss function ``loss_fn(model, batch) -> (loss,
parts_dict)`` — the parts are for logging, only ``loss`` backprops.

Best-checkpoint selection: lowest validation loss by default. A
caller may pass ``val_metric`` — any function of the model to a
scalar, lower = better (a decoded keypoint error, a detection miss
count) — which then replaces the val loss as the best.pt criterion.
This exists because a composite val loss can rank an honestly
declining checkpoint above a confident, accurate one: the number
the chain consumes is the metric, so the metric is what "best"
should mean.
"""

from __future__ import annotations

import math
import warnings
from collections.abc import Callable
from pathlib import Path

import torch
from torch import nn


class Trainer:
    """Fits ``model`` under ``loss_fn``; returns a history row per
    epoch and writes ``last.pt`` (always) and ``best.pt`` (lowest
    validation loss, or lowest ``val_metric`` when one is given)
    when ``checkpoint_dir`` is given."""

    def __init__(
        self,
        model: nn.Module,
        loss_fn,
        *,
        lr: float = 1e-3,
        weight_decay: float = 1e-4,
        epochs: int = 10,
        device: str = "cpu",
        checkpoint_dir: str | Path | None = None,
        val_metric: Callable[[nn.Module], float] | None = None,
        freeze_bn: bool = False,
    ):
        self.model = model.to(device)
        self.loss_fn = loss_fn
        self.epochs = epochs
        self.device = device
        self.checkpoint_dir = Path(checkpoint_dir) if checkpoint_dir else None
        self.val_metric = val_metric
        self.freeze_bn = freeze_bn
        self.optimizer = torch.optim.AdamW(
            self.model.parameters(), lr=lr, weight_decay=weight_decay
        )
        self.scheduler = torch.optim.lr_scheduler.CosineAnnealingLR(
            self.optimizer, T_max=epochs
        )
        # Best score seen — the val loss, or the caller's metric when
        # one is given (whichever best.pt is selected by).
        self.best_val = math.inf

    def fit(self, train_loader, val_loader=None) -> list[dict[str, float]]:
        history: list[dict[str, float]] = []
        scored = False
        for epoch in range(1, self.epochs + 1):
            train_loss = self._run_epoch(train_loader, train=True, epoch=epoch)
            row: dict[str, float] = {"epoch": epoch, "train_loss": train_loss}
            if val_loader is not None:
                val_loss = self._run_epoch(val_loader, train=False)
                row["val_loss"] = val_loss
            metric = self._eval_metric() if self.val_metric is not None else None
            if metric is not None:
                row["val_metric"] = metric
            # best.pt criterion: the caller's metric when given, else
            # the val loss (the pre-metric behavior, unchanged).
            score = metric if metric is not None else row.get("val_loss")
            if score is not None:
                scored = True
            if score is not None and score < self.best_val:
                self.best_val = score
                self._save("best.pt", epoch, row.get("val_loss"), metric)
            self._save("last.pt", epoch, row.get("val_loss"), metric)
            self.scheduler.step()
            parts = []
            if (val := row.get("val_loss")) is not None:
                parts.append(f"val {val:.4f}")
            if metric is not None:
                parts.append(f"metric {metric:.4f}")
            suffix = ("  " + "  ".join(parts)) if parts else ""
            print(f"epoch {epoch:3d}  train {train_loss:.4f}{suffix}")
            history.append(row)
        if scored and self.checkpoint_dir and math.isinf(self.best_val):
            warnings.warn(
                "no finite validation score was seen, so best.pt was not "
                "written; only last.pt holds weights",
                stacklevel=2,
            )
        return history

    def _eval_metric(self) -> float:
        """The caller's metric, evaluated eval-mode and no-grad, so a
        model with BatchNorm scores the way it will at inference."""
        was_training = self.model.training
        self.model.eval()
        try:
            with torch.no_grad():
                return float(self.val_metric(self.model))
        finally:
            self.model.train(was_training)

    def _run_epoch(self, loader, *, train: bool, epoch: int = 0) -> float:
        self.model.train(train)
        if train and self.freeze_bn:
            # Small real-photo fine-tunes can destabilize batch statistics;
            # keep the pretrained normalization fixed.
            for module in self.model.modules():
                if isinstance(module, nn.modules.batchnorm._BatchNorm):
                    module.eval()
        total, count = 0.0, 0
        context = torch.enable_grad() if train else torch.no_grad()
        with context:
            for batch in loader:
                loss, _ = self.loss_fn(self.model, batch)
                value = loss.item()
                if train:
                    if not math.isfinite(value):
                        raise FloatingPointError(
                            f"non-finite training loss ({value}) in epoch "
                            f"{epoch}; stopping before the weights are "
                            "corrupted"
                        )
                    self.optimizer.zero_grad()
                    loss.backward()
                    self.optimizer.step()
                total += value
                count += 1
        return total / max(count, 1)

    def _save(
        self,
        name: str,
        epoch: int,
        val_loss: float | None,
        val_metric: float | None = None,
    ) -> None:
        if self.checkpoint_dir is None:
            return
        self.checkpoint_dir.mkdir(parents=True, exist_ok=True)
        target = self.checkpoint_dir / name
        temporary = target.with_name(name + ".tmp")
        torch.save(
            {
                "model": self.model.state_dict(),
                "epoch": epoch,
                "val_loss": val_loss,
                "val_metric": val_metric,
            },
            temporary,
        )
        temporary.replace(target)
