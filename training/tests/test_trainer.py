"""Trainer mechanics: the loop learns a toy problem and its
checkpoints round-trip."""

import torch
from torch import nn

from common.trainer import Trainer


def test_trainer_learns_and_checkpoints(tmp_path) -> None:
    torch.manual_seed(3)
    xs = torch.randn(32, 4)
    # A consistent linear map (noiseless): the loss can reach ~0,
    # so "learned" is a fair assertion — random targets would carry
    # an irreducible regression floor.
    ys = xs @ torch.randn(4, 2) * 0.5
    model = nn.Linear(4, 2)

    def loss_fn(model: nn.Module, batch):
        x, y = batch
        return ((model(x) - y) ** 2).mean(), {}

    trainer = Trainer(model, loss_fn, lr=0.05, epochs=40, checkpoint_dir=tmp_path)
    history = trainer.fit([(xs, ys)])

    assert history[-1]["train_loss"] < history[0]["train_loss"] / 4
    assert (tmp_path / "last.pt").exists()

    checkpoint = torch.load(tmp_path / "last.pt", weights_only=True)
    restored = nn.Linear(4, 2)
    restored.load_state_dict(checkpoint["model"])
    assert torch.allclose(restored(xs), model(xs))


def test_trainer_validates_and_saves_best(tmp_path) -> None:
    torch.manual_seed(4)
    xs = torch.randn(16, 3)
    ys = torch.randn(16, 1)
    model = nn.Linear(3, 1)

    def loss_fn(model: nn.Module, batch):
        x, y = batch
        return ((model(x) - y) ** 2).mean(), {}

    trainer = Trainer(model, loss_fn, lr=0.05, epochs=5, checkpoint_dir=tmp_path)
    history = trainer.fit([(xs, ys)], val_loader=[(xs, ys)])

    assert all("val_loss" in row for row in history)
    assert (tmp_path / "best.pt").exists()
