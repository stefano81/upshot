"""Manifest-backed longitudinal arrow dataset adapter."""

import json

import numpy as np
import pytest
from PIL import Image

from data.longitudinal_dataset import LongitudinalArrowDataset


def test_reads_split_scales_centers_and_sets_provenance(tmp_path) -> None:
    (tmp_path / "manifest.json").write_text(json.dumps({"rectified": 4}))
    image = np.zeros((4, 4, 3), dtype=np.uint8)
    image[:, :] = (100, 150, 200)
    Image.fromarray(image).save(tmp_path / "spot.png")
    samples = [
        {
            "split": "train",
            "image": "spot.png",
            "hole_centers_px": [[1.0, 2.0]],
        },
        {
            "split": "val",
            "image": "spot.png",
            "hole_centers_px": [],
        },
    ]
    (tmp_path / "samples.jsonl").write_text(
        "".join(json.dumps(sample) + "\n" for sample in samples)
    )

    dataset = LongitudinalArrowDataset(tmp_path, "train", size=8)
    assert len(dataset) == 1
    image_tensor, centers, provenance = dataset[0]
    assert image_tensor.shape == (3, 8, 8)
    assert provenance == "synthetic"
    # Pixel-center scaling: (8-1)/(4-1) = 7/3.
    assert centers[0].tolist() == pytest.approx([7 / 3, 14 / 3])

    empty = LongitudinalArrowDataset(tmp_path, "val", size=8)
    _, empty_centers, _ = empty[0]
    assert empty_centers.shape == (0, 2)


def test_empty_split_is_rejected(tmp_path) -> None:
    (tmp_path / "manifest.json").write_text(json.dumps({"rectified": 4}))
    (tmp_path / "samples.jsonl").write_text("")
    try:
        LongitudinalArrowDataset(tmp_path, "test")
    except ValueError as error:
        assert "no 'test' samples" in str(error)
    else:
        raise AssertionError("empty split must fail")
