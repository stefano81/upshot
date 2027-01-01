# Training — the two on-device nets

Dev-time training for upshot's two learned recognition tasks
(docs/TRAINING.md, tasks A and B). Nothing here ships in the app:
the trained model exports to LiteRT and is served by the Flutter
side (`flutter_litert`); this folder owns the architectures, the
data preparation and the training runs.

## Status

Task A (hole detection on the rectified face) is **shipped as a
highly experimental fourth engine** since 2026-12-21 —
synthetic-trained, off by default, user-selectable, never
auto-chosen (`assets/models/taska2.litert` via `LearnedArrowEngine`,
decoding behind an injectable inference seam). Task B (alignment)
is contingency, waiting on the consented corpus.

The data layer: the synthetic generator (`data/synthetic.py` — the
Dart `paintFace` promoted, exact labels by construction for both
tasks; the rim labels are the warped rim's photo-frame extremes —
the manual-tap convention, single faces since 2026-12-21 and sheet
spots since 2026-12-22, after the step-1 transfer test showed
face-frame labels teach rotation hallucination), the
external-pool adapter (`data/external.py` — fletching shift,
arrow-anchored radius, eccentricity gate, provenance), the v2
zone-nest seed (`data/zone_seed.py` — the nested zone boxes'
outermost box as the rim-keypoint source, usability gates plus a
10-zone type check, provenance) and the target-bbox seed
(`data/bbox_seed.py` — single-target-box pools, the box's edge
midpoints as rim keypoints, deduplicated to scenes by source stem,
provenance).

```
uv sync                                # creates .venv, pins uv.lock
uv run python -m pytest tests/ -q      # the unit tests
uv run ruff check .                     # correctness lint (CI runs it too)
uv run python -m arrow_engine.model    # the model smokes
uv run python -m rim_estimator.model
```

The external-pool and zone-seed tests run against synthetic COCO
fixtures; the real-pool smokes are env-gated and skip silently
elsewhere:

```
UPSHOT_EXTERNAL_COCO=/path/to/pool uv run python -m pytest tests/test_external.py -q
UPSHOT_ZONE_COCO=/path/to/v2-coco uv run python -m pytest tests/test_zone_seed.py -q
UPSHOT_BBOX_COCO=/path/to/bbox-coco uv run python -m pytest tests/test_bbox_seed.py -q
```

## Same-face end sequences

`data/generate_sequences.py` builds deterministic four-end sequences for
temporal hole detection: one fixed face, cumulative holes (2 → 4 → 6 →
8), and small camera-pose changes. It covers the 40 cm single face,
vertical 3-spot and triangular 3-spot.

```
uv run python -m data.generate_sequences
# -> data/generated/{single,vertical,triangular}/
```

Each face directory holds `end_N.png`, per-spot rectified images and
`sequence.json` (cumulative/new holes plus the exact homographies).
The generator refuses to overwrite a non-empty output directory unless
`--force` is passed.

### Longitudinal practice rounds

`data/longitudinal.py` scales that idea into a training dataset: several
seeded practice rounds per face, each starting empty and accumulating
holes over seven ends. Across rounds it varies hole layout, base
perspective, lighting, background and static wear; within a round the
camera moves only slightly. The default is 42 rounds per face
(about 300 MB). Splits are whole rounds — rounds 10 and 11 per face
are validation and test, so adding training rounds never moves an
evaluated face into train and a face never leaks across splits.

```
uv run python -m data.longitudinal
# -> data/generated/longitudinal/
```

The output carries `manifest.json`, `samples.jsonl` (one alignment /
detection sample per end and spot, with `previous_sample_id` continuity
links) and per-round `sequence.json` files with cumulative holes, rim
keypoints and exact homographies. `data/longitudinal_dataset.py`
exposes one split for Task A (`LongitudinalArrowDataset`: rectified
image + hole centers) and Task B (`LongitudinalRimDataset`: photo +
normalized rim keypoints), both as `(image, labels, provenance)`. Use
`--rounds`, `--ends`, `--holes-per-end`, `--faces` and `--seed` to
size or reproduce a generation run.

`--base real` swaps the painted bases for local real-photo texture:
the generator discovers calibrated rectifications under `debug_out/`
and adds their median high-frequency residual to the exact synthetic
geometry. `--real-texture-scale` controls the texture strength. Source
photos, private filenames and generated datasets stay local; only the
generator code is committed. The library classifies 10-zone faces vs
5-zone spots from the rectified image's outer ring, so zoomed 20 cm
spots become individual texture bases rather than fake sheets. A
local, gitignored `debug_out/real_base_overrides.json`
(`{"exclude_sheets": [...]}`) records source-specific sheet exclusions.
The base, damage, and camera/hole RNG
streams are separate, so a synthetic and a real-texture run with the
same seed share identical holes, camera paths and backgrounds — a
controlled A/B for the recognition model. Generate both at the
training resolution, then point `LongitudinalArrowDataset` at each
root:

