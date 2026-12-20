# Training plan — the learned engines for alignment and hole detection

Design for training the two learned on-device tasks (defined in
[DATA_SERVICE.md](DATA_SERVICE.md)): **task B — alignment** (photo →
face homography) and **task A — hole detection**. Companion to
ROADMAP.md Phase 3 (app-side items, 3(d)) and DESIGN.md "Decided"
(2026-12-16). Drafted 2026-12-17; back-of-the-envelope numbers carry
±2× uncertainty — the shipping decision is always the held-out eval
against the incumbent, never a corpus size.

## Status: contingency design, data-triggered (2026-12-17)

Revised after the model-vs-classical discussion: the classical
auto-calibration port (ROADMAP Phase 2 / Track D — zone colors +
robust circle fitting + radial refinement) ships first, and the run
records measure its field success rate. A learned model for either
task is built only if that measurement stalls. The corpus collects
regardless — M0 sidecars plus the collection service (pulled ahead
in Track C for exactly this reason) — so no path wastes work and no
decision waits on data.

If the contingency triggers, B-before-A still holds: alignment is
the likelier failure (the current rim estimator fails outright on
dim photos), while hole detection must beat `PeakEngine` — a harder
gate fed by the same corpus.

## Recommendation summary

| | Task B — alignment | Task A — hole detection |
|---|---|---|
| Formulation | face detection + 4 rim-extreme **keypoints** on the raw photo → `Homography.fromPointPairs` | single-class (`hole`) detection on the **rectified** face image |
| Architecture | YOLO11n-pose (COCO-pretrained) | YOLO11n (COCO-pretrained) |
| Size / export | ~2.6M params, TFLite ~5 MB (fp16) | ~2.6M params, TFLite 3–6 MB (int8/fp16) |
| Real photos, cold start | **150–300** | **300–600 rectified ≈ 3–8k hole instances** |
| Synthetic pretraining | 2–5k images | 2–5k images (incl. synthesized crease/tear negatives) |
| Mature corpus (flywheel) | 1k+ (every manual calibration is recorded) | interesting runs ≈55% of ends early, decaying |
| Ship gate | beats `RingHomographyEstimator` on held-out taps, especially dim photos | beats `PeakEngine` on held-out corrections |

## Task B — alignment

### Formulation

Detect the target face (one instance — three on 3-spot faces, which
the detection formulation handles for free) plus four keypoints at
the rim extremes: top, right, bottom, left. These are *the same four
points the manual calibration taps*, which makes labeling free (the
user taps them anyway) and keeps the pipeline shape identical: the
keypoints feed the existing `Homography.fromPointPairs`
(lib/photos/homography.dart) unchanged, and everything downstream —
rectification, ring overlay, the correction UI — is untouched.

A later extension to eight keypoints (rim + one inner ring)
overdetermines the homography and delivers true perspective — the
open ROADMAP item — without changing the training stack. Start with
four; add the inner ring when the first model is in the field.

### Deployment shape (hybrid)

Learned keypoints give a coarse homography → the classical ring
machinery refines it in a constrained neighborhood → the ring
overlay shows the result, exactly as today. The learned model
handles the cases contours cannot see (dim rim, glare, busy
background); the classical refinement keeps pixel precision.
Keypoint noise of a few pixels is acceptable because the refinement
absorbs it — this is why a detection-grade keypoint head is enough
rather than a subpixel regression net.

### Data

- **Cold start (150–300 real photos):** labeled by doing what the
  app already asks for — the four calibration taps, ~30 s per photo;
  one club afternoon of photographing faces at varied angles,
  distances and lighting covers the number. The M0 sidecar (run
  record) captures the taps; until M0 lands, CVAT with
  estimator pre-annotations fills in.
- **Synthetic pretraining (2–5k images):** promote the
  `paintFace` logic (test/recognition/synthetic_face.dart) to a
  generator script: faces embedded into varied backgrounds at random
  scales, rotations and keystone, with blur + JPEG round-trips.
  Labels are exact by construction.
- **Variance to cover:** indoor/outdoor lighting, face-fill fraction
  (~20–90% of the frame), tilt/keystone, motion blur, face sizes
  (40–122 cm and 3-spot), glare.
- **Mature:** the flywheel records every calibration — manual taps
  are ground-truth keypoints; accepted automatic calibrations are
  weaker, ring-overlay-confirmed pseudo-labels. The corpus grows for
  free and is biased toward exactly the hard cases (photos where
  automatic calibration failed).

### Training and eval

Synthetic pretrain → fine-tune on real (early stopping on held-out
taps) → TFLite fp16 export. Laptop-hour scale at this corpus size
(DATA_SERVICE.md providers table); Kaggle stays the escape hatch.

Gate, on held-out manual-tap photos: (a) face+keypoint detection
success rate, (b) reprojection error of the resulting homography
against the tapped ground truth, (c) end-to-end auto-calibration
success rate vs `RingHomographyEstimator` on the dim-photo subset.
Ships only if it beats the incumbent *where the incumbent fails*.

