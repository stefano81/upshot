import torch

from data.zoom_augment import ZoomedArrowDataset, zoom_window


def _dot_image(x: int, y: int, size: int = 64) -> torch.Tensor:
    image = torch.zeros(3, size, size)
    image[:, y - 1 : y + 2, x - 1 : x + 2] = 1.0
    return image


def test_zoom_keeps_labels_on_their_dot():
    image = _dot_image(40, 24)
    centers = torch.tensor([[40.0, 24.0], [5.0, 5.0]])
    crop, kept = zoom_window(image, centers, 2.0, 40.0, 24.0)
    assert crop.shape == image.shape
    assert len(kept) == 1  # the far label falls outside the window
    x, y = (round(float(v)) for v in kept[0])
    assert crop[0, y, x] > 0.9
    # the dot is now twice as wide
    assert float((crop[0, y] > 0.5).sum()) >= 5


def test_unit_zoom_is_identity():
    image = _dot_image(30, 30)
    centers = torch.tensor([[30.0, 30.0]])
    crop, kept = zoom_window(image, centers, 1.0, 32.0, 32.0)
    assert torch.allclose(crop, image, atol=1e-4)
    assert torch.allclose(kept, centers)


def test_dataset_zoomed_labels_stay_in_bounds():
    class Base(torch.utils.data.Dataset):
        def __len__(self):
            return 2

        def __getitem__(self, index):
            return _dot_image(20, 40), torch.tensor([[20.0, 40.0]]), "real-single"

    data = ZoomedArrowDataset(Base(), max_zoom=2.5, share=1.0, seed=3)
    for i in range(20):
        image, centers, _ = data[i % 2]
        assert image.shape == (3, 64, 64)
        assert ((centers >= 0) & (centers <= 63)).all()
        for x, y in centers.tolist():
            assert image[0, round(y), round(x)] > 0.5