```
uv run python -m data.longitudinal --base synthetic --no-damage \
  --rectified 512 --spot-size 512 --out data/generated/ab-painted
uv run python -m data.longitudinal --base real --no-damage \
  --rectified 512 --spot-size 512 --out data/generated/ab-real
```

Pass `--base-annotations` with the annotator's JSONL export to use
only bases marked clean and exclude their marked holes/damage from
the residual median:

```
uv run python -m data.longitudinal --base real --no-damage \
  --base-annotations ../debug_out/annotation/bases/annotations.jsonl \
  --rectified 512 --spot-size 512 --out data/generated/ab-real-masked
```

## Local annotation

`tools/annotation_pack.py` builds two local packs, and
`tools/annotate.py` serves a browser annotator on 127.0.0.1. The
base-audit pack reviews every real base (clean/reject plus ghost
holes). The eval pack pre-loads the high-precision proxy centers and
shows the denser proxy as click-to-accept suggestions. The historical
`eval-a4` pack differs from the bases by source id, but not by
photograph: 15 of its 34 items were rectified from a photo that also
appears in the bases pack. `tools/photo_disjoint.py` lists them by
content hash and builds the default clean pack; the eval experiments
refuse to run on an overlapping pack unless given
`--allow-shared-photos`. Manifests now carry `photo_path` and
`photo_sha256`, and split/bootstrap grouping uses that photo identity
when present.

```
uv run python -m tools.annotation_pack bases \
  --out ../debug_out/annotation/bases
uv run python -m tools.annotation_pack eval \
  --out ../debug_out/annotation/eval
uv run python -m tools.annotation_pack taskb \
  --out ../debug_out/annotation/taskb
uv run python -m tools.annotate \
  ../debug_out/annotation/bases/manifest.json
```

Build the photo-disjoint eval pack used by the experiments (and its
Dart harness subsets) from the reviewed `eval-a4` pack:

```
uv run python -m tools.photo_disjoint \
  ../debug_out/annotation/bases/manifest.json \
  ../debug_out/annotation/eval-a4/manifest.json \
  --out ../debug_out/annotation/eval-a4-photo-disjoint \
  --dart-pack ../debug_out/annotation/eval-a4/dart-pack-complete \
  --dart-pack ../debug_out/annotation/eval-a4/dart-pack-all
```

The `taskb` pack holds original photos with pre-loaded rim keypoints
for Task B alignment. In rim mode (**R**), click the top, right,
bottom and left rim points in order; drag to adjust. The other packs
use hole centers (**H**) and damage boxes (**D**).

Hole centers, damage boxes, rim keypoints, per-spot labels, notes and
review status autosave to `annotations.json` with a JSONL export next
to the manifest. Source photos, manifests and annotations stay under
the gitignored `debug_out/`; only the tool code is committed.

## Real-photo Task A fine-tuning (#172)

`experiments/task_a_real_finetune.py` consumes the clean base-audit
annotations as direct hole-center labels. It groups derived
rectifications by physical source before splitting, excludes marks
outside the selected face, and keeps the separate reviewed 3-spot pack
as an external check. The useful recipe is balanced synthetic replay:
real-only fine-tuning forgets the synthetic domain and shifts the
confidence scale.

```bash
uv run python -m experiments.task_a_real_finetune \
  --epochs 60 --arms replay-full --replay-length 64 --lr 0.00003
```

Metrics apply the app hybrid's 5 mm duplicate-suppression radius.
The external report includes leave-one-photo-out threshold selection;
the synthetic control and the source-held-out base split stay visible
so a real-photo gain cannot hide a regression elsewhere. Checkpoints
and any exported candidate stay under `debug_out/` until the full
Dart/Hybrid gate passes.

After the split experiments have selected the recipe,
`experiments/task_a_final_fit.py` fits all clean bases for the median
best epoch and exports one candidate plus its face-dependent policy
(`policy.json`). That artifact has no held-out real split; fresh
source-disjoint photos are still the acceptance gate.

Because the final fit leaves nothing held out, `experiments/task_a_cv.py`
repeats that exact recipe once per fold with whole physical sources held
out, so every reviewed base is scored by a model that never saw it. The
starting checkpoint is scored on the same photos, which makes the
real-photo gain a paired difference. It reports micro and macro metrics
for all / sparse (≤12 holes) / dense / single / spot strata with 95%
bootstrap intervals over source groups, plus a global threshold sweep:

