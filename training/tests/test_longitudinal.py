"""Longitudinal rounds: cumulative holes, exact alignment labels,
continuity links and whole-round splits."""

import json

import pytest
import torch

from data.generate_sequences import FACE_TYPES
from data.longitudinal import (
    build_round,
    generate_dataset,
    make_round_spec,
    split_for,
    write_round,
)
from data.synthetic import _apply_h, paint_sheet


def _spec(
    face_type: str,
    *,
    seed: int = 1,
    ends: int = 4,
    holes: int = 2,
    damage: bool = True,
):
    return make_round_spec(
        face_type,
        0,
        "train",
        seed=seed,
        end_count=ends,
        holes_per_end=holes,
        canvas=128,
        damage=damage,
    )


def _small_round(face_type: str, *, seed: int = 1, damage: bool = True):
    return build_round(
        _spec(face_type, seed=seed, damage=damage),
        canvas=128,
        rectified=64,
        face_size=128,
        spot_size=64,
    )


def test_round_starts_empty_and_accumulates() -> None:
    for face_type in FACE_TYPES:
        round_ = _small_round(face_type, damage=False)
        assert [len(end.holes) for end in round_.ends] == [0, 2, 4, 6]
        assert round_.ends[0].new_holes == []
        for index, end in enumerate(round_.ends):
            assert len(end.new_holes) == (0 if index == 0 else 2)
            if index:
                assert end.holes[:-2] == round_.ends[index - 1].holes
                assert end.holes[-2:] == end.new_holes


def test_every_face_has_alignment_and_hole_labels() -> None:
    for face_type in FACE_TYPES:
        round_ = _small_round(face_type)
        spot_count = 1 if face_type == "single" else 3
        for end in round_.ends:
            assert end.photo.shape == (3, 128, 128)
            assert end.source_to_photo.shape == (3, 3)
            assert len(end.spots) == spot_count
            assert sum(len(spot.holes) for spot in end.spots) == len(end.holes)
            for spot in end.spots:
                assert spot.rectified.shape == (3, 64, 64)
                assert spot.photo_to_spot.shape == (3, 3)
                assert spot.rim_keypoints_px.shape == (4, 2)
                assert bool(torch.isfinite(spot.rim_keypoints_px).all())
                assert bool(
                    ((spot.rim_keypoints_px >= -1) & (spot.rim_keypoints_px <= 128))
                    .all()
                )


def test_photo_to_spot_round_trip_matches_source_rim() -> None:
    for face_type in FACE_TYPES:
        round_ = _small_round(face_type, damage=False)
        if face_type == "single":
            centers = torch.tensor([[(128 - 1) / 2, (128 - 1) / 2]])
            rim = (128 - 1) / 2
        else:
            _, centers = paint_sheet(64, face_type)
            rim = (64 - 1) / 2
        for end in round_.ends:
            for spot in end.spots:
                source_rim = centers[spot.spot] + torch.tensor([rim, 0.0])
                photo_rim = _apply_h(
                    end.source_to_photo, source_rim.reshape(1, 2)
                )
                face_rim = _apply_h(spot.photo_to_spot, photo_rim)
                assert torch.allclose(
                    face_rim, torch.tensor([[1.0, 0.0]]), atol=1e-4
                )


def test_rounds_are_diverse_but_ends_share_a_face() -> None:
    first = _small_round("single", seed=1, damage=False)
    second = _small_round("single", seed=2, damage=False)
    assert first.ends[-1].holes != second.ends[-1].holes
    assert not torch.allclose(first.ends[0].photo, second.ends[0].photo)
    # Within a round, the baseline and later ends are the same face:
    # the cumulative history is a strict prefix, not a fresh layout.
    assert first.ends[-1].holes[:-2] == first.ends[-2].holes


def test_whole_round_splits() -> None:
    assert [split_for(index, 5) for index in range(5)] == [
        "train",
        "train",
        "train",
        "val",
        "test",
    ]
    # Growing the training set must not move the established val/test
    # rounds into train.
    assert split_for(10, 42) == "val"
    assert split_for(11, 42) == "test"
    assert split_for(12, 42) == "train"
    assert split_for(41, 42) == "train"
    with pytest.raises(ValueError, match="at least 3 rounds"):
        split_for(0, 2)


def test_dataset_manifest_samples_and_continuity(tmp_path) -> None:
    out = tmp_path / "dataset"
    manifest = generate_dataset(
        out=out,
        faces=("single", "vertical"),
        rounds=3,
        ends=3,
        holes_per_end=2,
        seed=7,
        canvas=128,
        rectified=64,
        face_size=128,
        spot_size=64,
        damage=False,
    )
    assert len(manifest["rounds"]) == 6
    assert manifest["sample_count"] == 9 + 27
    assert (out / "manifest.json").is_file()

    samples = [
        json.loads(line)
        for line in (out / "samples.jsonl").read_text().splitlines()
    ]
    assert len(samples) == 36
    by_id = {sample["sample_id"]: sample for sample in samples}
    splits_by_round = {}
    for sample in samples:
        assert (out / sample["image"]).is_file()
        assert (out / sample["photo"]).is_file()
        assert len(sample["hole_centers_px"]) == len(sample["holes"])
        splits_by_round.setdefault(sample["round_id"], set()).add(sample["split"])
        if sample["end_index"]:
            previous = by_id[sample["previous_sample_id"]]
            assert previous["round_id"] == sample["round_id"]
            assert previous["spot"] == sample["spot"]
            assert previous["end_index"] == sample["end_index"] - 1
        else:
            assert sample["previous_sample_id"] is None
    assert {next(iter(splits)) for splits in splits_by_round.values()} == {
        "train",
        "val",
        "test",
    }
    assert all(len(splits) == 1 for splits in splits_by_round.values())


def test_write_round_refuses_to_clobber(tmp_path) -> None:
    round_ = _small_round("single", damage=False)
    write_round(round_, tmp_path)
    assert (tmp_path / "single" / "round_000" / "sequence.json").is_file()
    with pytest.raises(FileExistsError):
        write_round(round_, tmp_path)
    write_round(round_, tmp_path, force=True)