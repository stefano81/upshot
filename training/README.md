# Training

The learned engines for the two recognition tasks — **task B**
(alignment: photo → face homography) and **task A** (hole
detection on the rectified face) — their synthetic scene
generators, losses, and the export stack that turns checkpoints
into on-device LiteRT artifacts.

The plan, the ship gates, and the current status live in
[docs/TRAINING.md](../docs/TRAINING.md): task A is shipped as a
highly experimental fourth engine (synthetic-trained, off by
default); task B is contingency, waiting on the consented corpus
the app collects. This folder is the code.

## Layout

```
training/
  arrow_engine/   task A: model, loss, export (PyTorch → litert-torch)
  data/           the synthetic scene generators + pool ingestion
  common/         shared training code: the TinyFpn backbone,
                  augmentation, the trainer loop
  tests/          pytest — the same suite CI runs
```

## Running

```sh
uv sync
uv run python -m pytest tests/ -q
```

Training itself runs on the developer's machine, never on GitHub
Actions — [training-ci.yml](../.github/workflows/training-ci.yml)
runs the tests only. The repo's compute stays free, and the corpus
and photos stay local (the recognition debugging protocol:
`debug_photos/` in, numbers and user-verified overlays out).
