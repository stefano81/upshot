# Upshot — Design

Personal archery scoring app: training log and competition scoring for a single
archer, with photo-based arrow recognition as the long-term input method.

- **Platforms**: Android first, iOS open (Flutter, `android` + `ios` targets only)
- **Application ID**: `com.github.stefano81.upshot` (renamed from
  `…archery_scorer`; the drift database file deliberately keeps its
  `archery_scorer.sqlite` name — renaming would orphan existing device data)
- **Data**: local-first (on-device SQLite), designed for a future sync/backup
  backend without a migration rewrite

## Product requirements

- **User**: one archer (the developer). Competition-grade correctness of
  scoring rules; no accounts or multi-user support required. The one
  exception to solo scale is the data service
  ([DATA_SERVICE.md](DATA_SERVICE.md)): the open-source release implies
  club-scale adopters, but that is opt-in telemetry — the app itself
  never gains multi-user state.
- **Disciplines** (first-class from day one):
  - Indoor target — 18 m, 40 cm faces, single and 3-spot
  - Outdoor target — metric distances, 122 cm / 80 cm faces
  - Field / 3D — marked/unmarked distances (paper faces first; 3D animal faces
    are out of scope for now)
  - Free practice — ends of a chosen count or unlimited (a Next press closes
    the unlimited end), any distance, no round structure (#106)
  - Blank bale — tuning and form work on a ringless target: impacts are
    recorded as positions against a center aiming point, and the grouping
    statistics are the readout (#193)
- **Competition support**: official rounds (e.g. WA 720, WA indoor), ends of
  3 or 6 arrows, running totals, X count, countback rules.
- **Practice ends**: competitions commonly shoot a few practice ends
  (commonly 3 arrows each, sometimes more) before scoring starts.
  Practice arrows are recorded but never scored, and the
  practice→scoring transition is always an explicit user action — it
  never happens automatically, and undo does not cross it. Whether the
  faces were changed after practice is captured at that transition,
  because it decides whether practice holes remain known holes (see
  "Hole subtraction").
- **Equipment profiles**: sessions are tagged with an equipment profile
  (recurve / compound / barebow / traditional / longbow / historical / other,
  with free-form attributes) so score shifts can be correlated with setup
  changes.
- **Photos**: one photo per end is captured for scoring; retention
  follows the photo-retention decision below (transient
  unless consent or the developer switch persists it; resolved
  upload entries are consumed unless the keep-photos switch holds
  them). Backup decided: Cloudflare R2 behind a Worker proxy (see
  "Decided"); the `PhotoStore` abstraction isolates the
  implementation.

## Input strategy (phased)

Photo recognition is the north star, but manual input is both the foundation
and the permanent fallback/correction path. The tap-to-score UI is shared: it
is the manual input method *and* the correction UI for recognition results.

1. **Phase 0 — Foundation**: manual scoring via value picker and tap-on-target;
   data model; round logic; stats.
2. **Phase 1 — Photo capture**: camera per end, tap-to-score happens *on the
   photo* with perspective correction, so taps map to face coordinates.
   The correction is a homography estimated from a user-guided
   four-point calibration (tap the outer ring's four extremes) —
   deliberately the same transform an automatic detector solves in
   Phase 2, so the calibration UI doubles as the correction UI for
   its output. A confirmed capture opens photo scoring immediately
   (nobody photographs an end they do not want to score on), and a
   failed capture reports itself — never a silent no-op.
3. **Phase 2 — Assisted recognition**: on-device OpenCV — detect face, compute
   ring geometry, detect holes, propose arrows, user confirms/corrects.
4. **Phase 3 — data flywheel & learned engines**: corrections and
   calibration taps accumulate as labels (opt-in telemetry via the
   data service, [DATA_SERVICE.md](DATA_SERVICE.md)); a learned
   detector trains on them periodically and ships bundled as TFLite.
   A remote recognition engine remains a Phase 4 fallback.

### Recognition feasibility notes

- Photos will not be straight-on; concentric rings allow computing a
  homography to correct perspective before scoring.
- **Scope v1: holes only** (photo taken after arrows are pulled). Detecting
  arrows still stuck in the boss is much harder (shafts occlude the face) and
  is not planned.
- 3-spot faces: three small faces per image — more geometry, same approach.
- Indoor hall lighting/glare is the main image-quality risk.

## Data model

Core decisions:

- **Face-normalized coordinates**: arrow positions are stored as `x, y` in
  units of the target face radius, with `(0, 0)` at the center and the face
  edge at `±1`. This makes ends comparable across distances and face sizes
  (a 70 m / 122 cm end and an 18 m / 40 cm end produce directly comparable
  group statistics).
- **Arrow provenance**: every arrow records how its score was determined —
  `manual | recognized | corrected` — which later doubles as a measure of
  recognizer accuracy.
- **Sync-friendly identity**: all user-data rows carry a UUID (in addition to
  the local integer primary key) and `created_at` / `modified_at` timestamps,
  so a sync or backup backend can be added later without re-keying.
- **Config vs. user data**: round and face definitions are seeded
  configuration, not user data; they are versioned with the app.

Entities:

- `EquipmentProfile` — id (UUID), name, type (recurve | compound | barebow |
  traditional | longbow | historical | horsebow | other — a hybrid of World
  Archery's and IFAA's bowstyles plus the Mongolian horsebow, stored as
  text so the set can grow without schema changes), free-form attributes
  (JSON), archived flag. Archiving is the
  soft removal (sessions keep resolving the profile); deleting (#94) is the
  hard one — referencing sessions are unlinked, their scores and dates stay,
  and the soft `equipmentId` reference resolves to none. Equality is id-based:
  the repository re-creates instances on every stream emission, so UI
  selection state (e.g. dropdown values) must match by identity key, not
  instance — and a rename keeps a stale copy equal to the fresh row. Each
  type renders a distinct stroke glyph (`EquipmentTypeIcon`, assets/icons/):
  recurve = recurve-profile bow with sight and stabilizer, compound = cams,
  barebow = plain D-profile bow, traditional = plain recurve-profile bow,
  longbow = tall shallow D, historical = siyah recurve, other = bow and
  arrow; horsebow shares the historical glyph until its own lands. No open icon set
  distinguishes bow divisions (checked Iconify's catalog), so the glyphs are
  original drawings designed from scratch in Inkscape by maintainer Fabio
  Lorenzi — provenance in assets/icons/README.md.
- `Session` — id, date, discipline (indoor | outdoor | field | free),
  round definition ref (nullable for free practice), equipment profile ref
  (nullable), practice configuration (end count, arrows per end, whether
  faces were changed after practice), notes.
- `End` — id, session ref, index within session, distance in meters at that
  end (field sessions vary per target), face definition ref, optional photo,
  an `is_practice` flag (recorded, never scored), and a `new_face` marker
  (the physical face was mounted fresh before this end — see "Hole
  subtraction" below).
- `Arrow` — id, end ref, score value, `is_x` flag, `spot` (index of the spot
  hit on multi-spot faces, 0 otherwise), `x`, `y` (face-normalized,
  spot-local, nullable when only a value was recorded), `source`
  (manual | recognized | corrected).
- `Photo` — id, content hash (SHA-256 of stored file), end ref, captured-at.
  Files are stored content-addressed so identical photos deduplicate and
  sync can verify integrity.
- `RoundDefinition` / `FaceDefinition` — seeded config: faces (10-zone
  metric, 3-spot layout, field faces), rounds (ends × arrows × distance ×
  face).

## Architecture

- **UI**: Flutter, Material 3. State management: Riverpod.
- **Settings selectors → fixed geometry** (#132).
  The unit, theme, engine, and calibration `SegmentedButton`s use
  `expandedInsets: EdgeInsets.zero`, so every segment has the same
  width and position in every selection state instead of resizing
  to the selected label. Labels scale down only when a large font
  would otherwise wrap mid-word; the geometry is covered at 360 dp
  with text scale 1.0 and 1.3.
- **New Session hierarchy → Free practice first, Rounds as the
  parent** (#137). Free practice sits immediately after
  equipment and above the round catalogue, so a casual session does
  not require scrolling past every round. Rounds is a `titleLarge`
  semantic header; Outdoor/Indoor are quieter `labelMedium` groups.
  The free-practice tile keeps the same `ListTile` shape and stable
  key as the round tiles. Verified at 360×640.
- **Round formats are explained in the picker and setup**
  (#138). The structural summary (`ends × arrows = total`, distance,
  face, scoring family) is derived from the language-neutral
  `RoundDefinition`, so it cannot drift from the seeded values.
  Concise localized explanations are keyed by stable round ID in the
  UI layer; no database migration. The picker shows the structural
  line, and the setup sheet adds the explanation.
- **Photo-scoring help → concepts first, algorithm names second**
  (#139). A `?` beside Impact detection and Face
  alignment in Settings, and in the photo-scoring view, opens one
  plain-language dialog: what each stage does, that manual scoring
  is unaffected, and how fallback/manual correction works. Hybrid,
  Peak, Holes, AI, Contour and Neural are described in a collapsed
  technical section. Manual scoring, calibration, and proposal
  correction are presented as supported paths, not error states.
- **Field faces → explicit zone radii + one same-face rule**
  (#26). The Book 4 80/60/40/20 cm faces score 6..1
  with no X ring. Their yellow centre and inner yellow are half the
  width of the four black bands, so equal-width metric geometry
  does not apply: `TargetFace.zoneOuterRadiiCm` pins the radii
  fractions (0.1/0.2/0.4/0.6/0.8/1.0) and renderers draw through
  `zoneOuterRadiusFraction`. The 20 cm face's "only the lowest of
  several arrows scores" rule reuses the duplicate-spot helper in
  a single-face mode (`sameFaceLowestOnly`) and rides on every
  round scoring end, including restore; free practice never
  carries it (#207). Field faces are available to
  free practice; full field rounds can build on multi-segment
  rounds.
- **Multi-segment rounds → a derived segment cursor**
  (#27). `ScoringSession` no longer rejects `segments.length > 1`.
  The scoring arrow count selects the current segment; end indices
  stay global across the round, while `face`, `distanceM`, and
  `arrowsPerEnd` are segment-relative. Completed ends, persistence,
  and summaries use the face/spot count of the end's own segment.
  Restore re-derives the cursor from the stored arrows, so no
  migration is needed. Stats and distance trends are per segment;
  the summary shows one section per segment.
- **Persistence**: `drift` (SQLite) for structured data; photos as files via
  a `PhotoStore`, never as BLOBs in the DB. Sessions sync by reconciliation
  (the stored rows are made to match the domain object after every
  mutation — idempotent, crash-safe, one code path) behind a
  `SessionRepository` interface: drift is the implementation, widget tests
  use a timer-free fake because drift's real-async internals do not run
  under flutter_test's fake-async clock, and a sync backend can slot in
  later.
- **Photo pipeline**: `image_picker` → downscale + EXIF strip → SHA-256 →
  `PhotoStore.put()`. The store is an interface (`put`, `get`, `delete`,
  `exists`) so the backend can stay local-only now and gain a remote backup
  implementation later without touching callers.
- **Diagnostics**: failures are surfaced, never swallowed — capture
  failures snack-bar their reason, recognition and calibration failures
  carry it in the status chip, and the persisted verbose-logging toggle
  (settings panel, off by default everywhere —
  diagnostics are opt-in, debug builds included) adds the technical
  reason to the UI and stack traces to the console. Console output
  rides that gate everywhere: `debugPrint` is not stripped from
  release builds, so plumbing (the upload queue, the enrollment
  screen, fire-and-forget persists) logs only through it — the
  queue's `verboseLogging` seam. The never-log list, policy for
  every log statement: no raw image data, private keys or seeds,
  enrollment codes or promotion secrets, full request bodies,
  consent receipts, session content, unrestricted filesystem
  paths, or sensitive headers — log what happened, never the data
  itself.
- **Recognition**: behind an `ArrowRecognitionEngine` interface:

  ```dart
  abstract interface class ArrowRecognitionEngine {
    /// [image] is the (perspective-corrected) target photo.
    /// Returns EVERY hole detected — including ones that match
    /// already-counted arrows; reconciling against history is the
    /// confirmation layer's job (see "Hole subtraction"). NEVER writes
    /// to the database.
    Future<List<ArrowCandidate>> detectArrows(RecognitionImage image);
  }

  class ArrowCandidate {
    final int spot;        // which spot of a multi-spot face
    final double x;        // face-normalized
    final double y;        // face-normalized
    final double confidence;
  }
  ```

  Score value and X for a candidate are derived by the confirmation
  layer via the domain scoring function; engines only report geometry.

  **Hole subtraction**: a photo of the face shows *every* hole since
  the paper was last changed. The confirmation flow computes the known
  holes — all positioned arrows since the most recent `new_face`
  marker on the same spot — and matches them against the engine's
  candidates with a domain matcher (nearest match per candidate,
  tolerance ≈ one hole diameter in face-normalized units). The
  matching is *visible and reversible*:

  - unmatched candidates are highlighted as the new end's arrows;
  - candidates matching a known hole are shown dimmed, and the user
    can promote one back to "new" — arrows sometimes land in an old
    hole or very close to it, and hiding those matches inside the
    engine would lose them unrecoverably;
  - two arrows in the same hole within the *same* end are physically
    indistinguishable in a photo; the mitigation is the arrow-count
    gap ("2 arrows missing — tap where they went"), letting the user
    tap the same position twice.

  Practice ends feed the known-hole set the same way when faces were
  not changed after practice. Known limitation: arrows scored via the
  value picker carry no position and cannot be subtracted
  geometrically; if a face mixes picker-scored and photo-scored ends,
  the user can mark a fresh face to reset tracking.

  Implementations: `HybridArrowEngine` (the default — classical
  `PeakEngine` disk-template peaks plus the real-photo fine-tuned
  `LearnedArrowEngine`, fused at candidate level; in the current
  single-isolate implementation Peak's synchronous pass runs before
  the learned inference, so the two passes do not overlap in wall
  time), `PeakEngine` alone, the Holes choice (`DartCvEngine` pure
  Dart and `OpenCvEngine` on-device OpenCV share one hole-detection
  algorithm), and the fine-tuned **AI** engine alone for comparison.
  The runtime engine id records which implementation actually ran,
  keeping per-engine accuracy measurable from real sessions. The
  settings panel selects the provider deliberately, and every
  non-manual arrow records the engine id alongside its provenance.
  A developer-mode toggle
  (off by default everywhere — the debug surfaces
  are for working on the app, not for whoever holds a debug build)
  makes failures explain themselves and exposes the detector
  thresholds for field tuning. Recognition
  output is always *proposed* to the user for confirmation; confirmed
  arrows are saved with `source: recognized`, user-adjusted ones with
  `source: corrected`.

  **Provenance semantics** as implemented: the value pad and
  painted-face taps are `manual`; confirming a proposal is
  `recognized`; promoting a known-hole match, or positioning an arrow
  by hand once recognition has run, is `corrected` — those taps are
  the recognizer's misses, which is exactly what the provenance
  measures. When recognition fails outright the photo flow degrades
  to plain tap-to-score as `manual`.

  **Calibration**: the settings' automatic mode (the default — the
  chain's worst case is the manual fallback, so defaulting to it costs
  nothing and removes the tap friction) — a chain (`AutoCalibration`): the
  rim-seeking `RingHomographyEstimator` (largest closed contour,
  native OpenCV) first; then the pure-Dart gradient-voting
  estimator (#32): rank-selected Sobel voters elect the center
  (contrast-invariant — the top magnitude quantile, so dim photos
  vote too), the gold→red→blue ink run anchors the rim's scale (it
  ends at ≈0.6 of the rim, and the window between the black/white
  boundary at 1.33× the anchor and background rings beyond picks
  the rim peak — pure geometry decoyed in every direction on real
  photos), and per-ray paper-edge luminance transitions with a
  harmonic polar fit (first harmonics absorb the center offset,
  second the eccentricity) cover gradual rims no gradient ring
  marks. Both stages feed the axis extremes through the same
  four-correspondence form the manual taps produce; v1 approximates
  tilt affinely, falls back to manual taps when both stages refuse
  (a clipped-rim close-up is named as such), and the run record
  names the stage that won. The calibration lives in photo-pixel
  space, so it survives layout changes and hands the recognizer
  exactly the transform it needs (`rectifyToFace`).

  **Scope v1**: recognition targets single-spot faces with standard WA
  coloring (metric 10-zone faces, 40–122 cm). 3-spot faces — vertical or
  triangular layouts — and non-standard colorings are explicitly *later*:
  the rectified image is the one calibrated spot, and the detectors assume
  WA zone colors (a hole reads dark on the light zones, light on the black
  zone).
- **Domain logic** (scoring rules, round math, stats) lives in a pure Dart
  package with no Flutter imports, so it is unit-testable without widgets.

### Noise-aware prefiltering

Real range photos carry impulse noise — isolated extreme pixels,
sensor speckle on dim indoor shots; the salt-and-pepper model is the
honest worst case. For a contrast-based hole detector this noise
attacks in both directions at once: isolated extremes ride the
box-mean contrast response into its tails and threshold into
hole-scale artifact blobs, while specks landing on real holes erode
their edges and contrast. Threshold tuning cannot fix both at once —
a lower threshold finds more true holes and more artifacts, a higher
one the reverse.

The `DartCvEngine` therefore medians the luminance plane (3×3,
edge-replicated borders) before any contrast math. The median is the
one cheap filter that separates the two signal classes at issue:
isolated impulses (a value survives only when ≥5 of its 9-window are
impulses too — deleted outright) and step edges (hole rims, zone
boundaries — passed through at full contrast, where a Gaussian would
smear both). It runs unconditionally, with no knob to leave off,
because the recognition contract guarantees holes ≥ 8 px in
diameter (`recognitionResolution`), a scale a 3×3 window cannot
damage. The other engines (`OpenCvEngine`, `PeakEngine`) keep their
own pipelines for now; prefiltering them the same way is a follow-up
measured against the same scenario.

## Decided

- **Impact markers are equivalent arrow shafts, not face fractions**
  (#165). The painted marker represents the arrow's hole,
  so its size is a physical diameter in millimetres and the same
  arrow occupies a larger relative area on a 40 cm face than on a
  122 cm face. The settings control is labelled "equivalent arrow
  shaft size" and spans 4.0–10.7 mm in 0.1 mm steps: 4 mm covers
  micro/ultra-micro target and hunting shafts, 5–6.5 mm the common
  small-diameter, reduced and standard hunting classes, and the top
  of the range the large aluminum/indoor shafts such as 27/64 in
  (about 10.7 mm). The default is 6.0 mm. An optional
  `ArrowSpecs.diameterMm` measured on the session's equipment wins
  over the setting; free-text shaft models are never parsed for it.
  Multi-spot sheets use the individual spot diameter (20 cm on the
  40 cm sheets), and the photo overlay measures local
  photo-to-widget scale through the homography so perspective does
  not change the physical size. A 1.5 px radius floor exists only
  for legibility on small previews and large faces. Scoring
  coordinates, tap targets and the line-breaker rule are unaffected:
  the shaft radius used for line breaking is a separate concept.
- **No public dataset publication** (#142).
  Contributed images and recognition records are used only for
  operator-controlled recognition training and evaluation. They are
  not published or redistributed as a dataset. This supersedes the
  publication clauses of the earlier flywheel decision and
  conditional-publication refinement: no Hugging Face
  dataset, no CC BY dataset licence, no public dataset release
  pipeline.
  The quarantine/review boundary remains for the private training
  corpus, and local training export plus model-weight releases
  continue under M4/periodic refinement. Consent v3 removes the
  publication purpose and re-prompts existing participants.
- **Task A impact detection → hybrid Peak + distilled AI, default**
  (#130). The production question is best proposal per
  byte and per joule, not the largest model. The research teacher —
  frozen DINOv2-S/14, AnyUp guided upsampling, and a small head —
  reached 0.613 ± 0.007 synthetic F1 over two seeds against the
  current architecture's 0.398 ± 0.029, and cut mean localization
  error to about 0.95 mm. It also exports to LiteRT, but at **353 MB
  and an estimated 305 GFLOPs per inference**: not an app download,
  not an on-device engine. The teacher therefore stays a training
  tool. The original shipped engine was the same 398,707-parameter
  `ArrowHeatmapNet` as before, trained with ground truth plus the
  teacher's soft heatmap/offset targets. The distilled student is
  1.6 MB / ~2.4 GFLOPs and exports through the existing validated
  path. At the original 0.20 operating point (paired with a flat-frame
  guard) the first synthetic comparison was effectively a tie: 0.445
  F1 for the distilled student against 0.450 for the GT-only student.
  The real proxy-label run is worse: 0.043 F1 against the current
  engine's 0.156. The production choice is therefore a **hybrid**:
  combine Peak and the learned AI, merge duplicate
  candidates, boost consensus, and keep single-engine candidates for
  confirmation. This preserves the union's coverage while letting
  agreement raise confidence. A proxy fusion check on the synthetic
  split (GT-trained student + distilled, not the production Peak
  engine) measured union F1 0.488 and consensus F1 0.519 against
  0.427/0.445 for the individual models; it is a design signal, not a
  production benchmark. The hybrid is the default; Peak, Holes and
  AI stay selectable for comparison, every proposal still requires
  confirmation, and a clean pulled-arrow benchmark is the gate for
  any future change of default.

  ```
  Offline (training only)                 On device (per photo)
  ┌──────────────────────────┐            ┌──────────────────────────┐
  │ DINOv2-S + AnyUp teacher │            │ rectified face           │
  │ (353 MB, ~305 GFLOPs)    │            │ 512 × 512 RGB            │
  └────────────┬─────────────┘            └────────────┬─────────────┘
               │ soft heatmap + offset                 │
               ▼                                       ├───────────────┐
  ┌──────────────────────────┐                         ▼               ▼
  │ ground truth + teacher   │            ┌─────────────────┐ ┌─────────────────┐
  │ targets, scale-aware     │──train────▶│ PeakEngine      │ │ learned AI      │
  └──────────────────────────┘            │ disk-template   │ │ 399k, 1.6 MB    │
                                          │ peaks           │ │ heatmap+offset  │
                                          └────────┬────────┘ └────────┬────────┘
                                                   └─────────┬─────────┘
                                                             ▼
                                              merge duplicates + consensus boost
                                                             ▼
                                                       confirmation → scoring
  ```

  The full teacher exporter (`task_a_anyup_export.py`), the original
  student trainer (`task_a_distillation.py`), and the final-fit
  trainer (`task_a_final_fit.py`) live in `training/`; only the
  student is bundled. The original student was synthetic-only; the
  current fine-tune uses reviewed real photographs but does not embed
  them.

  Current state: the bundled student is the zoom-augmented
  real-photo fine-tune (`--arm zoom --seed 1`), exported as
  `taska-zoom-1024` for full-size faces and `taska-zoom-512` for
  20 cm five-ring spots. Host-harness medians are ~11.9 ms total at
  512, ~55.3 ms at 1024 (40.5 inference + 14.8 prep) after the fast
  resize, and ~173 ms for 4-rotation 1024; device measurements remain
  absent. In the current single-isolate implementation Peak runs
  synchronously before the learned inference despite the `Future.wait`
  wrapper, so hybrid wall time is additive rather than concurrent. On
  the clean photo-disjoint pack (18 complete faces from 13 photos,
  1,082 holes) AI@0.25 is F1 0.486 (P 0.682, R 0.377) and Hybrid@0.25
  is 0.472 (P 0.495, R 0.451); at 0.20 they are 0.502 and 0.482.

- **Task A impact detection → real-photo fine-tuned artifact**.
  The current bundled student starts from the
  synthetic-pretrained weights and fine-tunes on reviewed real holes
  with balanced synthetic replay. Its decode threshold is 0.25
  for full-size faces and for 20 cm five-ring spots. The bundled
  weights come from the zoom-augmented recipe (`--arm zoom --seed 1`);
  its 5-fold source-grouped CV on the reviewed bases scored F1 0.599
  at 1024 against 0.485 for the starting checkpoint (delta +0.114,
  95% CI 0.075–0.161), while the shipped artifact scores 0.486 on the
  clean photo-disjoint pack. Source-grouped split experiments and the
  Dart Hybrid harness improved the external check and all three
  held-out real-base splits; fresh source-disjoint photos remain the
  release gate.

- **Task B calibration → arbitrated proposers, Auto default**
  (#127/#128 follow-up). Averaging proposer homographies was rejected:
  their failure modes are not independent noise, there is no calibrated
  confidence to weight with (the regression head returns four points,
  no confidence scalar), and a blend can produce a third plausible
  wrong answer. Automatic calibration instead runs the available
  proposers, verifies each through the existing verify/refine gate
  (rectify → layout check → refine → re-check), and arbitrates
  deterministically: among accepted candidates an accepted
  learned-conic result outranks the classical chain and is exempted
  from the contested-disagreement flag; otherwise stronger verdict
  (pass > can't-verify), then less refinement, ties to the classical
  incumbent; one accepted wins; with none accepted the classical
  candidate goes to today's failure path.

  Single-face proposers are the classical chain (contour → gradient
  vote → zone profile), the learned rim regression head (512 px, four
  rim points), and the learned ring-edge/two-conic bootstrap
  (`LEARNED_CONIC`, default on). All active proposers run
  sequentially in one background isolate on every automatic
  calibration; the learned conic adds a photo-pass and a
  rectified-face ring-edge inference plus geometry. Multi-spot faces
  never enter this path: they use the joint sheet fit. Recognition
  then verifies each spot again before Task A, and an automatic
  single-face winner is currently verified in calibration and again
  in recognition.

  Measured state: host-harness only — the older two-proposer dump
  (classical + learned rim, 231 photos) has median 172 ms/photo
  (p90 239, max 668); learned-conic `calibrate` alone has median
  118 ms (p90 123, max 234). The current three-proposer default is
  sequential, so host time is roughly additive, and there are no
  device, cold-load, memory or thermal measurements. That dump
  predates the learned-conic proposer, so the existing conic-vs-
  production comparison does not measure the present default. The
  forced Contour/Neural modes were retired; full
  candidate/decision persistence (#184) and the independent #180
  benchmark with its false-accept taxonomy are incomplete. Keeping
  `LEARNED_CONIC` default-on is therefore ahead of its acceptance
  gate and remains an explicit open risk.

  ```
                                    photo
                                      │
                       ┌──────────────┴───────────────┐
                       │ single face                  │ multi-spot
                       ▼                              ▼
   ┌─────────────────────────────────────┐   ┌─────────────────────────┐
   │ classical chain + learned rim head  │   │ joint sheet fit         │
   │ + learned-conic ring-edge bootstrap │   │ (template + rim matches)│
   └──────────────────┬──────────────────┘   └────────────┬────────────┘
                      ▼ verify/refine each               ▼ verify/refine each spot
   ┌─────────────────────────────────────┐   ┌─────────────────────────┐
   │ arbitrate (accepted candidates;     │   │ spot homographies       │
   │ conic outranks classical; verdict,  │   └────────────┬────────────┘
   │ then less refinement, then classical│                │
   └──────────────────┬──────────────────┘                │
                      └───────────────┬───────────────────┘
                                      ▼
        ┌────────────────────────────────────────────────────────┐
        │ recognition: rectify → verify each spot → Task A hole  │
        │ detection → scoring                                    │
        └────────────────────────────────────────────────────────┘
  ```

- **Free-practice ends → a choice: count or unlimited**
  (#106). The setup's arrows-per-end slider gains a
  0 position (∞): a chosen count (1–12) keeps the count
  discipline exactly as before — the end fills and auto-advances
  — while unlimited makes a practice end however many arrows the
  archer actually shot, closed by a Next press (the length
  persisted with the session, one end row per declaration; undo
  reopens a declared end by dropping its boundary with the arrow
  it closed on). Competition rounds and their practice phase are
  untouched. The one honest wrinkle, accepted: an unlimited
  session killed mid-end restores with its partial row hardened
  into a declared end — one undo press reopens it. Run records
  carry `arrowsPerEnd: null` for the unlimited setting; a chosen
  count records the count.
- **Ending a session is final, parking is not** (#164).
  Back parks the live session and history resumes it; the explicit
  **End session** action is a separate, confirmed transition that
  sets `Sessions.ended` (schema v9) and opens a read-only summary.
  Ended sessions keep their score, including a partial current end,
  and remain in history/statistics with completed-end progress
  (`Ended · 5/6 ends`), but accept no further arrows or transitions
  and expose no resume path. The migration defaults `ended` to
  false, so pre-#164 sessions keep their existing park/resume
  behavior. Free practice uses the same final-end action.
- **Free practice applies no competition spot discipline** (#207).
  The WA duplicate-spot rule — and its Book 4 20 cm same-face
  lane — presumes competition: one arrow per spot. Practice is not
  a competition, and grouping arrows on one spot is what practice
  is *for*, so free-practice ends never penalize, at any end size.
  The session kind decides, not the end's shape: rounds keep the
  rule on scoring ends (round practice ends never carried it),
  free practice builds its ends without a spot count, and the
  earlier training-end boundary — ends past the spot count kept
  every score — is retired together with its carve-out. The
  same-face lane now waits for field rounds (#154–#160), since
  field faces currently reach the app only through free practice.
  Like the rule itself the decision is derived at read time:
  history re-derives past free-practice sessions without the
  penalty (raw arrows unchanged, totals can only increase).
- **Blank bale is a face, not a session type** (#193).
  Tuning sessions are free practice on a `blankBale` face: a straw
  circle with a center crosshair, no rings. Blankness lives on the
  `TargetFace` — not a third `BlankBaleSpec` beside round/free —
  because everything a tuning session needs (end discipline,
  unlimited ends, undo, resume, history, reflections, grouping
  statistics) is already the free-practice engine; a parallel spec
  would fork every session-shape switch for a cosmetic label.
  `scoreArrow` returns 0 on a blank face, so arrows record position
  only; the scoring surfaces (value pad, totals, averages,
  distribution, distance trends, photo recognition) are gated on
  the face flag, and the readout is group statistics — centroid,
  spread, per-end and whole-session — against the aiming point.
  No schema change: the face id (`blank-bale-122` …) persists in
  the existing free-practice columns. Deferred: aiming-point
  marker styles (v1 draws the one crosshair-with-dot); photo
  scoring on a bale.
- **Photo backup → Cloudflare R2**. 10 GB free tier with
  egress always free, S3-compatible API — slots behind the `PhotoStore`
  interface; the original sketch used presigned URLs minted by a
  Cloudflare Worker, superseded by the streaming-proxy refinement
  below. Volume: one photo per end, ~1.5 MB after
  downscale ≈ 700 MB/year, so the tier has years of headroom. Rejected:
  Firebase Storage (no longer available on the free Spark plan — Blaze
  with a card on file only), Supabase (1 GB storage, projects pause
  after a week of inactivity), S3/GCS (12-month trials, not permanent).
- **Cloud access topology → thin Worker proxy, no ML from the phone**.
  Anything shipped in an APK is
  extractable, and a no-accounts app must hold *some* secret — so the
  goal is blast-radius minimization, not secret elimination. All
  cloud credentials live as Cloudflare Worker secrets; the app talks
  to one Worker and nothing else. Roboflow was considered
  for hosted training/inference and dropped: its private
  projects carry data-licensing opt-outs, and local training removes
  the third party from the GDPR story entirely. Images stream through
  the Worker via the R2 binding rather than presigned URLs (refined
  in the streaming-proxy design — same posture: the Worker computes
  the key, the client cannot choose it, no listing — plus direct size
  and hash enforcement; spec in [DATA_SERVICE.md](DATA_SERVICE.md)).
  Bearer-token registration is superseded by the
  enrollment procedure — operator-approved identity creation, two
  doors (enrollment codes, pending requests); see DATA_SERVICE.md
  "Enrollment". Training and evaluation happen at dev time; the
  trained model ships bundled as TFLite, so production inference is
  on-device and no image leaves the phone to a third party.
  `RemoteRecognitionEngine` stays a documented fallback behind a
  `/recognize` proxy on the same Worker, and the Worker doubles as
  the seam for the future sync backend — one auth surface, one
  deployment.
- **App icon → generated target-and-arrow mark** (the original mark
  was superseded by the brand logo — see the later entry; the
  generator mechanism below still stands). The app's
  seed green (`#3E7C3A`) as a flat field, the WA five-ring target in the
  exact palette the app renders faces with (lib/ui/target_face_view.dart),
  and a white arrow with a dark outline in the gold — the outline keeps
  the arrow readable across every ring. Generated by
  `tool/app_icon/generate.dart` (pure Dart over `package:image`, which the
  app already depends on) which also installs the iOS AppIcon set and the
  Android legacy + adaptive + monochrome launcher icons; regenerate with
  `dart run tool/app_icon/generate.dart --install .`.
  `flutter_launcher_icons` was rejected: its `cli_util` constraint
  conflicts with `flutter_svg`'s `vector_graphics_compiler`, and a dev
  tool shouldn't force a downgrade of a runtime dependency.
- **App name → Upshot; identifier rename done**. The word's original
  meaning is the deciding final shot of an archery match — before it generalized to
  "outcome"; for a scoring app, "the upshot" *is* the score. Short,
  a real word, works at any level of seriousness. The rename covers
  the whole identifier layer: Dart package `upshot`, application ID
  `com.github.stefano81.upshot`, CI artifacts `upshot-<tag>.apk`.
  The drift database file deliberately keeps its
  `archery_scorer.sqlite` name — renaming would orphan existing
  device data, and it is an invisible internal detail. Consequence
  of the applicationId change: the next install is a new app on the
  device; the old one (and its data) stays until uninstalled.
  Rejected names: *Nock* (pure archery identity but utilitarian),
  *Sagitta* (fitting the CV/geometry soul, but obscure), *FaceValue*
  (nice target-face pun, too cute). Repo/directory name
  `archery-scorer` stays — cosmetic, and renaming the checkout
  costs a session. (The GitHub repo itself was renamed to `upshot`
  with the rebrand — old URLs redirect, and the
  links now name the canonical repo; the checkout directory and
  the sqlite filename deliberately keep theirs.)
- **Recognition data flywheel → opt-in telemetry, thin Worker+R2,
  device-key identity**. Extends the cloud
  decisions above to club scale: both recognition tasks (hole detection,
  alignment) stay on-device — the cloud never runs inference, it
  collects *labels*: the app's agreement/disagreement with its own
  proposals (accepted / moved / dismissed / missed, plus calibration
  taps and failure flags). Participation is a setting, off by
  default, with consent covering private training and evaluation
  only (publication removed, #142). No accounts: identity is a
  device-generated keypair; deletion is a signed request wiping the
  device's R2 prefix; raw artifacts auto-expire; EXIF is stripped at
  capture and again server-side. Roboflow drops out entirely
  (considered and rejected: public-by-default projects,
  licensing-on-by-default): assisted labeling of club-shared faces
  happens locally (CVAT/Label Studio) with pre-annotations exported
  from the app's own engines. Training runs locally on the
  developer's laptop (YOLO11n → TFLite, hour-scale at this corpus
  size) — R2 plus one machine, no third-party training processor in
  the GDPR story; Kaggle/Colab is the escape hatch. The upload
  policy (interesting runs plus a ~10% subsample of clean ones, as
  1024-px re-encodes) keeps free tiers permanent at club scale.
  The corpus stays operator-controlled: no public dataset is
  published. Local training export and model-weight releases
  continue under M4/periodic refinement. Full plan, provider
  inventory, and milestones: [DATA_SERVICE.md](DATA_SERVICE.md).

- **Equipment specs storage → one versioned-JSON column**
  (#7). `EquipmentProfiles.specs` holds a single nullable text column
  with a versioned JSON document — not normalized tables — because a
  document per row matches the text-UUID sync design, the migration
  is a cheap nullable `addColumn`, and field evolution happens in the
  codec instead of the schema. The document is shaped by bow family:
  a common core (draw weight, draw length, string, brace height),
  optional `recurve` (recurve *and* barebow — a barebow is a recurve
  minus accessories), `compound` and `traditional` sections, plus
  `arrow` and free-form notes. The profile's `EquipmentType` decides
  which section its editor shows (#9); the codec itself stays
  family-agnostic and must tolerate unknown versions and unknown
  fields without throwing — an older build reading a newer document
  keeps what it understands, which the future sync backend depends
  on. Numbers store canonically in imperial units (lb, inch,
  grains); the unit-system preference is a display concern.

- **3-spot calibration → sheet-level joint fit**. One
  joint fit of the printed spot layout to every detected rim, over
  three independent per-spot calibrations. Four rim extremes
  exactly determine a homography (8 equations, 8 DoF), so per-spot
  calibration has zero redundancy — localization noise passes
  straight through and a bad rim cannot be outvoted. The sheet fit
  merges all rim evidence: noise averages, a bad rim shows up as
  layout disagreement and is dropped (two rims still exactly
  determine), and the constraints span the whole sheet (the lever
  arm conditions the homography far better than one 20 cm spot).
  Three rims agreeing with the layout is itself the multi-face
  detector, the spot indexer and the false-positive filter on
  exactly the dim photos where rim detection struggles. Manual
  calibration becomes four rim extremes spanning the sheet instead
  of twelve taps — fewer and better conditioned. Caveats handled
  by shape, not by abandoning the merge: paper bow and
  single-visible-spot photos get per-spot refinement in a
  constrained neighborhood after the sheet fit (the same
  coarse→refined cascade TRAINING.md draws for learned task B —
  classical at both stages, and where the true-perspective
  second-ring upgrade lands); template correctness (spot offsets,
  vertical vs triangular, tolerances) is rulebook data pinned with
  the 5-ring spot fix (#16); per-spot provenance (rim seen vs
  derived) joins the run record's calibration fields, flagged in
  the confirmation UI. The recognition work itself is #24.

- **Consent tracking → internal signed receipts, no third-party CMP**.
  The recognition-data consent decision is tracked by
  the collection service itself: the app records the consent-text
  version and timestamp at agree-time, and the signed upload
  requests carry them — the same Ed25519 key that authorizes the
  data attests to the terms under which it was contributed, and the
  D1 row / run-record envelope is the controller's proof (GDPR
  art. 7(1), demonstrate consent). Rejected: external
  consent-management services — web/cookie-banner shaped,
  account-based (the app has none by design), and a third party
  receiving consent telemetry contradicts the consent text's own
  "nothing else leaves your phone". Accepted deliberately (rather
  than excluded via backup rules): Android auto-backup can restore
  the consent prefs onto a new device without its screen showing
  there — harmless by construction, because the Keystore-backed
  signing keypair never restores and enrollment (the upload
  precondition) requires a fresh key, so a restored-consent device
  without one does nothing until it enrolls.
- **Uploads are quarantined until operator review**
  (#122). The hard requirement is that non-target images never reach
  private training or evaluation, not that the service never receives
  one.
  A modified client can bypass any on-device check, so the corpus
  boundary is server-side: image PUTs land in `quarantine/`, export
  reads only `corpus/`, and only the operator can promote an
  artifact after review. Legacy `imgs/` objects predate the
  quarantine and are treated as unreviewed — reviewable, never
  exported directly. Approval re-verifies the artifact hash against
  the run record and copies the exact bytes; rejection and
  corpus-key takedown delete them; every decision appends to
  `image_reviews` without image-derived personal data. Quarantine
  expires after 30 days, the approved corpus after 90. On-device
  screening (#121) remains an accident filter, not a security
  boundary. Rejected: trusting a client-asserted screening verdict
  — a modified client controls it. The incident controls (#123)
  follow the same boundary: `IMAGE_UPLOADS_DISABLED` pauses only
  image writes, revocation blocks future writes, and the
  operator-only purge erases existing bytes and audit rows.
  Revocation and purge are separate deliberate acts — neither
  implies the other.
- **On-device upload screening is fail-closed and queue-local**
  (#121). The queue assesses the exact 1024-px artifact
  before either upload call, using calibration/layout evidence plus
  an on-device EfficientDet-Lite0 `person` detector. Missing/stale
  verdicts, detector errors, and uncertainty never upload. The
  verdict is persisted in the run-record sidecar as
  `RunUploadScreen`, but the upload copy omits it — the Worker must
  not trust a client-asserted safety field. Screening runs in one
  batch per queue pass, then releases the model before uploads;
  inference is lazy and off the UI isolate. This is an accident
  filter, not a security boundary; quarantine/review remains the
  corpus boundary (#122). Non-pass is deliberately silent: no
  notice or retake prompt, because contributors should not be
  annoyed by false positives. Local bytes follow the normal
  share-backlog cleanup once the live end releases them; #125's
  recovery UI is not planned.
- **Admin credential management is operator-only; secrets must be
  distinct** (#119). Token admins and promoted devices
  are bounded to codes and pending enrollments; minting, listing,
  or revoking admin credentials is the operator's alone. A
  token/promoted admin that could mint a bearer would bypass the
  promotion second factor and survive its own revocation. The
  Worker also refuses to start when `OPERATOR_TOKEN` is shorter
  than 32 characters or equals `APP_TOKEN`/`APP_TOKEN_PREVIOUS`:
  the app token is extractable, so reuse would hand every app user
  the operator role. `admins.created_by`/`revoked_by` attribute
  each credential; legacy rows stay NULL rather than being
  attributed to the wrong actor.
- **Residual request/abuse posture** (#119). Per-IP
  rate-limit pseudonyms are `HMAC-SHA256(OPERATOR_TOKEN,
  '<day>:<ip>')`, not bare hashes: a D1-only reader cannot enumerate
  the IPv4 space, the app token cannot key them because it is
  extractable, and operator-token rotation re-keys the counters
  (acceptable for a rate limit). Request bodies are streamed and
  cancelled at cap+1, so chunked/unknown-length bodies are bounded
  too. Admin replay inside the ±5-minute signature window is an
  accepted residual: TLS is required, the window is short, admin
  mutations are idempotent or audited, and a replay cache would add
  a D1 write per admin request for little gain at this scale.
- **Free-practice records omit `arrowsPerEnd`; deterministic 4xx
  is permanent** (#119). The Worker schema accepts
  null or absent `context.arrowsPerEnd`, and the Dart upload copy
  omits the key for free practice — a 422 on a normal record was
  a contract bug, not a transient failure. The queue now treats
  deterministic 4xx (except 401/403/429) as permanent: the record
  is marked failed and never retried, and the pass continues, so
  one bad record cannot starve the backlog behind it. The marker
  is queue-local and never leaves the device; permanent failures
  are retained as dead letters for diagnosis, not consumed with
  the resolved entries.
- **End records → descending order at derivation, raw lists keep
  entry order** (#39). The WA paper-scorecard
  convention: an end's arrows read high-to-low (X above a plain
  10, stable for equals) once the end completes. The sort lives in
  `ScoringSession`'s completed-end views (`completedEnds`,
  `practiceEnds`, `endRecords`) — so presentation and persistence
  (rows are written from `endRecords`) read like a scorecard —
  while the flat `arrows`/`practiceArrows` lists stay in entry
  order. Deciding fact: undo must remove the last-*entered* arrow,
  and the end-hold's mis-tap fix reaches into the just-completed
  end — a reordered raw list could no longer identify it. The end
  in progress keeps entry order too (the slot-filling rhythm);
  rejected live sorting for the same reason the issue did ("the
  slot-filling rhythm and undo follow entry order"). Old sessions
  need no migration: every read path derives through the sorted
  views, and any re-sync rewrites the rows sorted.
- **Photo retention → on device only to share or to debug**
  (the security review's A1). Photos live in memory
  for the session (`TransientPhotoStore`) unless one of two
  volunteering acts asks for persistence: recognition-data consent
  (the photos are the upload backlog — the queue re-encodes the
  1024-px artifact from the stored bytes, offline-tolerant by
  checkpointed backoff) or the developer keep-photos switch
  (recognition debugging wants raw material on disk). The queue
  completes the rule: a fully-resolved entry — its sidecar's every
  record uploaded, or policy-excluded (the ~90% of clean runs the
  subsample never shares) — is consumed, rows before files;
  revocation strips the whole remaining backlog immediately, and a
  photo held by the live end is consumed when the end changes
  (#68); the dev switch holds everything. Start fresh is the
  identity boundary (#143): the queue holds its pass gate across
  forget()+ensure() and strips pending records on both sides, so no
  pre-reset record can upload under the replacement identity;
  records created after the boundary may contribute normally while
  consent remains on. The one accepted loss: an interrupted end's
  photo scoring does not resume after a process kill (the UI
  already falls back to the face view; a re-shot is one tap).
  Android cloud backup stays on for the scores DB and settings but
  excludes the photo store and the secure-storage prefs (a
  restored Keystore-encrypted file is undecryptable junk that
  throws on read — excluded, a restore reads a clean "no
  identity"); device-to-device transfer on 12+ keeps everything.
  Considered and rejected: `allowBackup="false"` (a data-journal
  app's whole value is its history — the zero-effort safety net
  stays) and cloud-backup's `disableIfNoEncryptionCapabilities`
  (the post-exclusion payload is scores and settings — not
  sensitive enough to silently deny backup to lockscreen-less
  users).
- **Sheet-fit rim candidates → ink blobs, not contour ellipses**
  (#24 v1). On the soft indoor photos where 3-spot
  sheets live, spot rims never close under Canny — measured across
  thresholds on the photo that rejected every contour-based path —
  while ink classification reads them: the #21 lesson, applied at
  the candidate stage instead of the refinement stage. Each blob is
  one spot's connected ink disk (centroid + 95th-percentile radius,
  wrapped as a rim candidate), so the contour-era inner-ring
  masquerade is impossible by construction — one spot, one disk —
  and the layout assignment's radius gate stays at 0.2. Known bias,
  owned by the follow-up rather than tolerated: ink classification
  is asymmetric on dim photos (60–90% of a spot's ink), contracting
  measured centers ~10–40% of a rim; the fix is the per-blob port
  of #21's zone-profile ray machinery, not more tolerance.
- **App icon and brand → the Millennium Archers mark, the coin on
  obsidian**. Supersedes the earlier generated mark above —
  the art changed, the generator decision stands:
  `tool/app_icon/generate.dart` renders the mark (source art
  `tool/app_icon/logo_2.png`) into every platform slot — iOS, the
  Android legacy icon, the adaptive layers, the Android 13+
  monochrome silhouette — and the same file lands in-app as
  `assets/icons/logo.png`, shown by the startup splash. The app
  theme derives from the mark's palette (obsidian
  `brandBlack` field, gold accent — retiring the pre-rebrand seed
  green), and the startup splash shows the same composition as the
  launcher icon (coin, gold loading bar) so opening the app has no
  visual jump: a deliberate 1.2 s hold, not a wait — the settings
  load resolves well inside it, a zero-floor provider seam keeps
  the widget suites off the hold, and there is no text, so nothing
  to translate.
- **The mark's source of truth → vector, `assets/icons/logo.svg`**.
  The coin above shipped from a 512 px PNG master —
  opaque provenance, and every output above 512 px (iOS's 1024
  marketing icon) was an upscale. The Inkscape vector redraw of
  the same mark is now the master, cleaned of editor namespaces
  and live path effects, every fill explicit, path data verbatim;
  the figure sits ~2% higher and ~4% smaller than the old PNG's —
  a tracing nudge, invisible at icon sizes.
  `tool/app_icon/export_logo.swift` rasterizes it to the 1024 px
  `tool/app_icon/logo_2.png` this generator consumes (NSImage
  decode — ImageIO reads no SVG on this system, and QuickLook
  flattens alpha onto white), and the README serves the SVG
  directly. Rasters are artifacts of the SVG now: the splash keeps
  `logo.png` until a later cleanup, and platform icons regenerate
  on the next generator run. The mark's gold stays `#B2925D` — a
  hair off the theme's `brandGold` `#AB905E`, kept for fidelity to
  the shipped coin.
- **DartCvEngine impulse-noise handling → 3×3 median prefilter**.
  Salt-and-pepper speckle both fakes hole-scale
  candidates and erodes real holes; thresholds can't fix both
  directions at once, so the luminance plane is medianed before the
  contrast response (see "Noise-aware prefiltering" above). Rejected:
  raising `contrastThreshold` (trades recall for precision, the wrong
  axis); Gaussian smoothing (smears hole rims along with the noise);
  adaptive switching on detected noise level (a second detector to
  get wrong, for no benefit — the median is harmless on clean
  photos).
- **The X ring is session state, not face law**.
  #17 made `hasXRing` honest per face against the WA rulebook;
  that stands as the *default*, with the shooter's override on
  top: non-WA rulesets are real competitions the app should score
  as shot — Vegas-style series (Kings of Archery / the JVD Open)
  count inner tens at 18 m, where WA prints no X. The override is
  chosen at session creation and immutable after, exactly like
  the line-breaker rule (#12) — a scoring rule is session state,
  not a preference. Persistence is a nullable bool (`x_ring`,
  schema v7): null follows the face — pre-override rows unchanged,
  no backfill, #17's "data is not rewritten" holds — and a
  concrete value is the shooter's ruleset. The countback's
  distance class keys on the session's effective rule for the
  same reason: a session that scores Xs ranks by them. Deliberately
  *not* in scope: the KOA recurve twist (the whole gold scoring
  10) needs per-zone value tables in `scoreArrow` — the linear
  `maxValue − zoneIndex` model stands until that lands as its own
  piece of work.
- **Free-practice setup memory → last setup shot, on start**.
  The setup sheet pre-fills with the face,
  distance and end-discipline choice (the slider position, 0 =
  unlimited since #106) of the last free practice actually
  *started* — written when Start is pressed, not on dropdown
  changes: what is worth remembering is the setup the shooter
  shot, not one fiddled with and abandoned. First run falls back
  to the seeded default (18 m, triangular 3-spot, ends of 3); a
  remembered face id the sheet no longer offers resolves to that
  default rather than breaking the dropdown's value contract.
- **Per-zone scoring tables → the exception lane for non-WA
  rulesets**. Supersedes the out-of-scope note in the X-ring entry
  above: the club shoots Kings of Archery (the JVD Open), whose recurve qualification scores the
  *complete* yellow as 10 — two adjacent zones carrying the same
  value, which no linear `maxValue − zoneIndex` walk can express.
  `TargetFace.zoneValues` (innermost first; null keeps the linear
  walk every WA face uses) is that lane, and
  `xRingZoneFraction` (default 0.5, the printed WA ring; 1.0
  spans the whole innermost zone) extends the X region — KOA's
  "X10-X10-10" marks both rings inside the 10-ring boundary as X.
  A const constructor cannot assert the table's length (no
  `.length` in constant evaluation), so the seeded definitions
  carry that invariant in `test/domain/rounds_test.dart`. The
  value pad derives its keys from the face's actual score set
  (the KOA recurve face offers no 9); the painted face and the
  photo overlay take zone colors and the X ring from the same
  parameters. Seeded on WA 3-spot geometry — photo scoring and
  calibration carry over unchanged — three KOA faces and the
  30-arrow qualification rounds for recurve, barebow and compound
  (the "Vegas 300"; the event's 900 is three of them). Still
  unmodeled on purpose: the finals and Joker match-play formats
  and the 10 mm ExtraMiddle tiebreak dot — competition
  structures, not scoring rules, waiting with WA match play.

- **Database encryption → plaintext in the sandbox, decided
  deliberately** (#73). The scores store is plaintext
  SQLite in app-private storage, and that is a decision, not an
  omission. What the database holds — training history, arrow
  coordinates, equipment profiles — is personal but not sensitive
  (nothing beyond the shooting itself), and the store is already
  protected by the platform's own layers: the app
  sandbox (no other app reads it), Android file-based encryption
  at rest, and auto-backup carrying the scores DB and settings
  encrypted by Android to Google's backup store (the photo store
  and secure storage excluded — "Photo retention" above).
  App-level encryption (SQLCipher or equivalent) would add a
  native dependency and a key-management surface to defend
  against an attacker who already owns the filesystem — on a
  rooted device that attacker reads the app's process memory
  anyway, so the key protects nothing that is actually at risk.
  The revisit triggers are named, not vague: a sync backend that
  stores the database server-side, or the planned `Session.notes`
  column landing with content sensitive enough to change the
  calculus — the drift schema is sync-friendly without re-keying
  either way. The one plaintext channel that leaves the sandbox
  on purpose: the backup/export zip (#40) is unencrypted — it is
  user-initiated and user-shared through the share sheet, the
  user owns the channel, and an optional passphrase can ride it
  later without a schema change.
- **Database connection and upgrade invariants** (#178). Every
  file-backed connection enables `PRAGMA foreign_keys` before drift
  opens or migrates it. The schema currently declares no foreign-key
  constraints, so the migration suite also checks the logical
  parent/child relationships directly; `sessions.equipment_id` stays
  deliberately soft. Timestamps are Drift's integer epoch seconds:
  local and UTC `DateTime`s for one instant store identically, and
  reads keep their existing local-time semantics. Enum-like text
  columns tolerate names written by newer builds — equipment type
  reads as `other`, arrow provenance falls back to `manual` (never
  counted as machine-recognized), and nullable reflection fields read
  as unanswered. Frozen v1–v10 fixture databases in
  `test/fixtures/db/` are upgraded to current in CI with schema-shape
  and data-preservation checks. Migrations never seed or rewrite user
  rows; round/face definitions remain code constants, so there is no
  database seed path to overwrite them.

## Open decisions

- Cross-session face continuity: hole tracking currently resets per session
  (`new_face` markers within a session). Free practice across days on the
  same paper would need physical-face identity spanning sessions; decide
  when that use case matters. Tracked in #28.
- Task A: does `PeakEngine` still earn its place in the hybrid?
  Held-out Dart-harness runs show the hybrid's gain over raw AI comes
  from the 5 mm duplicate suppression: AI plus that NMS ties the hybrid
  on the historical 33-face pack (0.496 each) and beats it on the clean
  photo-disjoint pack (AI@0.25 F1 0.486, P 0.682, R 0.377; Hybrid@0.25
  0.472, P 0.495, R 0.451) and at 0.20 (0.502 against 0.482); Peak
  alone scores 0.168. Peak adds recall but many false candidates, and
  the current single-isolate path runs Peak before the learned
  inference rather than concurrently, so it adds real wall time. The
  clean pack is still only 18 complete faces from 13 photos and
  labels may be incomplete, so some Peak-only detections could be real
  unmarked holes. The decision stays open: inspect Peak-only
  detections and check how often users accept or dismiss them in run
  records, together with on-device timings. Drop Peak from the default
  if it still adds no accepted holes.