```bash
uv run python -m experiments.task_a_cv                 # 5 folds, ~12 min on MPS
uv run python -m experiments.task_a_cv --reuse         # reuse fold-N/last.pt
# -> debug_out/task-a-cv/results.json
```

The bundled artifact uses the zoom-augmented recipe and the cubic-upscaled
1024 full-size input. `--recipe zoom` runs that recipe, writes its folds to
`debug_out/task-a-cv/zoom/`, and scores at 1024; the paste and real-paste
experiments also default to `--score-input-size 1024`. Python's bicubic
kernel is not the app's Dart cubic, so these scores approximate the
deployment path — arm decisions stay on the Dart 1024 harness.

This estimates the recipe, not the shipped file; fresh source-disjoint
photos remain the acceptance gate.

## The readout experiment (#127)

`experiments/readout_comparison.py` compares the production windowed
head, a global-window control, SimCC-style coordinate classification
and direct regression on one source-disjoint split. Dataset paths are
arguments; nothing dataset-specific is committed. With no paths it
runs synthetic-only, so the harness is smoke-testable anywhere:

```
uv run python -m experiments.readout_comparison --epochs 2
uv run python -m experiments.readout_comparison \
    --zone-coco /path/to/zone-coco \
    --bbox-coco arrows=/path/to/arrow-coco \
    --bbox-coco targets=/path/to/target-coco \
    --epochs 10 --device mps --workers 4
```

Each head reports mean/median/p90 keypoint error and the within-10 px
share per provenance, plus a synthetic validation column. The split
is by source stem: training uses every usable variant, validation
and test use one image per source scene.

The winning regression head exports through
`rim_estimator.export` and is the app's developer-only Task-B
pipeline (`assets/models/taskb-regression.litert`); the classical
chain remains the default and the fallback.

Training itself runs on the developer's machine, never on GitHub
Actions — [training-ci.yml](../.github/workflows/training-ci.yml)
runs the tests only. The repo's compute stays free, and the corpus
and photos stay local.

## Layout

```
training/
  arrow_engine/   task A: model, loss, export (PyTorch → litert-torch)
  rim_estimator/  task B: the rim-keypoint net
  data/           the synthetic scene generators + pool ingestion
  common/         shared training code: the TinyFpn backbone,
                  augmentation, the trainer loop
  experiments/    path-driven comparisons (the #127 readout study)
  tools/          local annotation packs and the browser annotator
  tests/          pytest — the same suite CI runs
```

## The two nets and their contracts

| | `arrow_engine` (task A) | `rim_estimator` (task B) |
|---|---|---|
| Seam | `ArrowRecognitionEngine` (a fourth engine, same tests as DartCv/OpenCv/Peak) | stage 0 of the auto-calibration chain; declines with a reason on low confidence |
| Input | rectified face, RGB, recognition resolution (512 or ~1024 by face — the net is fully convolutional) | processed photo, letterboxed to a fixed square, aspect preserved |
| Output | stride-2 center heatmap + 2-channel sub-pixel offset; decode in Dart (peaks → offset → NMS at hole diameter) | 4 rim keypoints (top/right/bottom/left) + confidence via windowed soft-argmax in-model; response heatmaps ride along as secondary debug outputs; the Dart wrapper backstops the accept with a quadrilateral sanity check |
| Dart side | PeakEngine-shaped funnel | `Homography.fromPointPairs`, the manual-taps path |

Design decisions settled 2026-12-20: **stride 2** via a thin
stem-lateral (stride 4 puts 8 px touching holes 2 cells apart —
near-one-hot targets; the ~30–40% FLOP cost is absorbed by the
width dial); **fletching-offset label shift** — dataset labels
shift ~0.07 face radii toward the GT bbox center (true
displacement, not measurement inflation: the offset stays flat at
~+0.07 from the 10-ring to the 3-ring, where noise inflation would
collapse to ~+0.01), flywheel labels are hit points by construction
and get no shift, the preparation code tracks label provenance, and
the magnitude is tuned on held-out score agreement; **windowed
soft-argmax in-model** for the rim net (hard peak, then expectation
within an 8-cell window — a second face in frame cannot pull the
average between modes; the response heatmaps ship as secondary
debug outputs so the harness keeps its overlays; a classical
quadrilateral sanity check in the Dart wrapper backstops the
accept); **staged rim labels** — synthetic pretraining (labels
exact by construction) fine-tuned on the external pool as a
BOOTSTRAP (circle pseudo-labels: exact bbox center + arrow-anchored
radius, eccentricity-gated on bbox aspect; the gated pool is
deliberately a warm-up, too small to evaluate on) → flywheel exact
labels as the load-bearing source for both training and the
held-out eval set (a confirmed run's recorded homography maps the
face-space unit circle to the photo-space rim exactly; a club
afternoon of calibration taps accelerates it if wanted).

