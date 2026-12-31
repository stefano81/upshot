from __future__ import annotations

import json
from pathlib import Path

import pytest
from PIL import Image

from tools.annotation_dart_pack import export, pad_to_engine


def test_the_padded_view_centre_is_the_engine_centre() -> None:
    assert pad_to_engine(319.5, 640, 1.25, 512) == pytest.approx(255.5)


def test_a_point_at_the_rim_maps_to_the_engine_border() -> None:
    # The rim is 1/1.25 of the padded half-width from the centre.
    centre, half = 319.5, 319.5
    rim = centre + half / 1.25
    assert pad_to_engine(rim, 640, 1.25, 512) == pytest.approx(511)
    assert pad_to_engine(centre - half / 1.25, 640, 1.25, 512) == pytest.approx(0)


def test_export_keeps_ok_spots_and_drops_holes_outside_the_engine_frame(
    tmp_path: Path,
) -> None:
    engine = tmp_path / "a.engine.png"
    Image.new("RGB", (512, 512)).save(engine)
    item = {
        "id": "a-spot0",
        "path": str(tmp_path / "a-spot0.png"),
        "engine_path": str(engine),
        "engine_size": 512,
        "width": 640,
        "height": 640,
        "pad_scale": 1.25,
        "layout": "3spot-triangular",
        "source_id": "a",
        "spot": 0,
    }
    other = {**item, "id": "b-spot0"}
    (tmp_path / "manifest.json").write_text(
        json.dumps({"kind": "hole-eval", "items": [item, other]})
    )
    (tmp_path / "annotations.json").write_text(
        json.dumps(
            {
                "items": {
                    # centre, a hole inside the engine frame, one beyond it
                    "a-spot0": {
                        "status": "ok",
                        "holes": [[0, 319.5, 319.5], [0, 400.0, 319.5], [0, 5.0, 5.0]],
                    },
                    "b-spot0": {"status": "skip", "holes": [[0, 319.5, 319.5]]},
                }
            }
        )
    )

    counts = export(tmp_path / "manifest.json", tmp_path / "pack")

    assert counts == {"spots": 1, "holes": 2, "outside_image": 1, "inside_rim": 2}
    pack = json.loads((tmp_path / "pack" / "manifest.json").read_text())
    assert [i["id"] for i in pack["items"]] == ["a-spot0"]
    assert pack["items"][0]["face_type"] == "3spot-triangular"
    assert pack["items"][0]["holes_px"][0] == pytest.approx([255.5, 255.5])
    assert (tmp_path / "pack" / "a-spot0.png").exists()
