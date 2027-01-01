# Training plan — the learned engines for alignment and hole detection

Design for training the two learned on-device tasks (defined in
[DATA_SERVICE.md](DATA_SERVICE.md)): **task B — alignment** (photo →
face homography) and **task A — hole detection**. Companion to
ROADMAP.md Phase 3 (app-side items, 3(d)) and DESIGN.md "Decided"
(2026-12-16). Drafted 2026-12-17, architecture refreshed 2026-12-20
(the skeletons and their settled decisions live in `training/`);
back-of-the-envelope numbers carry ±2× uncertainty — the shipping
decision is always the held-out eval against the incumbent, never a
corpus size.

## Status: contingency design, data-triggered (2026-12-17; architecture track started 2026-12-20; task A hybrid default 2026-12-24)

Revised after the model-vs-classical discussion: the classical
auto-calibration port (zone colors + robust circle fitting + radial
refinement) ships first, and the run records measure its field
success rate. A learned model for either task is built only if that
measurement stalls. The corpus collects regardless — M0 sidecars
plus the collection service — so no path wastes work and no
decision waits on data.

B-before-A did not survive contact with the data: task A's default
is **the hybrid** since 2026-12-24 — the classical `PeakEngine` and
the real-photo fine-tuned student
(`assets/models/taska-zoom-*.litert`, short-named **AI**) merge
candidates in one single-isolate pass (implemented sequentially:
Peak's synchronous pass runs before the learned inference), with
Peak, Holes and AI still selectable for comparison. The full
DINOv2-S + AnyUp teacher is reproducible in `training/` but is not
bundled (353 MB / ~305 GFLOPs); the student is 1.6 MB / ~2.4 GFLOPs.
On the synthetic scale-aware benchmark the teacher reached
0.613 ± 0.007 F1 over two seeds and the distilled student 0.431 on
the first comparison, so the student does not inherit the teacher's
full advantage. A proxy fusion check (GT-trained student + distilled,
not the production Peak engine) measured union F1 0.488 and
consensus F1 0.519; the production hybrid's gate remains the clean
real-photo benchmark. Task B (alignment)
remains contingency behind its acceptance gate, though the learned
rim regression head and the learned ring-edge/two-conic proposer are
wired into automatic calibration on this branch. Its step-1 transfer
test measured the label-convention bug (fixed — synthetic rotation
error 0.28 px) and then the real bars: domain shift plus a too-small
corpus (239 effective scenes). **The flywheel's real taps are
load-bearing** — the cold-start batch (`track/flywheel` #65) is
what unblocks it, and the sheet scenes' labels now teach the
manual-tap convention (photo-frame rim extremes, #64).

The architecture track's skeletons, losses and settled design
decisions live in `training/`; the export stack
(PyTorch → litert-torch → flutter_litert) is proven end-to-end
with round-trip validation at ~5e-7. What still decides when a
learned engine replaces a classical one is the field-measured
gate, never a corpus size.

**Task B alternative pipeline (2026-12-24, #127/#128; updated
2027-01-01).** The readout experiment replaced the hard-window 2-D
heatmap with coordinate heads: direct regression and SimCC both beat
the windowed head on the real pools. Automatic single-face calibration
now runs three proposers in sequence in one isolate: the classical
chain (contour → gradient vote → zone profile), the learned rim
regression head (512 px), and the learned ring-edge/two-conic
bootstrap (`LEARNED_CONIC`, default on). Each candidate goes through
the same verify/refine gate (rectify → layout check → refine →
re-check); arbitration takes accepted candidates, with an accepted
learned-conic result outranking the classical chain and exempt from
the contested-disagreement flag; otherwise stronger verdict (pass >
can't-verify), then less refinement, ties to the classical incumbent;
one accepted → it; neither → the classical candidate and the existing
failure path. Multi-spot faces stay on the joint sheet fit. The
current three-proposer path is sequential and has only host-harness
timings (two-proposer dump median 172 ms/photo; learned-conic
calibrate alone median 118 ms; no device, cold-load, memory or
thermal numbers). The independent #180 benchmark and false-accept
taxonomy are still missing, so `LEARNED_CONIC` default-on remains
ahead of its acceptance gate; full candidate/decision persistence in
run records (#184) is also incomplete.

## The pipeline the tasks live in (2026-12-20; stages 3 and 5 landed 2026-12-21/22)

Where the learned engines slot in, and what each stage records for
the corpus. Every stage exists today — #62's layout check and #63's
target selection (with its `selection` telemetry) included.

On-device, per photo:

1. **Capture** — content-addressed `PhotoStore`, `processPhoto`
   downscale, the 1024-px artifact for upload. Later: #63's capture
   reticle ("frame the face in the box"), which turns the center
   prior from a heuristic into a recorded fact.
2. **Face-type selection** — the user's pick arms everything
   downstream: the expected layout the scorer compares against, the
   zone geometry, the sheet template.
3. **Candidate enumeration + selection (#63, landed)** — the chain
   already produces rim candidates, ink blobs and vote clusters;
   the selection seam scores the candidate pool and aims the contour
   stage, asking one question (numbered circles, one tap) on
   ambiguity. It also feeds the learned candidates described above.
4. **Calibration** — single-face automatic calibration runs the
   classical chain (contour → gradient voting → zone profile), the
   learned rim regression head and the learned ring-edge/two-conic
   proposer, verifies each candidate and arbitrates; the sheet fit
   owns multi-spot faces (seenRefined spots — the derived-spot
   fallback gets its gate: fail the spot, don't derive). Manual
   four-tap stays the override.
5. **Layout verification (#62, landed)** — post-rectification, per
   spot: pass / mismatch (hard reject into the recovery sheet:
   change type, another target, retake, manual) / can't-verify
   (proceed silently — dim photos keep working; they are the reason
   task B exists). Verification runs for each calibration candidate
   and again in recognition for each spot before Task A inference.
6. **Rectification → hole detection → confirmation → scoring** —
   unchanged: the hybrid default, proposals and corrections with
   the ring overlay, per-spot zone lookup.

The data exhaust: run-record v1 already captures the essentials
(calibration mode/taps/homography and its failure trail,
per-candidate outcomes with final positions, arrows, context).
#62/#63 add — as a schema v2 riding their implementation, not ahead
of them — the layout verdict per spot, recorded on pass too because
the field-success rate needs its denominator; the selection event
(candidates, scores, whether ambiguity fired, the user's pick); and
the recovery-sheet choice.

Off-device, closing the loop: the upload queue's
"interesting-runs-always" policy naturally includes #62 mismatches
and #63 ambiguities — exactly the disagreement signal. Ingestion
gates run the layout verdict as the acceptance column and never
label from derived calibrations. Corrections become labels
(accepted/moved → positives, missed → false negatives, dismissed →
hard negatives). Training runs off GH (#64's synthetic scenes and
#65's cold-start set feeding it), and the exported engine returns
through the stage-3 seam, the hybrid staying default until the
field gate passes.

The property that makes this coherent: every new stage records
exactly the signal its successor in the loop needs. Selection
events are task-B training gold; layout verdicts are at once the
field measurement, the ingestion gate and the eval column;
corrections are labels. Nothing is captured "for training" that the
app does not already need for its own UX.

## The measurement layer (2026-12-21)

The layout check (#62) outgrew its gate. With the consensus band
reading — 12 angular sectors, confidence floors per sector and
band, boundary positions at the midpoint of the mixed run between
confident runs — its per-spot output is a *measurement*, not just
a verdict: boundary positions at 0.025 face-radius precision,
their displacements from the expected table, the unclassifiable
share. Four consumers, in landing order:

1. **The flow (landed).** The verdict gates recognition; pass
   means every expected boundary was read *and* fit —
   can't-verify means insufficient evidence, and the telemetry's
   pass share is the field-success rate, trustworthy since the
   strictness landed (an unverified pass is a lie the record
   would repeat).
2. **The record (v2, specced in #63).** `layoutChecks` per spot
   carries the verdict, reason, and share — and should carry the
   measured boundary positions: the quantitative payload the
   consumers below want, already computed at verification time.
3. **#63's scorer.** Candidates rectified through provisional
   circle homographies run the same consensus measurement — the
   robustness is the enabler, not a nicety: whole-ring plurality
   mis-scores exactly on the crowded frames selection exists for.
4. **#66's classical path.** The measured displacements ARE the
   perspective error's signature: uniformly late outer
   transitions with intact ring order is the circular model's
   ellipse error, quantified. The refinement fits the warp that
   moves the measured boundaries onto the expected ones — a small
   constrained fit over the boundary constraints — then
   re-rectifies and re-verifies: *measure → correct → re-verify*,
   no new detector. The #24 follow-up's precision work consumes
   the same measurements as its error signal.

Scope boundary, learned the hard way on the field set: the
measurement validates a face's *layout*, not its *identity*. A
cross-spot mispairing whose shifted lock lands on a real rim
rectifies to a valid face and passes; the genuinely-wrong spot in
that pair was caught by the derived gate, not the check. Spot
assignment is the sheet fit's and #63's to own.

## Recommendation summary

| | Task B — alignment | Task A — hole detection |
|---|---|---|
| Formulation | face detection + 4 rim-extreme **keypoints** on the raw photo → `Homography.fromPointPairs` | **stride-2 center heatmap + sub-pixel offset** on the **rectified** face image (the learned PeakEngine) |
| Architecture | RimKeypointNet: shared TinyFpn + keypoint head, **windowed soft-argmax in-model** | ArrowHeatmapNet: shared TinyFpn + heatmap/offset heads |
| Size / export | ~400k params, LiteRT ~1–2 MB fp32 (<1 MB int8) | ~400k params, LiteRT ~1–2 MB fp32 (<1 MB int8) |
| Real photos, cold start | external bootstrap pool (pseudo-labels) + **150–300 tapped** for the held-out set | **300–600 rectified ≈ 3–8k hole instances** |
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

Decided 2026-12-20 (skeleton: `training/rim_estimator`): the
readout is a **windowed soft-argmax inside the model** — hard peak
per keypoint channel, then the probability-weighted expectation
within an 8-cell window, so a second face in frame cannot pull the
average between modes. The Dart side receives four points plus one
confidence float (low confidence declines; the chain falls through
to the classical estimators), the response heatmaps ride along as
secondary debug outputs for the harness overlays, and a geometric
quadrilateral sanity check in the Dart wrapper backstops the
accept.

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
  Labels are exact by construction. Decided 2026-12-21 (the step-1
  transfer test): the rim labels are the warped rim's PHOTO-FRAME
  extremes (topmost/rightmost/bottommost/leftmost, like the manual
  taps and the zone-seed boxes), not the canonical face-frame points
  pushed through the homography — a painted face is rotationally
  symmetric, so face-frame labels name structure the photo does not
  show and the net learns rotation hallucination instead of rim
  finding (zero-shot 127.5 px, 2.3× the trivial baseline); the
  extremes are computed exactly from the warp
  (`warped_rim_extremes`, closed-form conic tangency).
- **Variance to cover:** indoor/outdoor lighting, face-fill fraction
  (~20–90% of the frame), tilt/keystone, motion blur, face sizes
  (40–122 cm and 3-spot), glare.
- **Mature:** the flywheel records every calibration — manual taps
  are ground-truth keypoints; accepted automatic calibrations are
  weaker, ring-overlay-confirmed pseudo-labels. The corpus grows for
  free and is biased toward exactly the hard cases (photos where
  automatic calibration failed).
- **Label staging (decided 2026-12-20):** synthetic pretraining
  (labels exact by construction) → an external labeled pool as a
  BOOTSTRAP only — circle-accuracy pseudo-labels (a face's bbox
  center is exact under affine views; the radius comes from
  arrow-anchored fits), eccentricity-gated on bbox aspect, and
  deliberately a warm-up: too small after the gate to evaluate on →
  the flywheel as the load-bearing source for both training and the
  held-out eval set (a confirmed run's recorded homography maps the
  face-space unit circle to the photo-space rim exactly). The
  tapped-photos cold start above remains the way to accelerate the
  flywheel on purpose.

### Training and eval

Synthetic pretrain → fine-tune on real (early stopping on held-out
taps) → LiteRT export via `litert-torch` (int8/CPU-first — the
GPU/NPU fp16 paths carry documented precision caveats and are not
the v1 target). Laptop-hour scale at this corpus size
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

Decided 2026-12-20 (skeleton: `training/arrow_engine`): the
formulation is a **stride-2 center heatmap + sub-pixel offset head**
with the decode in Dart — the same peaks → offset → NMS-at-hole-
diameter funnel `PeakEngine` runs, so the learned engine enters the
same scenario suites. Stride 2 over the CenterNet-standard 4: holes
are 8–13 px by the recognition contract, so touching holes sit
8–13 px apart — 2–3 cells at stride 4, near-one-hot Gaussian
territory — while stride 2 gives 4–6-cell spacing and trainable
σ ≈ hole radius. The thin stride-2 lateral costs ~30–40% more
FLOPs, absorbed by the width dial.

### Data

- **Getting the corpus out (#108):** `npm run admin -- export
  --out <dir>` from `service/worker` (or the standalone `npm run
  export` alias; the same OPERATOR_TOKEN as promote/pending)
  produces the verified local corpus —
  `records/<deviceId>/<runId>.json`,
  `images/<deviceId>/<runId>.jpg`, `manifest.json`. Every object is
  hash-verified on the way out (stored ≠ artifactHash only for
  EXIF-stripped images — the manifest's `imageStripped` says
  which, and `imageStoredSha256` is the hash of the bytes as
  exported). The manifest's per-run `status` is `complete`,
  `records-only` (the image expired past the 90-day `corpus/`
  lifecycle, is still awaiting operator review in `quarantine/`,
  or was never uploaded — the uploaded timestamps distinguish),
  or `quarantined` (the note says why; those bytes sit under the
  export's local `quarantine/`, never in the training paths).
  Only operator-approved artifacts reach `corpus/` (#122), so the
  export's image set is the reviewed set. Records
  carry the v2 telemetry — layout checks, selection, calibration
  provenance — so the pools read candidates, outcomes, and arrows
  straight from them; adapters take corpus paths as arguments.
  Re-runs resume (a local file that already hashes right is not
  refetched), so an export cadence beating the 90-day lifecycle is
  cheap. `npm run admin -- verify --out <dir>` re-checks the
  exported corpus against its manifest offline (hashes, joins,
  statuses), and `npm run admin -- status` shows what is still
  unexported and when the 90-day lifecycle will take it. Task B
  consumes the same corpus.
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
  photo count. Fine-tune from the synthetic-pretrained weights.
- **Label correction (decided 2026-12-20):** labels anchored on
  fletchings (arrow-in photos) sit ~0.07 face radii outward of the
  impact point — a measured true displacement, flat across rings
  where measurement inflation would decay. External
  fletching-anchored labels shift toward the exact bbox center by
  that offset (tunable on held-out score agreement); flywheel labels
  are user-confirmed hit points and get no shift; the preparation
  code tracks provenance. Without the shift, scoring carries a
  ~0.7-ring systematic bias and hole subtraction mismatches (0.07
  displacement against a 0.047 tolerance).

### Training and eval

Same procedure as task B (synthetic pretrain → fine-tune → LiteRT).
Gate, on held-out corrections: precision on dismissed, recall on
missed, overall F1 vs `PeakEngine` on the same set. The debug
harness (tool/recognition_debug_test.dart) doubles as the
qualitative eval rig — the learned engine slots in as another
`ENGINE=` choice, with overlay PNGs and per-candidate tables.

Deployment is ROADMAP Phase 3(d): the default is `HybridArrowEngine`
— `PeakEngine` and `LearnedArrowEngine` candidates are merged with
a consensus boost, and single-engine candidates are kept for
confirmation. In the current single-isolate implementation Peak's
synchronous pass runs before the learned inference, so the two
passes do not overlap in wall time. The bundled artifact is the
real-photo fine-tuned student
(`assets/models/taska-zoom-1024.litert` for full-size faces,
`taska-zoom-512.litert` for 20 cm spots: the same weights exported
twice), produced by
`training/experiments/task_a_real_paste_finetune.py --arm zoom`; the full teacher
exporter (`task_a_anyup_export.py`) and original student trainer
(`task_a_distillation.py`) remain reproducible, but only the student
ships. The decode threshold is 0.25 for full-size faces and for
20 cm five-ring spots (spots used 0.35 until labelled own-camera
photos and the external pack both scored higher at 0.25). Peak, Holes and AI remain
selectable in the impact-detection settings, and every proposal
still goes through the confirmation UI. The hybrid's real-photo
gate is not passed: it is a coverage-oriented default, not a claim
of state of the art. On the historical 33 reviewed full-size faces
(2026-12-30, 1,287 holes) the earlier 512-input student reached F1
0.379 (precision 0.49, recall 0.31) and the hybrid 0.369 (0.37, 0.37),
up from 0.171 and 0.291 for the pre-fine-tune checkpoint. That pack is
not photo-disjoint: 15 faces share an original photograph with the
bases pack, 4 with a reviewed trained base. The false-positive audit
found most misses are real but tiny holes (4-6 px at 512) on a few
heavily used faces, so the bundled student is now trained with random
zoom augmentation and run on a cubic-upscaled 1024 input for full-size
faces: F1 0.496 on the historical pack at 0.25, with four seeds at
0.492 to 0.509, normal faces about unchanged. Host-harness medians
are ~11.9 ms total at 512, ~55.3 ms at 1024 (40.5 inference + 14.8
prep) after the fast resize, and ~173 ms for 4-rotation 1024; device
measurements remain absent.

A 5-fold source-grouped CV of the zoom recipe on the reviewed bases
(27 bases, 20 photo groups) scored F1 0.599 at 1024 against 0.485 for
the starting checkpoint (delta +0.114, 95% CI 0.075–0.161), positive
in every stratum. The original non-zoom CV at 512 scored 0.460
against 0.281 for the same starting checkpoint; Python's 1024 resize
approximates the Dart path, so arm decisions stay on the Dart harness.

The default eval pack is now the photo-disjoint
`debug_out/annotation/eval-a4-photo-disjoint` (19 faces from 14
original photos). On its 18 complete faces (1,082 holes, 13 photos)
the bundled 1024 model scores F1 0.486 (95% photo-group bootstrap CI
0.328–0.553) at 0.25; the earlier 0.498 "18-face" figure used a
20-face pack that still included two crops from a bases photo. On the
same pack AI alone at 0.25 scores 0.486 (precision 0.682, recall
0.377) against Hybrid 0.472 (0.495/0.451); at 0.20 they score 0.502
and 0.482. Peak adds a few true holes for many false candidates and
is kept on monitoring (see DESIGN.md, open decisions). Fresh photos
that share nothing with the training photographs remain the release
gate.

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

**Custom task-shaped heads on a shared tiny pyramid** (refreshed
2026-12-20; supersedes the 2026-12-17 YOLO11n draft — the skeletons
live in `training/`):

- One shared backbone (`TinyFpn`, ~400k params at width 1.0:
  MobileNetV2-style inverted residuals down to stride 16, thin
  lateral fusion back to stride 2), two heads — keypoints + windowed
  soft-argmax + confidence for the rim, center heatmap + sub-pixel
  offset for holes. Conv-only graphs, float arithmetic through every
  readout: clean LiteRT conversion, int8-ready, CPU/XNNPACK first.
- The rectified-domain formulation removes most scale and clutter
  variance that generic detectors pay their compute for, so the
  heads can be small and task-shaped: hole size is fixed by the
  recognition contract (no size regression to learn), the four rim
  points are the manual-tap quadruple (no box hierarchy to decode).
  A YOLO-class detector would regress structure the contract
  already fixes.
- **Licensing:** upshot is GPLv3 (corrected 2026-12-21 — this
  bullet's earlier draft claimed MIT, which was wrong). GPLv3 §13
  permits combining with AGPL-3.0 works, so Ultralytics in the
  training loop is not flatly excluded; the unsettled question is
  the distributed artifact — Ultralytics asserts its AGPL reaches
  models trained with their stack, and resting the app's shipped
  model file on that interpretation is a risk the clean stack
  avoids: PyTorch (BSD) → `litert-torch` (Apache-2.0) →
  `flutter_litert` (Apache-2.0; `tflite_flutter` is discontinued,
  this is its official successor), verified 2026-12-20.
- **Width is the device dial:** `TinyFpn(width)` scales channels;
  the on-device performance probe picks model variants, never
  thresholds.
- **Bigger** (RT-DETR / RF-DETR-class) only if the eval proves
  accuracy-bound rather than data-bound — same reasoning as before;
  that is also the Kaggle escape-hatch trigger.

## Cross-cutting

- **Pinned environment:** done (2026-12-20) — `training/` pins
  PyTorch via `uv.lock` (Python ≥3.12), pulled ahead of DATA_SERVICE
  M4 because the lock was cheap once the skeletons existed.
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
