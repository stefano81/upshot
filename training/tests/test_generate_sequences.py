"""Cumulative same-face sequence generator: hole history, exact
geometry, and the on-disk contract."""

import json
import math

import pytest
import torch

from data.generate_sequences import (
    END_COUNT,
    FACE_TYPES,
    HOLES_PER_END,
    build_sequence,
    write_sequence,
)
from data.synthetic import _apply_h, paint_sheet


def _small(face_type: str):
    """A fast fixture: the geometry is resolution-independent."""
    return build_sequence(
        face_type,
        canvas=256,
        rectified=128,
        face_size=256,
        spot_size=128,
    )


def test_holes_accumulate_across_ends() -> None:
    for face_type in FACE_TYPES:
        sequence = _small(face_type)
        assert len(sequence.ends) == END_COUNT
        assert [len(end.holes) for end in sequence.ends] == list(HOLES_PER_END)
        for index, end in enumerate(sequence.ends):
            assert len(end.new_holes) == 2
            assert end.holes[-2:] == end.new_holes
            if index:
                assert end.holes[:-2] == sequence.ends[index - 1].holes


def test_spot_homographies_map_source_rim_to_unit_rim() -> None:
    for face_type in FACE_TYPES:
        sequence = _small(face_type)
        if face_type == "single":
            centers = torch.tensor([[(256 - 1) / 2, (256 - 1) / 2]])
            rim = (256 - 1) / 2
        else:
            _, centers = paint_sheet(128, face_type)
            rim = (128 - 1) / 2
        for end in sequence.ends:
            for spot, photo_to_spot in enumerate(end.photo_to_spot):
                source_rim = centers[spot] + torch.tensor([rim, 0.0])
                photo_rim = _apply_h(
                    end.source_to_photo, source_rim.reshape(1, 2)
                )
                face_rim = _apply_h(photo_to_spot, photo_rim)
                assert torch.allclose(
                    face_rim, torch.tensor([[1.0, 0.0]]), atol=1e-4
                )


def test_camera_moves_only_slightly_between_ends() -> None:
    for face_type in FACE_TYPES:
        sequence = _small(face_type)
        centers = []
        for end in sequence.ends:
            to_photo = torch.linalg.inv(end.photo_to_spot[0])
            centers.append(_apply_h(to_photo, torch.tensor([[0.0, 0.0]]))[0])
        shifts = [
            float(torch.dist(previous, current))
            for previous, current in zip(centers, centers[1:])
        ]
        assert max(shifts) > 0.1, "the point of view must actually change"
        assert max(shifts) < 0.08 * 256, f"camera jump too large: {shifts}"


def test_rectified_outputs_cover_every_spot() -> None:
    for face_type in FACE_TYPES:
        sequence = _small(face_type)
        spot_count = 1 if face_type == "single" else 3
        for end in sequence.ends:
            assert end.photo.shape == (3, 256, 256)
            assert len(end.rectified) == spot_count
            for image in end.rectified:
                assert image.shape == (3, 128, 128)
                assert bool(torch.isfinite(image).all())


def test_write_sequence_contract(tmp_path) -> None:
    sequence = _small("vertical")
    out_dir = tmp_path / "vertical"
    write_sequence(sequence, out_dir)

    assert (out_dir / "end_0.png").is_file()
    assert (out_dir / "end_3.png").is_file()
    assert (out_dir / "end_3_spot_2_rectified.png").is_file()
    metadata = json.loads((out_dir / "sequence.json").read_text())
    assert metadata["face_type"] == "vertical"
    assert metadata["holes_per_end"] == list(HOLES_PER_END)
    assert len(metadata["holes"]) == END_COUNT
    assert len(metadata["photo_to_spot"]) == END_COUNT
    assert len(metadata["photo_to_spot"][0]) == 3

    with pytest.raises(FileExistsError):
        write_sequence(sequence, out_dir)
    write_sequence(sequence, out_dir, force=True)


def test_hole_positions_stay_on_the_face() -> None:
    for face_type in FACE_TYPES:
        sequence = _small(face_type)
        for end in sequence.ends:
            for hole in end.holes:
                assert math.hypot(hole.x, hole.y) < 0.8


def test_unknown_face_type_is_rejected() -> None:
    with pytest.raises(ValueError, match="unknown face type"):
        build_sequence("unknown")