"""Real-base discovery and composition, using synthetic stand-ins.

No private photo is read here: the tests build tiny fake calibration
artifacts in a temporary directory.
"""

import json
import random

import numpy as np
import torch
from PIL import Image

from data.longitudinal import build_round, make_round_spec
from data.real_bases import (
    RealBaseLibrary,
    _median_residual,
    discover_real_bases,
    load_base_annotations,
    make_real_base,
)
from data.synthetic import paint_face


def _write_image(path, color, size=32) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    array = np.zeros((size, size, 3), dtype=np.uint8)
    array[:, :] = color
    Image.fromarray(array).save(path)


def _fake_library(root, count=3, size=32) -> RealBaseLibrary:
    singles = []
    for index in range(count):
        path = root / f"single_{index}" / "02_rectified.png"
        _write_image(path, (index * 60, 255 - index * 60, 80), size)
        # A high-frequency mark so the residual carries real texture.
        array = np.asarray(Image.open(path)).copy()
        array[size // 4 : 3 * size // 4, size // 4 : 3 * size // 4] = (
            255 - index * 60,
            index * 60,
            180,
        )
        Image.fromarray(array).save(path)
        singles.append(path)
    sheets = []
    for index in range(count):
        paths = []
        for spot in range(3):
            path = root / f"sheet_{index}" / f"spot{spot}" / "02_rectified.png"
            _write_image(path, (40 + index * 40, 90 + spot * 30, 160), size)
            paths.append(path)
        sheets.append(tuple(paths))
    return RealBaseLibrary(single=tuple(singles), sheets=tuple(sheets))


def test_discovery_reads_calibration_artifacts(tmp_path) -> None:
    single = tmp_path / "single_a" / "02_rectified.png"
    _write_image(single, (10, 20, 30))
    (tmp_path / "single_a" / "03_run.txt").write_text(
        "hole diameter: 11.9 px\n"
    )

    logged = tmp_path / "single_b" / "02_rectified.png"
    _write_image(logged, (40, 50, 60))
    logs = tmp_path / "new-photos-stats"
    logs.mkdir()
    (logs / "calib-b.txt").write_text(
        "hole diameter: 11.9 px\n"
        "wrote debug_out/single_b/02_rectified.png\n"
    )

    for spot in range(3):
        _write_image(
            tmp_path / "sheet_a" / f"spot{spot}" / "02_rectified.png",
            (1, 2, 3),
        )

    library = discover_real_bases(tmp_path)
    assert library.single == tuple(sorted([single, logged]))
    assert len(library.sheets) == 1
    assert library.counts() == {"single": 2, "spots": 0, "sheets": 1}


def test_real_base_adds_texture_inside_the_face(tmp_path) -> None:
    library = _fake_library(tmp_path)
    base, centers, rim, source_size, spot_count = make_real_base(
        library,
        "single",
        face_size=32,
        spot_size=32,
        rng=random.Random(3),
        subset=3,
    )
    assert base.shape == (3, 32, 32)
    assert centers is None
    assert rim == 15.5
    assert source_size == (32, 32)
    assert spot_count == 1
    # The real high-frequency residual is added to the exact synthetic
    # geometry, not blended over it.
    assert not torch.allclose(base, paint_face(32))


def test_sheet_base_has_per_spot_geometry(tmp_path) -> None:
    library = _fake_library(tmp_path)
    base, centers, rim, source_size, spot_count = make_real_base(
        library,
        "vertical",
        face_size=32,
        spot_size=32,
        rng=random.Random(4),
        subset=2,
    )
    assert base.shape[0] == 3
    assert centers is not None and centers.shape == (3, 2)
    assert rim == 15.5
    assert source_size == (base.shape[2], base.shape[1])
    assert spot_count == 3
    assert bool(torch.isfinite(base).all())


