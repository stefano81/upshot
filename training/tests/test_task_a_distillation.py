"""Distillation loss and batching contracts (no teacher download)."""

import torch

from arrow_engine.model import ArrowHeatmapNet
from experiments.task_a_distillation import (
    collate_distill,
    distillation_loss,
)


def test_distillation_loss_backprops_through_student():
    torch.manual_seed(0)
    model = ArrowHeatmapNet(width=0.25)
    images = torch.rand(2, 3, 512, 512)
    centers = torch.tensor(
        [
            [[100.0, 120.0], [300.0, 280.0]],
            [[200.0, 220.0], [400.0, 360.0]],
        ]
    )
    provenances = ["synthetic-40cm", "synthetic-122cm"]
    teacher_heat = torch.rand(2, 1, 256, 256) * 0.2
    teacher_offset = torch.randn(2, 2, 256, 256) * 0.1

    loss, parts = distillation_loss(
        model,
        (images, centers, provenances, teacher_heat, teacher_offset),
        "cpu",
        teacher_weight=1.0,
        teacher_offset_weight=0.1,
        teacher_focus=4.0,
    )
    loss.backward()

    assert loss.requires_grad
    assert float(loss.detach()) > 0
    assert set(parts) == {"gt", "teacher_heat", "teacher_offset"}
    assert parts["teacher_heat"] > 0


def test_collate_distill_pads_centers_and_stacks_targets():
    batch = [
        (
            torch.rand(3, 512, 512),
            torch.tensor([[10.0, 20.0]]),
            "synthetic-40cm",
            torch.rand(1, 256, 256),
            torch.rand(2, 256, 256),
        ),
        (
            torch.rand(3, 512, 512),
            torch.tensor([[30.0, 40.0], [50.0, 60.0]]),
            "synthetic-122cm",
            torch.rand(1, 256, 256),
            torch.rand(2, 256, 256),
        ),
    ]

    images, centers, provenances, teacher_heat, teacher_offset = (
        collate_distill(batch)
    )

    assert images.shape == (2, 3, 512, 512)
    assert centers.shape == (2, 2, 2)
    assert centers[0, 1].tolist() == [-1.0, -1.0]
    assert provenances == ["synthetic-40cm", "synthetic-122cm"]
    assert teacher_heat.shape == (2, 1, 256, 256)
    assert teacher_offset.shape == (2, 2, 256, 256)