## Stack and licensing

PyTorch (BSD) → `litert-torch` (Apache-2.0) → `flutter_litert`
(Apache-2.0); litert-torch 0.11 caps torch below 2.16, so the
pin follows the converter's ceiling. Conv-only graphs: clean
conversion, int8-ready,
CPU/XNNPACK first (the device performance probe picks engine
defaults; GPU/NPU paths have documented precision caveats and are
not the v1 target). **No AGPL trainers** — this supersedes the
YOLO11n/Ultralytics draft in TRAINING.md (2026-12-17).

## Task A state-of-the-art comparison (#130)

`experiments/task_a_comparison.py` compares the current
`ArrowHeatmapNet` against frozen DINOv2-S features with bilinear and
AnyUp readouts on one split and the app's exact decoder. The synthetic
set paints at the app's native recognition resolution and then
downsamples, so large-face holes really shrink to their deployed size.
The two DINO variants share their trainable head and train-fitted PCA
projection; only the upsampling changes.

```bash
uv sync --extra research                 # transformers + timm + einops
mkdir -p ../debug_out/third_party
git clone https://github.com/wimmerth/anyup.git \
  ../debug_out/third_party/anyup          # research-only, gitignored

uv run python -m experiments.task_a_comparison \
  --epochs 30 --train-length 1024 --val-length 256 --test-length 256 \
  --device mps

# The existing local real-label cache is a PROXY (fletching-shifted
# boxes), not verified puncture ground truth:
uv run python -m experiments.task_a_comparison \
  --real-cache ../debug_out/trained/all-taska-cache.pt \
  --epochs 30 --device mps
```

DINOv2-S is the public stand-in for the issue's gated DINOv3 reference;
the harness tests the approach rather than reproducing the paper's
ViT-L numbers. Checkpoints and thresholds are selected on validation,
and the test decoder is the Dart production decode (no research-only
NMS). Results land in `debug_out/task-a-sota/`.

### The two artifacts (#130)

The full AnyUp teacher is reproducible but is **not** an app artifact
(the probe exported to 353 MB / ~305 GFLOPs):

```bash
uv run python -m experiments.task_a_anyup_export \
  --teacher-checkpoint ../debug_out/task-a-sota-medium/dino-anyup/seed-20261224/best.pt \
  --projector ../debug_out/task-a-sota-medium/features/synthetic-scale-256-64-64/dino-anyup/projector.pt \
  --out ../debug_out/task-a-anyup-full.litert
```

The app bundles only the 1.6 MB / ~2.4 GFLOP student. The original
AnyUp-distilled artifact came from `task_a_distillation.py`; the
current one is the all-bases final fit:

```bash
uv run python -m experiments.task_a_final_fit
# -> debug_out/task-a-final/student.litert + policy.json
```

The bundled artifacts come from the zoom-augmented recipe instead
(`uv run python -m experiments.task_a_real_paste_finetune --arm zoom
--seed 1`), exported twice with
`uv run python -m arrow_engine.export <model.pt> <out.litert> --size 1024`
and `--size 512`. Copy each `.litert` and its `.json` sidecar to
`assets/models/` as `taska-zoom-1024.*` / `taska-zoom-512.*`, record the
face-dependent thresholds in the sidecars, and update the sha256 values in
`assets/models/README.md` and `test/recognition/learned_inference_test.dart`. In the app the default is the
**hybrid**: `PeakEngine` and this student's candidate lists are merged;
in the current single-isolate implementation the Peak pass runs
synchronously before the learned inference rather than concurrently.
Peak, Holes and AI remain selectable for comparison.

## Rules

- **No datasets in this repo or its history.** Labeled data lives
  outside; loaders take paths as arguments. Nothing in this folder
  may encode dataset-specific label semantics.
- **The referee is the app.** Python-side metrics iterate; shipping
  decisions come from the Dart harness and the real-photo
  regression set through the engine seams — the learned engine must
  pass the same scenario suites as the classical engines
  (test/recognition/hole_detector_scenarios.dart).
- One task per commit; environment pinned via `uv.lock` (the
  TRAINING.md cross-cutting requirement, pulled early because the
  lock is cheap).
