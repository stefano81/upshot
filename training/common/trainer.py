"""A minimal, dependency-light trainer.

AdamW + cosine LR, per-epoch validation, best/last checkpoints, one
printed history line per epoch (the repo's harness culture: numbers
to the console). Data-agnostic: the caller supplies iterables of
batches and a loss function ``loss_fn(model, batch) -> (loss,
parts_dict)`` — the parts are for logging, only ``loss`` backprops.
"""

from __future__ import annotations

import math
from pathlib import Path

import torch
from torch import nn


class Trainer:
    """Fits ``model`` under ``loss_fn``; returns a history row per
    epoch and writes ``last.pt`` (always) and ``best.pt`` (lowest
    validation loss) when ``checkpoint_dir`` is given."""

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
    ):
        self.model = model.to(device)
        self.loss_fn = loss_fn
        self.epochs = epochs
        self.device = device
        self.checkpoint_dir = Path(checkpoint_dir) if checkpoint_dir else None
        self.optimizer = torch.optim.AdamW(
            self.model.parameters(), lr=lr, weight_decay=weight_decay
        )
        self.scheduler = torch.optim.lr_scheduler.CosineAnnealingLR(
            self.optimizer, T_max=epochs
        )
        self.best_val = math.inf

    def fit(self, train_loader, val_loader=None) -> list[dict[str, float]]:
        history: list[dict[str, float]] = []
        for epoch in range(1, self.epochs + 1):
            train_loss = self._run_epoch(train_loader, train=True)
            row: dict[str, float] = {"epoch": epoch, "train_loss": train_loss}
            if val_loader is not None:
                val_loss = self._run_epoch(val_loader, train=False)
                row["val_loss"] = val_loss
                if val_loss < self.best_val:
                    self.best_val = val_loss
                    self._save("best.pt", epoch, val_loss)
            self._save("last.pt", epoch, row.get("val_loss"))
            self.scheduler.step()
            val = row.get("val_loss")
            suffix = f"  val {val:.4f}" if val is not None else ""
            print(f"epoch {epoch:3d}  train {train_loss:.4f}{suffix}")
            history.append(row)
        return history

    def _run_epoch(self, loader, *, train: bool) -> float:
        self.model.train(train)
        total, count = 0.0, 0
        context = torch.enable_grad() if train else torch.no_grad()
        with context:
            for batch in loader:
                loss, _ = self.loss_fn(self.model, batch)
                if train:
                    self.optimizer.zero_grad()
                    loss.backward()
                    self.optimizer.step()
                total += loss.item()
                count += 1
        return total / max(count, 1)

    def _save(self, name: str, epoch: int, val_loss: float | None) -> None:
        if self.checkpoint_dir is None:
            return
        self.checkpoint_dir.mkdir(parents=True, exist_ok=True)
        torch.save(
            {
                "model": self.model.state_dict(),
                "epoch": epoch,
                "val_loss": val_loss,
            },
            self.checkpoint_dir / name,
        )
