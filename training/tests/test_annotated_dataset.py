"""The reviewed-image adapters used for the external check."""

from __future__ import annotations

import json

import numpy as np
import torch
from PIL import Image

from data.annotated_dataset import (
    AnnotatedRectifiedDataset,
    AnnotatedSpotDataset,
    AnnotatedSpotRimDataset,
    dihedral_arrow,
)


def _write_pack(tmp_path, annotation):
    image_path = tmp_path / "photo.jpg"
    Image.fromarray(np.zeros((100, 100, 3), dtype=np.uint8)).save(image_path)
    manifest = {
        "kind": "image-annotation",
        "items": [
            {
                "id": "image-000",
                "path": str(image_path),
                "face_type": "single",
            }
        ],
    }
    (tmp_path / "manifest.json").write_text(json.dumps(manifest))
    (tmp_path / "annotations.json").write_text(
        json.dumps({"items": {"image-000": annotation}})
    )
    return tmp_path / "manifest.json"


def test_task_a_rectifies_holes_through_the_annotated_rim(tmp_path):
    manifest = _write_pack(
        tmp_path,
        {
            "status": "ok",
            "face_type": "single",
            "rim": [[50, 10], [90, 50], [50, 90], [10, 50]],
            "holes": [[0, 50, 50], [0, 50, 10]],
        },
    )
    image, centers, provenance = AnnotatedSpotDataset(manifest, size=64)[0]
    assert image.shape == (3, 64, 64)
    assert provenance == "single"
    assert centers.shape == (2, 2)
    assert np.allclose(centers[0], [31.5, 31.5], atol=0.1)
    assert np.allclose(centers[1], [31.5, 0.0], atol=0.1)


def test_task_a_multi_spot_groups_filter_holes_by_spot(tmp_path):
    manifest = _write_pack(
        tmp_path,
        {
            "status": "ok",
            "face_type": "3spot-triangular",
            "rim": [
                [[20, 5], [35, 20], [20, 35], [5, 20]],
                [[70, 55], [85, 70], [70, 85], [55, 70]],
            ],
            # The spot selector can stay on one value while the user
            # marks every face; geometry must win over the stored index.
            "holes": [[2, 20, 20], [2, 70, 70]],
        },
    )
    dataset = AnnotatedSpotDataset(manifest, size=64)
    assert len(dataset) == 2
    assert np.allclose(dataset[0][1], [[31.5, 31.5]], atol=0.01)
    assert np.allclose(dataset[1][1], [[31.5, 31.5]], atol=0.01)
    assert dataset[0][2] == "3spot-triangular"


def test_task_b_crops_a_spot_and_maps_its_rim(tmp_path):
    manifest = _write_pack(
        tmp_path,
        {
            "status": "ok",
            "face_type": "single",
            "rim": [[50, 10], [90, 50], [50, 90], [10, 50]],
            "holes": [],
        },
    )
    image, points, provenance = AnnotatedSpotRimDataset(manifest, size=64)[0]
    assert image.shape == (3, 64, 64)
    assert points.shape == (4, 2)
    assert provenance == "single"
    assert ((points >= 0) & (points <= 1)).all()
    assert points[0, 1] < points[2, 1]  # top above bottom
    assert points[3, 0] < points[1, 0]  # left of right


def test_rectified_base_annotations_scale_marked_holes(tmp_path):
    image_path = tmp_path / "rectified.png"
    Image.fromarray(np.zeros((100, 100, 3), dtype=np.uint8)).save(image_path)
    (tmp_path / "manifest.json").write_text(
        json.dumps(
            {
                "items": [
                    {
                        "id": "base-0",
                        "path": str(image_path),
                        "source_id": "source-a",
                        "face_type": "single",
                        "width": 100,
                        "height": 100,
                    }
                ]
            }
        )
    )
    (tmp_path / "annotations.json").write_text(
        json.dumps(
            {
                "items": {
                    "base-0": {
                        "status": "clean",
                        "holes": [[0, 25, 50], [0, 75, 50], [0, 99, 99]],
                        "damage": [[0, 10, 10, 5, 5]],
                    }
                }
            }
        )
    )
    dataset = AnnotatedRectifiedDataset(tmp_path / "manifest.json", size=64)
    image, centers, provenance = dataset[0]
    assert image.shape == (3, 64, 64)
    assert provenance == "real-single"
    # The corner mark is outside the rectified face and is excluded;
    # the two in-face marks keep the pixel-center scaling.
    assert centers.shape == (2, 2)
    assert np.allclose(centers[0], [25 * 63 / 99, 50 * 63 / 99])
    assert np.allclose(centers[1], [75 * 63 / 99, 50 * 63 / 99])


def test_dihedral_arrow_transforms_centers_with_image():
    image = torch.zeros(3, 4, 4)
    image[:, 0, 1] = 1
    centers = torch.tensor([[1.0, 0.0]])
    turned, turned_centers = dihedral_arrow(image, centers, 1, False)
    assert torch.equal(turned, torch.rot90(image, 1, dims=[-2, -1]))
    assert np.allclose(turned_centers, [[0.0, 2.0]])

    flipped, flipped_centers = dihedral_arrow(image, centers, 0, True)
    assert torch.equal(flipped, torch.flip(image, dims=[-1]))
    assert np.allclose(flipped_centers, [[2.0, 0.0]])