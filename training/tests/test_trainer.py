"""Trainer mechanics: the loop learns a toy problem, its
checkpoints round-trip, and best.pt tracks the caller's metric when
loss and metric disagree about the best epoch."""

import pytest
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


def test_trainer_best_tracks_val_metric_over_loss(tmp_path) -> None:
    # Loss and metric disagree about the best epoch: the loss pulls
    # a single weight toward 1.0, the metric scores |weight − 0.5| —
    # minimal mid-training, on the way up. best.pt must hold the
    # METRIC's pick (weight ≈ 0.5), not the loss's (weight ≈ 1.0).
    batch = [(torch.ones(4, 1), torch.ones(4, 1))]

    def loss_fn(model: nn.Module, batch_):
        x, y = batch_
        return ((model(x) - y) ** 2).mean(), {}

    def distance_from_half(model: nn.Module) -> float:
        return abs(float(model.weight.detach()) - 0.5)

    def run(val_metric):
        torch.manual_seed(6)
        model = nn.Linear(1, 1, bias=False)
        with torch.no_grad():
            model.weight.fill_(0.0)
        trainer = Trainer(
            model,
            loss_fn,
            lr=0.07,
            epochs=30,
            checkpoint_dir=tmp_path,
            val_metric=val_metric,
        )
        history = trainer.fit(batch, val_loader=batch)
        checkpoint = torch.load(tmp_path / "best.pt", weights_only=True)
        weight = float(checkpoint["model"]["weight"])
        return history, checkpoint, weight

    history, checkpoint, metric_weight = run(distance_from_half)
    assert all("val_metric" in row for row in history)
    assert checkpoint["val_metric"] == pytest.approx(abs(metric_weight - 0.5))
    # The metric's pick: the weight was still near 0.5.
    assert abs(metric_weight - 0.5) < 0.2
    # The loss's pick (a control run without a metric, same
    # trajectory): the weight had converged near 1.0 — so the two
    # criteria genuinely disagreed.
    _, _, loss_weight = run(None)
    assert abs(loss_weight - 1.0) < 0.2
    assert abs(metric_weight - 0.5) < abs(loss_weight - 0.5)


def test_trainer_can_freeze_batch_norm_statistics() -> None:
    model = nn.Sequential(nn.BatchNorm1d(2), nn.Linear(2, 1))
    batch = [(torch.ones(4, 2), torch.zeros(4, 1))]

    def loss_fn(current, batch_):
        x, y = batch_
        return ((current(x) - y) ** 2).mean(), {}

    Trainer(
        model, loss_fn, epochs=2, freeze_bn=True
    ).fit(batch)
    bn = model[0]
    assert int(bn.num_batches_tracked) == 0
    assert torch.all(bn.running_mean == 0)
    assert torch.all(bn.running_var == 1)


def test_trainer_non_finite_training_loss_raises(tmp_path) -> None:
    batch = [(torch.ones(2, 1), torch.zeros(2, 1))]

    def loss_fn(model: nn.Module, batch_):
        return model(batch_[0]).mean() * float("nan"), {}

    trainer = Trainer(
        nn.Linear(1, 1), loss_fn, epochs=2, checkpoint_dir=tmp_path
    )

    with pytest.raises(FloatingPointError, match="epoch 1"):
        trainer.fit(batch)

    assert not (tmp_path / "last.pt").exists()


def test_trainer_warns_when_no_finite_score_means_no_best(tmp_path) -> None:
    batch = [(torch.ones(2, 1), torch.zeros(2, 1))]

    def loss_fn(model: nn.Module, batch_):
        return (model(batch_[0]) ** 2).mean(), {}

    trainer = Trainer(
        nn.Linear(1, 1),
        loss_fn,
        epochs=2,
        checkpoint_dir=tmp_path,
        val_metric=lambda _model: float("nan"),
    )

    with pytest.warns(UserWarning, match="best.pt was not written"):
        trainer.fit(batch, val_loader=batch)

    assert (tmp_path / "last.pt").exists()
    assert not (tmp_path / "best.pt").exists()


def test_trainer_checkpoints_leave_no_temporary_files(tmp_path) -> None:
    batch = [(torch.ones(2, 1), torch.zeros(2, 1))]

    def loss_fn(model: nn.Module, batch_):
        return (model(batch_[0]) ** 2).mean(), {}

    Trainer(
        nn.Linear(1, 1), loss_fn, epochs=2, checkpoint_dir=tmp_path
    ).fit(batch, val_loader=batch)

    assert sorted(path.name for path in tmp_path.iterdir()) == [
        "best.pt",
        "last.pt",
    ]