def test_longitudinal_round_can_use_real_bases(tmp_path) -> None:
    library = _fake_library(tmp_path)
    for face_type in ("single", "vertical", "triangular"):
        spec = make_round_spec(
            face_type,
            0,
            "train",
            seed=5,
            end_count=2,
            holes_per_end=1,
            canvas=128,
            damage=False,
        )
        round_ = build_round(
            spec,
            canvas=128,
            rectified=64,
            face_size=32,
            spot_size=32,
            base_mode="real",
            real_bases=library,
            real_subset=2,
        )
        assert [len(end.holes) for end in round_.ends] == [0, 1]
        assert len(round_.ends[0].spots) == (1 if face_type == "single" else 3)
        assert bool(torch.isfinite(round_.ends[1].photo).all())


def test_real_mode_requires_a_library() -> None:
    spec = make_round_spec(
        "single",
        0,
        "train",
        seed=1,
        end_count=2,
        holes_per_end=1,
        canvas=64,
    )
    try:
        build_round(spec, canvas=64, rectified=32, face_size=32, base_mode="real")
    except ValueError as error:
        assert "needs a discovered library" in str(error)
    else:
        raise AssertionError("real mode without a library must fail")


def test_real_and_synthetic_arms_share_geometry(tmp_path) -> None:
    """The A/B control: only texture may differ between the arms."""
    library = _fake_library(tmp_path)
    for face_type in ("single", "vertical", "triangular"):
        spec = make_round_spec(
            face_type,
            0,
            "train",
            seed=11,
            end_count=3,
            holes_per_end=2,
            canvas=128,
            damage=True,
        )
        painted = build_round(
            spec,
            canvas=128,
            rectified=64,
            face_size=32,
            spot_size=32,
            base_mode="synthetic",
        )
        real = build_round(
            spec,
            canvas=128,
            rectified=64,
            face_size=32,
            spot_size=32,
            base_mode="real",
            real_bases=library,
            real_subset=2,
        )
        for painted_end, real_end in zip(painted.ends, real.ends):
            assert painted_end.holes == real_end.holes
            assert painted_end.new_holes == real_end.new_holes
            assert torch.allclose(
                painted_end.source_to_photo, real_end.source_to_photo
            )
            for painted_spot, real_spot in zip(
                painted_end.spots, real_end.spots
            ):
                assert torch.allclose(
                    painted_spot.photo_to_spot, real_spot.photo_to_spot
                )


def test_load_base_annotations_keeps_only_clean(tmp_path) -> None:
    image = tmp_path / "base.png"
    _write_image(image, (1, 2, 3))
    path = tmp_path / "annotations.jsonl"
    path.write_text(
        json.dumps(
            {
                "image": str(image),
                "status": "clean",
                "holes": [[0, 4, 5]],
                "damage": [],
                "width": 32,
                "height": 32,
            }
        )
        + "\n"
        + json.dumps(
            {
                "image": str(image),
                "status": "unreviewed",
                "holes": [[0, 6, 7]],
                "damage": [],
                "width": 32,
                "height": 32,
            }
        )
        + "\n"
    )
    annotations = load_base_annotations(path)
    assert list(annotations) == [str(image.resolve())]
    assert annotations[str(image.resolve())]["holes"] == [[0, 4, 5]]


def test_median_residual_masks_annotated_holes(tmp_path) -> None:
    clean_path = tmp_path / "clean.png"
    holed_path = tmp_path / "holed.png"
    _write_image(clean_path, (80, 90, 100))
    _write_image(holed_path, (80, 90, 100))
    # A bright synthetic "hole" in one base.
    array = np.asarray(Image.open(holed_path)).copy()
    array[12:21, 12:21] = (255, 255, 255)
    Image.fromarray(array).save(holed_path)

    annotations = {
        str(holed_path.resolve()): {
            "holes": [[0, 16, 16]],
            "damage": [],
            "width": 32,
            "height": 32,
        }
    }
    residual = _median_residual(
        [clean_path, holed_path],
        32,
        random.Random(0),
        subset=2,
        hole_radius_px=2,
        annotations=annotations,
    )
    # Only the annotated base is used, and its marked hole is excluded.
    assert bool((residual[:, 16, 16] == 0).all())
