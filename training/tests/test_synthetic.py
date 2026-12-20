"""Synthetic-generator tests: contracts, label exactness, and
determinism."""

import torch

from data.synthetic import ArrowSynthetic, RimSynthetic, paint_face


def test_paint_face_zone_colors() -> None:
    face = paint_face(256)
    center = (256 - 1) / 2
    # Gold at the center, white at the rim's inner edge, boss corner.
    gold = face[:, int(center), int(center)]
    assert torch.allclose(gold, torch.tensor([255, 214, 10]) / 255, atol=0.01)
    rim = face[:, int(center), int(center + 0.95 * center)]
    assert torch.allclose(rim, torch.tensor([248, 248, 242]) / 255, atol=0.01)
    corner = face[:, 0, 0]
    assert torch.allclose(corner, torch.tensor([112, 102, 92]) / 255, atol=0.01)


def test_arrow_synthetic_contract() -> None:
    # No impulse noise here: the hole-punch check must see the hole
    # pixels, not salt landing on them (impulse application has its
    # own test below).
    dataset = ArrowSynthetic(length=4, size=256)
    for index in range(len(dataset)):
        image, centers = dataset[index]
        assert image.shape == (3, 256, 256)
        assert image.min() >= 0.0 and image.max() <= 1.0
        assert centers.shape[1] == 2
        assert (centers >= 0).all() and (centers <= 255).all()
        # Each hole is punched: it differs from the zone it sits on
        # (dark on light zones, light boss-through on the black zone).
        center = (256 - 1) / 2
        for x, y in centers.tolist():
            radial = ((x - center) ** 2 + (y - center) ** 2) ** 0.5 / center
            value = 10 - min(9, int(radial * 10))
            if 3 <= value <= 4:
                zone_color = torch.tensor([24, 24, 24]) / 255
            else:
                zone = [
                    (255, 214, 10), (255, 214, 10), (227, 28, 35),
                    (227, 28, 35), (0, 158, 224), (0, 158, 224),
                    (24, 24, 24), (24, 24, 24), (248, 248, 242),
                    (248, 248, 242),
                ][10 - value]
                zone_color = torch.tensor(zone) / 255
            hole = image[:, int(y), int(x)]
            assert (hole - zone_color).abs().max() > 0.15


def test_arrow_synthetic_deterministic() -> None:
    dataset = ArrowSynthetic(length=2, size=192)
    image_a, centers_a = dataset[0]
    image_b, centers_b = dataset[0]
    assert torch.equal(image_a, image_b)
    assert torch.equal(centers_a, centers_b)


def test_arrow_synthetic_impulse_applied() -> None:
    clean = ArrowSynthetic(length=2, size=192)
    noisy = ArrowSynthetic(length=2, size=192, impulse_share=0.2)
    assert not torch.equal(clean[0][0], noisy[0][0])


def test_rim_synthetic_contract() -> None:
    dataset = RimSynthetic(length=6, canvas=256, face_size_range=(120, 200))
    for index in range(len(dataset)):
        scene, keypoints = dataset[index]
        assert scene.shape == (3, 256, 256)
        assert keypoints.shape == (4, 2)
        # Inside the canvas (the quad is fitted) and ordered.
        assert keypoints.min() >= 0.0 and keypoints.max() <= 1.0
        top, right, bottom, left = keypoints
        assert top[1] < bottom[1]
        assert right[0] > left[0]
        # The face is actually in the scene: gold pixels present
        # (a 120 px face's gold zone is ~0.4% of the canvas).
        gold = (
            (scene[0] > 0.75)
            & (scene[1] > 0.7)
            & (scene[2] < 0.25)
        )
        assert gold.float().mean() > 0.002


def test_rim_synthetic_deterministic() -> None:
    dataset = RimSynthetic(length=2, canvas=192, face_size_range=(100, 140))
    scene_a, keypoints_a = dataset[1]
    scene_b, keypoints_b = dataset[1]
    assert torch.equal(scene_a, scene_b)
    assert torch.equal(keypoints_a, keypoints_b)