## Task A — hole detection

### Formulation

Detect on the **rectified** face image (512–1050 px square; holes
always 8–12 px; zones at known positions) — the variance reduction
is the project's structural advantage and the reason the data
requirements stay small. The run record already specifies
regenerating rectified crops offline via the recorded homography
with the same `rectifyToFace` math, so the training frame is
reproducible from the artifacts.

Single class `hole`. The model's real job is not finding disks at a
known scale — `PeakEngine` already does that — but discriminating
holes from *hole-shaped damage*: creases, shaft tears, paper blows.
That is exactly where the classical engine plateaus and where the
learned engine earns its place. If single-class precision on
dismissed candidates disappoints, add an explicit second class
`damage` — the labels exist either way (see below).

### Data

- **Labels from the flywheel — the point of the whole corpus**
  (outcome semantics in DATA_SERVICE.md): `known`, `accepted`, and
  `moved`-at-final-position candidates → positive boxes; `missed`
  arrows → false-negative positions to add; `dismissed` on solo
  faces → hard-negative boxes (real hole-shaped damage). Runs with
  low `knownHoleCoverage` (club-shared faces) go to assisted
  labeling or eval-only, never raw into training.
- **Cold start (synthetic, 2–5k images):** generated rectified faces
  with punched holes at true scale plus synthesized creases and
  tears as negatives — the peak-engine unit test already draws a
  crease; the generator reuses that recipe.
- **Real (300–600 rectified photos ≈ 3–8k hole instances):** photos
  accumulate holes across ends — 3–6 per fresh face, 10–40 on a
  shot-up one — so the instance count compounds faster than the
  photo count. Fine-tune from COCO-pretrained weights at
  imgsz 512–640.

### Training and eval

Same procedure as task B (synthetic pretrain → fine-tune → TFLite).
Gate, on held-out corrections: precision on dismissed, recall on
missed, overall F1 vs `PeakEngine` on the same set. The debug
harness (tool/recognition_debug_test.dart) doubles as the
qualitative eval rig — the learned engine slots in as another
`ENGINE=` choice, with overlay PNGs and per-candidate tables.

Deployment is ROADMAP Phase 3(d): `LearnedLocalEngine` via
`tflite_flutter`, engine id `learned`, selectable in Settings;
`PeakEngine` stays the default until the gate passes in the field.

## Parked — task C: face-type detection

The photo flow infers the face type (40/60/80/122, 3-spot vertical
or triangular, compound variants) instead of asking the user to pick
one. Parked, not scheduled (2026-12-20): a convenience, not a
measured classical weakness — tasks A and B exist because the
classical port demonstrably fails there, and nothing of the sort is
true of a settings pick.

The cheap seat it occupies: task B's detector must already find the
face as an instance, so typing its detection classes as face *types*
turns task C into a class-head change on task B's model — no third
network, no new pipeline stage. When task B ships, task C is a
follow-on, not a project.

## Architecture decision

**YOLO11n for both tasks** — standard, not exotic:

- One training stack (Ultralytics: detection and pose variants share
  the backbone, the data pipeline and the TFLite export path), two
  ~2.6M-parameter models, 3–6 MB each on device.
- **Smaller** (NanoDet-class, ~1M params): only if on-device latency
  disappoints on target hardware. Not expected — YOLO11n at 512² is
  tens of ms with the CPU/GPU delegate — and the ecosystem maturity
  is worth more than the megabytes saved.
- **Better** (RT-DETR / RF-DETR-class): only if the eval proves we
  are accuracy-bound rather than data-bound. Unlikely, because the
  rectified formulation removes most scale and clutter variance that
  those models pay their compute for. If it ever happens, that is
  also the Kaggle escape-hatch trigger (imgsz 1280+).
- Re-verify the exact Ultralytics release when training starts; the
  decision that matters is family + size class, not the version
  number.

## Cross-cutting

- **Pinned environment** for the training stack in-repo (uv lock or
  Dockerfile) so any contributor can reproduce a run — DATA_SERVICE
  M5.
- **Untrusted-data hygiene:** training artifacts come from R2 and
  are untrusted by the DATA_SERVICE threat model — parse in
  sandboxes, never execute.
- **Numbers are envelopes, not gates:** every shipping decision is
  the held-out eval vs the incumbent; the corpus grows until the
  gate passes, and the flywheel's interesting-run bias (100% upload
  of disagreements, 10% of clean runs) over-represents exactly the
  cases the models must learn.

## Open questions

- 3-spot photos in the task B training set from the start, or
  single-spot first and 3-spot as a phase (matches the recognition
  v1 scope)?
- Four vs eight keypoints from day one — eight solves true
  perspective early but doubles the labeling care per synthetic
  image (real labels are unaffected: taps are four).
- `damage` as an explicit second class for task A — decide on the
  first eval's confusion matrix, not in advance.
