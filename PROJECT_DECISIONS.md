# Project decisions and working state

This document consolidates the reasoning behind the current implementation:
the choices that should remain stable, the evidence supporting them, and the
work still open. It describes the present design rather than the chronology of
individual changes; git history is the chronological record. `COACHING.md` is a
separate conversation and is intentionally excluded.

## Source of truth

1. **GitHub issues** own current status, ownership, and acceptance.
2. **`docs/DESIGN.md` → Decided** owns durable product and architecture
   decisions.
3. **`docs/TRAINING.md` and `assets/models/README.md`** own current model
   evidence, operating points, and artifact contracts.
4. **`docs/CALIBRATION_GEOMETRY.md`** owns the calibration geometry and its
   validity limits.
5. This file is a local consolidation of the reasoning that led here. Where
   it disagrees with the sources above, re-verify before acting.

Issue status is deliberately not duplicated here. The previous local files
mixed durable decisions with stale checkboxes and chronological experiment
results; this document keeps the decisions and their rationale while leaving
status and chronology to their authoritative sources.

## Product, privacy, and security decisions

- **Private contribution only.** There is no public dataset-publication
  purpose. Consent v3 covers operator-controlled recognition training and
  evaluation; contributed photographs are not published or redistributed as
  a dataset. Do not build a separate publication-consent flow.
- Uploaded artifacts are resized photographs, not automatically anonymous
  images. EXIF stripping and rectification reduce risk; they are not
  anonymisation guarantees.
- **Revocation stops upload eligibility immediately.** File deletion may wait
  until the live end releases a photo, but never-uploaded sidecar records are
  stripped immediately and cleanup is retried after release.
- **“Start fresh” is a local backlog boundary.** Server erasure remains
  server-only; a replacement identity must never inherit the old identity's
  upload backlog. Photos created after re-enrollment may upload normally if
  the user remains opted in.
