"""The Task-B regression head's export round-trip: checkpoint load →
LiteRT conversion → reload → sidecar contract."""

import json

import torch

from data.synthetic import RimSynthetic
from rim_estimator.coordinate_head import RegressionLoss, RimRegressionNet
from rim_estimator.export import export_checkpoint


def test_rim_export_round_trip(tmp_path) -> None:
    torch.manual_seed(11)
    model = RimRegressionNet(width=0.25, hidden=16)
    data = RimSynthetic(length=4, canvas=64, seed=5)
    loss_fn = RegressionLoss()
    optimizer = torch.optim.AdamW(model.parameters(), lr=1e-3)
    model.train()
    for step in range(4):
        image, keypoints = data[step % len(data)]
        loss, _ = loss_fn(model(image.unsqueeze(0)), keypoints.unsqueeze(0))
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
        hidden=16,
        num_inputs=8,
        seed=3,
    )

    assert artifact.read_bytes()[4:8] == b"TFL3"
    assert sidecar["input"]["shape"] == [1, 64, 64, 3]
    assert sidecar["input"]["layout"] == "nhwc"
    assert sidecar["output"]["shape"] == [1, 4, 2]
    assert sidecar["output"]["order"] == "top, right, bottom, left"
    assert sidecar["provenance"]["epoch"] == 4
    assert sidecar["provenance"]["params"] == sum(
        p.numel() for p in model.parameters()
    )
    assert sidecar["validation"]["inputs"] >= 8
    assert sidecar["validation"]["passed"] is True
    assert (
        sidecar["validation"]["max_abs_dev"]
        <= sidecar["validation"]["tolerance"]
    )
    assert json.loads((tmp_path / "tiny.json").read_text()) == sidecar