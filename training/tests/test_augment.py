"""Impulse-noise augmentation: identity at zero share, binary at
full share, channels agree, share respected, deterministic."""

import torch

from common.augment import salt_and_pepper


def test_zero_share_is_identity() -> None:
    images = torch.rand(2, 3, 16, 16)
    assert torch.equal(salt_and_pepper(images, impulse_share=0.0), images)


def test_full_share_is_binary_and_channel_consistent() -> None:
    generator = torch.Generator().manual_seed(1)
    images = torch.rand(2, 3, 16, 16, generator=generator)
    out = salt_and_pepper(images, impulse_share=1.0, generator=generator)
    assert ((out == 0.0) | (out == 1.0)).all()
    assert torch.equal(out[:, 0], out[:, 1])


def test_share_is_respected() -> None:
    generator = torch.Generator().manual_seed(2)
    # Mid-gray base: both salt and pepper are visible changes, so
    # the changed fraction measures the mask share directly.
    images = torch.full((1, 3, 64, 64), 0.5)
    out = salt_and_pepper(images, impulse_share=0.25, generator=generator)
    changed = (out != images).float().mean()
    assert 0.15 < changed.item() < 0.35


def test_deterministic_under_seeded_generator() -> None:
    images = torch.full((1, 3, 8, 8), 0.5)
    a = salt_and_pepper(images, 0.5, torch.Generator().manual_seed(7))
    b = salt_and_pepper(images, 0.5, torch.Generator().manual_seed(7))
    assert torch.equal(a, b)
