"""Task A comparison harness: scale, decode parity and head shapes.

The heavy DINO/AnyUp downloads are intentionally not exercised here;
these tests pin the contracts that must hold before a long run starts.
"""

import pickle

import pytest
import torch

from arrow_engine.loss import ArrowLoss
from data.synthetic import ArrowScaleSynthetic, recognition_resolution_px
from experiments.task_a_comparison import (
    CachedTensorDataset,
    FoundationHeatmapNet,
    PCAProjector,
    decode_peaks,
    forward_batch,
    match_counts,
    predict_at_input_size,
    resize_for_inference,
    scale_aware_arrow_loss,
    sigma_for_provenance,
)


def test_recognition_resolution_matches_app_contract():
    # recognitionResolution() in lib/recognition/engine.dart
    assert recognition_resolution_px(40) == 512
    assert recognition_resolution_px(60) == 516
    assert recognition_resolution_px(80) == 688
    assert recognition_resolution_px(122) == 1049


def test_resize_for_inference_uses_cubic_up_and_bilinear_down():
    image = torch.rand(3, 8, 8)
    up = resize_for_inference(image, 16)
    down = resize_for_inference(image, 4)
    assert up.shape == (3, 16, 16)
    assert down.shape == (3, 4, 4)
    assert float(up.min()) >= 0 and float(up.max()) <= 1
    assert torch.equal(resize_for_inference(image, 8), image)