- **On-device upload screening fails closed.** The exact upload artifact is
  screened before either upload call. A non-pass is silently excluded; there
  is no notice/retake recovery UI (#125, not planned).
- HTTP response bodies have both time and streaming byte limits, including
  chunked responses. Status/mutation responses use small defaults; larger
  limits are explicit.
- iOS must not restore a usable cloud identity through backup or device
  migration. This-device-only, when-unlocked Keychain accessibility and a
  real backup/restore test are release gates for #30.
- The remaining manual Cloudflare environment protections are operational
  work, not a reason to reopen the completed code items.

## Recognition and calibration decisions

- Observation production, geometric fitting, verification, and arbitration
  are separate responsibilities. Single-face and multi-spot paths converge at
  a calibration-result/verification contract, not at one universal proposer.
- A homography remains the transform contract. Conics are observations that
  constrain it; there is no speculative transform abstraction.
- Evidence keeps its provenance: manual taps, measured observations,
  pseudo-labels, and derived geometry are different things. Derived spots
  never become independent ground truth.
- Observation covariance, fit residuals, and calibrated confidence are
  separate quantities. A small residual is not proof of a correct fit.
- Disagreeing proposers are never averaged. The policy is deterministic:
  agreement can be accepted; unresolved geometric conflict must not be
  silently decided by an incumbent tie-break.
- Synthetic scenes are diagnostic. Real-photo evidence gates production
  acceptance. Automatic calibrations and conic bootstrap output remain
  pseudo-labels unless independently verified.
- Multi-spot sheets use the joint sheet fit. A two-spot fit is exactly
  determined but has no redundancy and needs independent evidence before
  automatic acceptance.
- The apparent “6-ring 3-spot” gap is resolved: the existing 3-spot faces
  are 5-zone 10..6 spots and are already modelled. No new face type is
  needed.

## Task A: learned recognition

### Default and artifacts

The app default remains the coverage-oriented **Hybrid**: Peak and the
learned AI run together, consensus raises confidence, and single-engine
candidates remain available for confirmation. Every proposal is still
confirm-before-score.

The bundled learned artifacts are the real-photo fine-tuned zoom model:
`taska-zoom-1024.litert` for full-size faces and `taska-zoom-512.litert` for
20 cm five-ring spots. The operating point is 0.25 for both.

### Evidence and limits

- Real-photo fine-tuning is a measured improvement. The original non-zoom CV
  gained +0.179 F1 at 512 (0.281 to 0.460). The zoom-recipe 5-fold CV at 1024
  scored 0.599 against 0.485 for the starting checkpoint (delta +0.114, 95% CI
  0.075–0.161) over 27 bases / 20 photo groups, positive in every stratum. The
  shipped artifact scores 0.486 on the clean pack; this calibrates the recipe,
  not a fresh-photo production win.
- The strict default evaluation subset is the photo-disjoint pack: 18
  complete faces from 13 original photographs, F1 **0.486** at 0.25 with a 95%
  photo-group bootstrap interval of **0.328–0.553**. Fresh photographs remain
  the release gate. The older 33-face pack is not photo-disjoint.
- The historical eval overlap was 15 of 34 items sharing an original photo
  with the bases, four with reviewed trained bases. Rescoring without those
  four did not materially change the headline F1. Exact-byte photo hashing,
  stricter subset construction, the training guard, manifest-level
  `photo_path`/`photo_sha256`, and photo-hash split/bootstrap grouping are now
  implemented; the old pack is retained for historical reproduction.
- Zoom augmentation plus upscaled inference addressed the tiny-hole failure
  mode. The 1024 path is materially better than the old 512 path on the
  historical pack, at a substantial host latency cost. Host harness medians:
  512 total ~11.9 ms, 40 cm 1024 total ~55.3 ms (40.5 inference + 14.8 prep)
  after the fast resize, 4-rotation 1024 ~173 ms. On-device numbers are still
  required.
- Seed ensembles and distillation did not provide a meaningful win. Paste-only
  and real-face paste augmentation did not move F1 beyond seed noise. The
  bottleneck is data and evaluation, not another backbone.
- Four-rotation TTA remains **opt-in**. Its apparent gain depends on threshold
  choice and costs roughly four inference passes; fresh-photo and device
  evidence are still missing.

### Hybrid versus AI

AI + NMS explains most of the Hybrid's gain over raw AI. Peak adds some recall
but often many false candidates. On the clean pack AI@0.25 scores F1 0.486
(P 0.682, R 0.377) against Hybrid 0.472 (P 0.495, R 0.451); at 0.20 AI is 0.502
against Hybrid 0.482; Peak alone is 0.168. The single-isolate path also runs
Peak synchronously before the learned inference, so the two passes do not
overlap in wall time. Keep the Hybrid-vs-AI decision under monitoring rather
than claiming the fusion rule is validated.

## Task B: learned calibration

### Estimator and implementation

The two-conic construction is the reference estimator; sparse keypoints are a
refinement/fallback. Four photo-frame extrema determine a homography but are
not the projections of canonical cardinal points under general perspective.

The learned ring-edge/conic path is implemented in Dart with golden and parity
coverage. `LEARNED_CONIC` currently defaults on in `ai-refactor`; it can be
disabled with `--dart-define=LEARNED_CONIC=false`.

The gate policy is evidence-dependent: doubled incidence/stability limits
require at least three contributing rings; thinner fits keep the vetted
limits. Rings are counted after the final point selection, not before
trimming. Complex-pencil handling and pair-consistency residual gates were
added after review. Python and Dart gate policies are aligned.

### Evidence and limits

- Tap adjudication on selected/adjudicated sets strongly favored the conic
  over the old production calibration, including at an inner ring and on
  diagonals. It also exposed a systematic scale bias in several classical
  winners. These sets are not the independent #180 benchmark.
- The learned conic's coverage and false-accept behavior remain the limiting
  questions. Non-FITA and multi-face probes found plausible wrong circles
  between spots; thin-evidence gating is therefore safety-critical.
- Host-harness timings exist only: the two-proposer dump (classical +
  learnedRim, 231 photos) has median 172 ms/photo (p90 239, max 668), and
  learned-conic calibrate alone has median 118 ms (p90 123, max 234). The
  three-proposer default runs them sequentially in one isolate, then
  re-verifies the winner during recognition; no device, cold-load, memory or
  thermal numbers exist. The saved `production.json` dump predates
  `learnedConic`, so the old conic-vs-production comparison does not measure
  the default configuration.
- **Production enablement is ahead of the planned acceptance gate.** #180's
  independent per-face benchmark, false-accept taxonomy, and on-device
  latency evidence remain incomplete. Either record explicit acceptance of
  that risk or make the path opt-in until the gate is met.
- The convergence and face contracts exist, but #184 is not fully adopted:
  production/run-record persistence of the complete decision is unfinished.
  WA-specific constants and calibration assumptions also remain, so #185's
  data-only onboarding claim is not yet proven.

## Other product decisions

- **Blank bale is a face, not a third session type.** It reuses free-practice
  end discipline, persistence, history, and grouping. v1 uses a fixed center
  crosshair; aim-point marker styles and photo scoring are deferred. PR #196
  is merged; #194 tracks bare-shaft arrow typing.
- **Impact markers represent equivalent arrow-shaft diameter**, not a fixed
  face fraction. Multi-spot faces use the individual spot diameter. An
  equipment arrow diameter overrides the setting; the line-breaker shaft
  radius remains a separate concept. #165 appears implemented on
  `origin/main`.
- Multi-segment rounds derive their segment cursor from scoring arrows. WA
  field faces use explicit zone radii. Full IFAA rounds remain separate work
  under #154–#160.
- Public dataset publication and the optional three-screen quickstart are not
  planned. Custom equipment ordering is parked pending evidence of demand.

## Open work and acceptance gates

### 1. Measure the defaults before changing them

- [ ] Benchmark Task A AI-only, Hybrid, and Peak on-device, including cold
      model load/compile, warm per-photo latency, peak memory, and thermal
      behavior, for full-size 1024 and spot 512.
- [ ] Run the same benchmark for Task B: the three-proposer default, conic
      off, conic only, classical only, and multi-spot sheet fit.
- [ ] Persist complete calibration decision telemetry (all candidates, winner,
      verdicts, disagreements) and Task A per-engine acceptance/dismissal
      outcomes in run records so defaults and arbitration can be decided from
      field data (#184).

### 2. Close Task B's acceptance and rationalization gaps

- [ ] Close or explicitly risk-accept the `LEARNED_CONIC` default-on gate: run
      #180 with a physical-face-disjoint split, tilt/lighting strata,
      independent ring-trace references, false-accept taxonomy, score-impact
      coverage, and confidence intervals; otherwise make the feature opt-in.
- [ ] Rebuild the Task B comparison against production: regenerate
      `debug_out/taskb-compare/production.json` with `CONIC=true` using the
      learned ring-edge evidence. Regenerate probe/adjudication strata under
      the gate policy.
- [ ] Replace run-every-proposer with a measured staged cascade or justify
      running all three; decide whether learned rim regression still earns a
      slot beside learned conic.
- [ ] Carry the verdict/refined homography and rectified image from
      calibration into recognition instead of re-running
      `verifySpotCalibration` on the winner.
- [ ] Unify the evidence source of truth on the learned ring-edge Dart
      pipeline; retire or clearly scope Python palette comparisons and stale
      hard-coded strata; keep parity tests focused on the production evidence
      path.
- [ ] Remove remaining WA-specific calibration assumptions and the OpenCV-only
      automatic-calibration gate before claiming #185; update run-record
      documentation for `learnedConic`.

### 3. Resolve Task A's default and simplify its implementation

- [ ] Decide the default engine from clean-pack, device, and acceptance
      evidence: AI alone versus Hybrid. Decide the full-size threshold (0.25
      versus 0.20) against the product objective on a larger photo-disjoint
      pack; keep spot at 0.25.
- [ ] Simplify merge/NMS: correct or implement the concurrent-engine claim,
      remove duplicate empty-secondary merge/NMS usage and `ai-nms-*` arms
      from active harnesses, and state the Hybrid fallback when the AI asset
      fails.
- [ ] Remove duplicate verification/rectification on the auto-calibration
      path; extend the fast resize or align rectification sizes for
      60/80/122 cm faces.
- [ ] Move retired `taska2.litert` out of bundled `assets/models/`; re-evaluate
      the two Task A exports and two ring-edge exports.
- [ ] Freeze the Task A recipe at zoom-seed1; no more paste/ensemble/TTA
      variants until fresh photo-disjoint data and acceptance telemetry exist.

### 4. Strengthen evaluation and keep documentation aligned

- [ ] Grow the photo-disjoint Task A pack beyond 18 faces / 13 photos; confirm
      the own-photo targets were fresh paper; finalize fresh-photo acceptance
      evidence.
- [ ] Verify the paste-centre separation fix, remove or rename duplicate
      `ai-nms-*` arms, resolve flat-frame success semantics, and extend the
      exact-2× resize fast path to the other rectification sizes.
- [ ] Keep `docs/DESIGN.md`, `docs/TRAINING.md`, `assets/models/README.md`,
      and `training/README.md` aligned with pipeline shape and measured
      defaults.
- [ ] Refresh priorities from the issue board rather than copying its status
      into this file. Close #165/#181/#193 after the quick checks, decide
      #166's scope, and treat #194 as the clear feature follow-up to blank
      bale.
- [ ] Keep the data/community dependencies visible: real target photos (#29),
      150–300 calibration labels (#65), French/Irish consent review and later
      native passes (#51/#58), consecutive same-face pairs (#33), and iOS
      contributor/device access (#30).

## Review lessons

- The branch review found and fixed non-finite heatmap cells becoming
  confidence-1.0 candidates, engine release on undecodable photos, thin-ring
  fits receiving loose gates, complex conic pencils fabricating real roots,
  and the sidecar's stale 0.35 spot threshold.
- It also found the eval-photo overlap. The claim and guard were corrected;
  the original pack was not rewritten. The overlap did not explain away the
  measured F1, but it did invalidate the original “source-disjoint” wording.
- Python gate-policy alignment and deployment-equivalent 1024 experiment
  scoring are part of the evaluation path. Synthetic-label fixes also landed;
  the separate paste-centre separation concern still deserves a direct check.
- Local PR snapshots can be stale. Re-check the branch and PR head before
  using either as delivery evidence.