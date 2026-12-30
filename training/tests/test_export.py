"""The export round-trip: a few-steps-trained tiny model converts
through the real path (checkpoint load → convert → write → reload →
validate), the artifact is a LiteRT flatbuffer, and the sidecar
describes the app-facing contract the Dart seam consumes."""

import json

import pytest
import torch

from arrow_engine.export import PEAK_THRESHOLD, STRIDE, export_checkpoint
from arrow_engine.loss import ArrowLoss
from arrow_engine.model import ArrowHeatmapNet
from data.synthetic import ArrowSynthetic


def test_export_round_trip(tmp_path) -> None:
    # A tiny fresh-trained model: width 0.25 at 64 px keeps the
    # conversion to seconds; a few real-loss steps make it a
    # genuinely trained artifact, not a random graph.
    torch.manual_seed(11)
    model = ArrowHeatmapNet(width=0.25)
    data = ArrowSynthetic(length=4, size=64, seed=5)
    loss_fn = ArrowLoss()
    optimizer = torch.optim.AdamW(model.parameters(), lr=1e-3)
    model.train()
    for step in range(4):
        image, centers = data[step % len(data)]
        heat, offset = model(image.unsqueeze(0))
        loss, _ = loss_fn(heat, offset, centers.unsqueeze(0), 64)
        optimizer.zero_grad()
        loss.backward()
        optimizer.step()

    checkpoint = tmp_path / "tiny.pt"
    torch.save(
        {"model": model.state_dict(), "epoch": 4, "val_loss": loss.item()},
        checkpoint,
    )
    artifact = tmp_path / "tiny.litert"

    sidecar = export_checkpoint(
        checkpoint,
        artifact,
        size=64,
        width=0.25,
        num_inputs=8,
        seed=3,
        peak_threshold=0.2,
    )

    # The artifact is a LiteRT flatbuffer.
    assert artifact.read_bytes()[4:8] == b"TFL3"

    # The sidecar describes the app-facing contract: NHWC input,
    # NCHW outputs at stride 2, decode parameters matching the Dart
    # port's constants.
    assert sidecar["input"]["shape"] == [1, 64, 64, 3]
    assert sidecar["input"]["layout"] == "nhwc"
    assert sidecar["outputs"]["heatmap"]["shape"] == [1, 1, 32, 32]
    assert sidecar["outputs"]["offset"]["shape"] == [1, 2, 32, 32]
    assert sidecar["decode"]["stride"] == STRIDE == 2
    assert sidecar["decode"]["peak_threshold"] == 0.2
    assert PEAK_THRESHOLD == 0.5  # the library default stays unchanged

    # Checkpoint provenance rides along.
    assert sidecar["provenance"]["epoch"] == 4
    assert sidecar["provenance"]["width"] == 0.25
    assert sidecar["provenance"]["params"] == sum(
        p.numel() for p in model.parameters()
    )

    # Validation ran on >= 8 inputs and passed within tolerance.
    assert sidecar["validation"]["inputs"] >= 8
    assert sidecar["validation"]["passed"] is True
    assert (
        sidecar["validation"]["max_abs_dev_heatmap"]
        <= sidecar["validation"]["tolerance"]
    )
    assert (
        sidecar["validation"]["max_abs_dev_offset"]
        <= sidecar["validation"]["tolerance"]
    )

    # The sidecar on disk is the returned dict.
    assert json.loads((tmp_path / "tiny.json").read_text()) == sidecar


def test_export_refuses_too_few_validation_inputs(tmp_path) -> None:
    checkpoint = tmp_path / "unused.pt"

    with pytest.raises(ValueError, match="at least 8"):
        export_checkpoint(checkpoint, tmp_path / "out.litert", num_inputs=3)

    assert not (tmp_path / "out.litert").exists()