def test_predict_at_input_size_maps_points_back_to_the_source_frame():
    class Peak(torch.nn.Module):
        def forward(self, x):
            side = x.shape[-1] // 2
            heat = torch.zeros(1, 1, side, side)
            heat[0, 0, side // 2, side // 2] = 1.0
            return heat, torch.zeros(1, 2, side, side)

    image = torch.rand(3, 512, 512)
    ((x, y, confidence),) = predict_at_input_size(Peak(), image, 1024)
    # Cell (256, 256) at stride 2 is (513, 513) in the 1024 frame,
    # which maps back to (256.5, 256.5) in the 512 frame.
    assert x == pytest.approx(256.5)
    assert y == pytest.approx(256.5)
    assert confidence == pytest.approx(1.0)


def test_scale_synthetic_reproduces_native_then_downscale_path():
    dataset = ArrowScaleSynthetic(length=10, seed=7)
    seen = set()
    for index in range(len(dataset)):
        image, centers, provenance = dataset[index]
        assert image.shape == (3, 512, 512)
        assert image.dtype == torch.float32
        assert 0.0 <= image.min() <= image.max() <= 1.0
        assert centers.shape[1] == 2
        assert ((centers >= 0) & (centers <= 511)).all()
        seen.add(provenance)
        # The same index regenerates exactly, so feature caches are stable.
        again = dataset[index]
        assert torch.equal(image, again[0])
        assert torch.equal(centers, again[1])
        assert provenance == again[2]
    assert seen <= {
        "synthetic-40cm",
        "synthetic-60cm",
        "synthetic-80cm",
        "synthetic-122cm",
        "synthetic-spot20cm",
    }


def test_scale_synthetic_can_target_each_face():
    for face in ("40", "60", "80", "122", "spot20"):
        dataset = ArrowScaleSynthetic(length=1, faces=(face,), seed=3)
        _, _, provenance = dataset[0]
        assert provenance == f"synthetic-{face}cm"


def test_sigma_tracks_deployed_hole_radius():
    # hole diameter at 512 = 512*9.3/face_mm; sigma = radius in cells.
    assert abs(sigma_for_provenance("synthetic-40cm") - 11.904 / 4) < 1e-6
    assert abs(sigma_for_provenance("synthetic-122cm") - 3.895 / 4) < 0.01
    assert abs(sigma_for_provenance("synthetic-spot20cm") - 23.808 / 4) < 1e-6
    # Proxy labels have no physical scale and keep the shipped default.
    assert sigma_for_provenance("proxy-v6-fletching") == 2.5


def test_decode_matches_dart_local_max_and_offset_contract():
    grid = 8
    heat = torch.zeros(grid, grid)
    offset = torch.zeros(2, grid, grid)
    # Lone peak with a sub-cell offset.
    heat[3, 5] = 0.9
    offset[0, 3, 5] = 0.25
    offset[1, 3, 5] = -0.25
    # Plateau: both cells fire, as in the Dart >= local-max semantics.
    heat[6, 1] = 0.7
    heat[6, 2] = 0.7
    # Border peak is not suppressed by zero padding.
    heat[0, 0] = 0.6
    # A cell under a stronger neighbor does not fire.
    heat[2, 2] = 0.8
    heat[2, 3] = 0.9

    detections = decode_peaks(heat, offset, threshold=0.5)
    assert len(detections) == 5
    assert (11.5, 6.5) in {(round(x, 1), round(y, 1)) for x, y, _ in detections}
    # No research-only NMS: nearby distinct peaks both survive.
    assert sum(1 for _, _, c in detections if abs(c - 0.7) < 1e-6) == 2


def test_decode_does_not_apply_research_only_bounds_rejection():
    heat = torch.zeros(8, 8)
    offset = torch.zeros(2, 8, 8)
    heat[0, 0] = 0.9
    offset[:, 0, 0] = 100.0
    detections = decode_peaks(heat, offset, threshold=0.5)
    assert len(detections) == 1
    assert detections[0][0] > 16


def test_foundation_head_shapes_and_upsampling():
    model = FoundationHeatmapNet(in_channels=64)
    low = torch.randn(2, 64, 36, 36)
    heat, offset = model(low)
    assert heat.shape == (2, 1, 256, 256)
    assert offset.shape == (2, 2, 256, 256)
    assert (heat >= 0).all() and (heat <= 1).all()

    high = torch.randn(2, 64, 256, 256)
    heat_high, offset_high = model(high)
    assert heat_high.shape == (2, 1, 256, 256)
    assert offset_high.shape == (2, 2, 256, 256)


def test_pca_projector_shapes_batched_and_unbatched():
    projector = PCAProjector(
        mean=torch.zeros(1, 8),
        components=torch.randn(3, 8),
    )
    single = projector.transform(torch.randn(8, 4, 5))
    batch = projector.transform(torch.randn(2, 8, 4, 5))
    assert single.shape == (3, 4, 5)
    assert batch.shape == (2, 3, 4, 5)


def test_scale_aware_loss_matches_arrow_loss_for_proxy_labels():
    torch.manual_seed(0)
    heat = torch.rand(1, 1, 256, 256, requires_grad=True)
    offset = torch.randn(1, 2, 256, 256, requires_grad=True)
    centers = torch.tensor([[[100.0, 120.0], [300.0, 280.0]]])
    expected, _ = ArrowLoss(sigma_cells=2.5)(
        heat, offset, centers, 512
    )
    actual, _ = scale_aware_arrow_loss(
        heat, offset, centers, 512, ["proxy-v6-fletching"]
    )
    assert torch.allclose(actual, expected, atol=1e-6)


def test_forward_batch_targets_original_pixels_for_lowres_features():
    # DINO-bilinear features are 36×36, but centers and the loss target
    # still live in the original 512-px image frame.
    torch.manual_seed(0)
    model = FoundationHeatmapNet()
    features = torch.randn(2, 64, 36, 36)
    centers = torch.tensor(
        [
            [[100.0, 120.0], [300.0, 280.0]],
            [[200.0, 220.0], [400.0, 360.0]],
        ]
    )
    batch = (features, centers, ["synthetic-40cm", "synthetic-122cm"])
    loss, parts = forward_batch(
        model, "dino-bilinear", batch, "cpu", True, target_size=512
    )
    assert loss.requires_grad
    assert float(loss.detach()) > 0
    assert parts["heatmap"] > 0


def test_matcher_is_global_greedy_not_truth_order():
    # The closest pair is truth 1 → pred 1; taking truth 0's nearest first
    # would steal it. Global greedy must match the pair, then truth 0.
    predictions = [
        (0.0, 0.0, 0.9),
        (10.0, 0.0, 0.8),
        (30.0, 0.0, 0.7),
    ]
    truth = torch.tensor([[9.0, 0.0], [30.0, 0.0]])
    tp, fp, fn, distances = match_counts(predictions, truth, tolerance_px=2.0)
    assert (tp, fp, fn) == (2, 1, 0)
    assert sorted(round(d, 3) for d in distances) == [0.0, 1.0]


def test_matcher_ignores_collate_padding():
    # collate_arrow pads shorter center lists with (-1, -1). Padding is
    # a batch slot, not a missed hole; counting it made recall depend on
    # the other images' hole counts in the same batch.
    predictions = [(0.0, 0.0, 0.9)]
    truth = torch.tensor([[0.0, 0.0], [-1.0, -1.0], [-1.0, -1.0]])
    tp, fp, fn, distances = match_counts(predictions, truth, tolerance_px=1.0)
    assert (tp, fp, fn) == (1, 0, 0)
    assert distances == [0.0]

def test_cached_tensor_dataset_loads_a_plain_tensor_cache(tmp_path):
    path = tmp_path / "cache.pt"
    torch.save(
        {
            "train": {
                "images": torch.zeros(2, 3, 8, 8, dtype=torch.uint8),
                "centers": [torch.tensor([[1.0, 2.0]]), torch.zeros(0, 2)],
            }
        },
        path,
    )

    dataset = CachedTensorDataset(path, "train")

    image, centers, provenance = dataset[0]
    assert image.shape == (3, 8, 8) and image.dtype == torch.float32
    assert centers.tolist() == [[1.0, 2.0]]
    assert provenance == "proxy"


class _Payload:
    pass


def test_cached_tensor_dataset_refuses_arbitrary_pickled_objects(tmp_path):
    path = tmp_path / "cache.pt"
    torch.save({"train": {"images": _Payload(), "centers": []}}, path)

    with pytest.raises(pickle.UnpicklingError):
        CachedTensorDataset(path, "train")
