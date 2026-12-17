# Roadmap / TODO

Working list, ordered roughly by priority. Design context lives in
[DESIGN.md](DESIGN.md); items here are about *doing*.

## Now — housekeeping

- [x] **Get CI green** (2026-12-17). The format gate is fixed
      (2026-12-16) and analyze + tests now pass on Linux. The
      remaining blocker was the Android debug build exceeding the
      30-minute job timeout:
      the runner re-downloads the ~2 GB NDK every run and compiles
      OpenCV for three ABIs. Speedups, in impact order: build one
      ABI (`--target-platform android-arm64`), cache the NDK and
      gradle, cache the native-assets build (`.dart_tool/
      hooks_runner`), split tests and APK into parallel jobs, and
      raise the timeout as the safety net. Separately, opencv_dart
      host builds were broken on macOS with Command Line Tools
      only — fixed upstream in
      [native_toolchain_cmake#53](https://github.com/rainyl/native_toolchain_cmake/pull/53)
      (merged 2026-12-16; the companion
      [opencv_dart#476](https://github.com/rainyl/opencv_dart/pull/476)
      was closed as resolved by it). Local workaround until a
      release carries the fix:
      `tool/bootstrap_opencv_native.sh`. After the first green
      run: enable branch protection requiring the CI check on PRs.
- [x] **First real Android session** (2026-12-17). A physical
      device ran the app on 2026-12-16 — photo capture and the
      scoring flow work (the silent-capture bug found that day is
      fixed). Remaining was: drive a full session end-to-end on
      device — shoot an end, calibrate, let the peak engine propose,
      confirm — with developer mode on
      so failures explain themselves in the chips and console; the
      emulator pass (`flutter_dev` AVD, adb taps + screenshots) can
      ride along as CI-visible evidence.

## Execution order — full-board re-rank (2026-12-17)

After #14's triage, the first green CI run and the first device
session: relationships across the whole board identified, every
open item re-ranked. The sections below keep the per-item detail;
this is the master order. Decisions recorded here: the rulebook
check and countback merge into one pass; per-engine stats land
before M0 (they define the outcome semantics M0 reuses and are
the refinement trigger DATA_SERVICE names); M0 is the long-lead
item — active shooting means every week without sidecars is
labels lost.

**Track A — correctness (indoor season):**

- [x] **#14 duplicate-spot penalty** (landed 2026-12-17) — three
      commits, spec'd in round 4 below. Independent of everything;
      correctness first.
- [ ] **Rulebook verification pass** — the Domain-debts WA round
      check merged with countback/tiebreak: one source document,
      one kind of work. Findings become issues; a confirmed
      compound inner-10 bug is #14-severity.
- [x] **Mid-session new-paper UI** (2026-12-17) — session menu →
      confirmed "New paper from next end"; hole tracking resets at
      the boundary end, the run record's corpus-quality flag
      follows, and the practice phase stays on its own
      transition-carried flag.

**Track B — decisions, cheap now:**

- [x] **Identifier rename — done (2026-12-17), go.** The Dart
      package is `upshot` (115 imports, 32 files), the Android ids
      are `com.github.stefano81.upshot`, the CI artifact is
      `upshot-<tag>.apk`. The drift database file keeps its
      `archery_scorer.sqlite` name — renaming it would orphan
      existing device data; it is an invisible internal detail.
      Consequence of the applicationId change: the next install is
      a new app on the device; the old one (and its data) stays
      until uninstalled.
- [ ] **i18n setup** — S: pick the mechanism, then migrate in one
      sweep. Decided 2026-12-17: #14's UI ships hardcoded English
      like the rest of the app — mid-feature scaffolding costs
      more than one more string. Hard gate: Phase 3(b) M2's
      consent text.

**Track C — the flywheel (start once A lands):**

- [ ] **Per-engine accuracy stats** (Phase 2) — S–M, ahead of
      M0: the refinement trigger, and the outcome semantics M0's
      run records reuse.
- [x] **M0 corpus capture** (Phase 3(a), 2026-12-17) — done, with
      one addition over the original spec: recording is opt-in
      (developer mode + a record switch, default off) — nothing is
      written locally without agreement. New-paper markers and the
      stats semantics remain open and improve coverage/trigger
      quality when they land.
- [ ] **M1–M2 Worker** (Phase 3(b)) — pulled ahead (2026-12-17):
      starts as soon as M0's contract exists, not after it is
      exercised. Adoption is live — a second user since 2026-12-16,
      club-facing branding underway — and only the upload path
      turns remote usage into corpus: sidecars without it trap data
      on other people's devices. The visible feedback loop (images
      + proposals + corrections) is itself an adoption incentive.
      M2 still gated by i18n + consent wording; until then,
      share-sheet sidecar exports from consenting early users
      bridge the gap. M3 (data rights) rides with M2.
- [ ] **M4 → LearnedLocalEngine → M5 → Phase 4** — triggered by
      the accuracy signal plus corpus size; [TRAINING.md](TRAINING.md)
      is the contingency design. Learned alignment fires only if
      the classical port's measured success rate stalls
      (2026-12-17 model-vs-classical discussion).

**Track D — photo quality (paced by photo availability):**

- [ ] **Auto-calibration port** (Phase 2) — validated direction;
      its test set is the real-photo rounds. Deliberately parallel
      to Track C, not behind it: the run records measure this
      port's field success rate, and that measurement — not
      intuition — decides whether learned alignment is ever built.
      Tap friction suppresses the corpus, so the port is days-sized
      and lands while the service is built, not after.
- [ ] **Real-photo rounds** (Phase 2) — recurring, eyes-on;
      validates the port, builds the 3-spot regression set.
- [ ] **HEIC captures** (Phase 1) — jump ahead if the camera
      shoots HEIC, else rides.

**Track E — convergence / seasonal:**

- [ ] **3-spot recognition** (Phase 2) — convergence of #14's
      spot machinery, the rulebook pass's 3-spot definitions,
      per-spot calibration, and 3-spot photos.
- [ ] **Field faces + multi-segment rounds** (Domain debts) —
      outdoor season; multi-segment wants the rulebook pass.
- [ ] **Cross-session face continuity, iOS for real, store
      listing** — continuity plugs into the new-paper seam; all
      want the rename settled.

Relationship notes that drove the rank: #14 and the rulebook
pass are correctness siblings (the pass may surface the next
#14); new-paper markers feed corpus coverage; auto-calibration
and the photo rounds validate each other; #14's
derive-don't-store decision is compatible with the Phase 3 run
record by design — it stores raw values (line-breaker already
forces that), and raw values are what training labels want.

## Next — features

- [x] **Session history & resume.** The DB writes sessions nothing reads.
      Recent-sessions list on the start screen (date, round, total, X),
      detail view (reuse the summary), and *resume* for incomplete
      rounds — `loadSession()`/`ScoringSession.restore()` already exist
      and are tested; the controller just needs to load into
      `sessionProvider`.
- [x] **Tap-on-target widget.** Painted target face (CustomPainter),
      tap → face-normalized coordinates via `scoreArrow`, spot layouts
      for 3-spot, `lineBreaker` toggle surfaced. Doubles as the manual
      input mode and the recognition-correction UI.
- [x] **Stats beyond totals.** Per-distance trends, equipment
      comparison, group spread (needs arrow positions from the widget).

## Feedback round 1 — issues #1–#6 (triaged 2026-12-16)

First external feedback (florenzi002). All six are feasible; ordered
by impact-to-effort below, with the two big ones (#3, #2) split into
phases. Issue text on GitHub; one-line assessment each:

- [x] **#1 Flag incomplete rounds in History** — S, low risk. All
      the data is already in `SessionSummary`
      (`roundArrowCount`, `arrowCount`, `scoringStarted`); only the
      `_historyTiles` trailing widget needs a three-way split:
      complete / incomplete with `X/N arrows` progress / free
      practice, which is never "incomplete". Pure UI, quick win.
- [x] **#6 Migrate to Material Symbols icons** — S–M, low risk.
      14 `Icons.*` usages across two screens plus icon finders in
      one widget test. Land before #5 so the keypad restyle sits on
      the final icon set. Care points: font bundling/tree-shaking,
      visual QA against the custom equipment SVGs.
- [x] **#5 Ring-colored score keypad** — S, low risk. Extract the
      WA palette from `_FacePainter._zoneColor` into one shared
      helper used by both the face painter and `_ValuePad`; `M`
      goes neutral/outlined so it can't read as a red 8/7. Contrast
      in dark theme is the only real work.
- [x] **#4 Delete sessions from History** — M, low risk, and worth
      landing early: today every accidental session is permanent.
      Transaction delete (arrows → ends → photos → session) on the
      repository; orphaned photo files cleaned at the controller
      seam (the repository deliberately holds no PhotoStore
      reference) by re-checking the hash against remaining `Photos`
      rows after the commit; confirmation dialog in the UI; clear
      `sessionProvider` if the deleted session is open.
- [x] **#3 Per-session grouping & spread stats + over-time replay**
      — L, split in two phases:
      - [x] (a) `GroupStats` grew median radius (robust to single
            flyers) and the centroid is surfaced as an on-face
            offset; a per-session stats view (median / mean /
            spread / group center, per end and overall, in cm)
            reachable from the summary view, history and the live
            session menu.
      - [x] (b) the animated replay: play/pause + scrubber (one
            arrow per 600 ms), impacts accumulating on the face
            (earlier ends dim, current end bright) with the
            evolving cumulative group circle and end centroid via
            `TargetFaceView`'s new group overlay, a tap-to-seek
            end-by-end median-grouping trend chart, and a
            "Replay session" entry on the stats view.
- [x] **#2 Full equipment profile management** — XL, phased, one
      design decision first (see Open decisions). Un-defers what
      DESIGN.md parked deliberately. Split into sub-issues: #7
      specs persistence (schema v4→v5, versioned JSON column) —
      landed 2026-12-16, storage decision recorded in DESIGN.md —
      and #8 management screen (create/edit/duplicate/archive;
      landed 2026-12-16 with the unit-aware editor and the
      createdAt-preserving upsert) are phase (a); #9 type-specific
      fields and sight marks is phase (b) — landed 2026-12-16;
      #10 setup summaries in session detail/stats is phase (c) —
      landed 2026-12-16.
      (c). Execution order per the round-3 re-rank below:
      #7 → #8 → #13 → #9 → #10.

## Feedback round 2 — issues #11–#12 (triaged 2026-12-16)

- [x] **#11 Hold the completed end before clearing the slots** —
      S–M, pure UI. The instant the last arrow lands, the panel
      flips to blank slots and only a SnackBar shows the total —
      no chance to verify arrows and total together. Leaning the
      timed hold (~0.8 s with a countdown bar, undo live, next tap
      skips ahead) over an explicit confirm button: a confirm tap
      per end would tax competition tempo. The domain's
      auto-advance stays as is; the hold is presentational. The
      scoring-flow tests drive straight through end completion, so
      the test rework is the bulk of the effort.
- [x] **#12 Move line-breaker to session creation** — M, one
      coherent vertical slice: a labeled switch in the round and
      free-practice sheets, `lineBreaker` persisted on the session
      (schema bump), fed into `_effectiveFace`, and the titlebar
      toggle removed — a scoring rule is session state, not UI
      state. No sub-issues: single migration, single screen.
      Landed as schema v4 — #7's specs column becomes v4→v5.

## Feedback round 3 — issue #13 + complexity re-rank (2026-12-16)

Re-ranked the open board by complexity after #11/#12 landed (they
hardened the suite's navigation assumptions — scrolling setup
sheets, `ensureVisible` — which #13 is about to touch again):

- Complexity, simplest → hardest: **#10 (S–M) < #7 (M) < #8 (M)**
  **< #13 (M) < #9 (M–L).**
- Execution order is dependency-forced, not complexity order:
  **#7 → #8 → #13 → #9 → #10** — #10 is the simplest slice but
  the most data-gated; #9 is the hardest but second-to-last.

- [x] **#13 Card-based Home screen** — M, but not where it looks.
      The widgets are trivial; the cost is (a) the widest test
      migration on the board — every start-screen flow gains a
      navigation hop, and history relocating to Home reworks the
      #1/#4 test flows — and (b) a hard coupling: the "Manage
      equipment" card has no destination until #8 exists. Hence
      its slot between #8 and #9: restructure navigation once,
      while the suite is already being touched, not after #9
      piles more onto the start screen.

## UI/UX round (2026-12-16, after the equipment track)

A code-level review of every screen — repetition, consistency,
affordance, flow. Ten fixes landed:

- [x] Stats reload on every visit (`autoDispose`) — deleted and
      new sessions no longer linger until an app restart.
- [x] The round summary reads like a scorecard (chronological);
      the live shooting strip keeps newest-first on purpose.
- [x] History rows carry visible overflow menus (Delete, Grouping
      stats) instead of swipe-only delete.
- [x] End-strip chips wear their ring colors — the deferred half
      of #5.
- [x] Two-line per-end rows in the session stats view.
- [x] Replay chart and scrubber carry semantics labels.
- [x] Equipment comparison averages are arrow-weighted, matching
      the distance trends.
- [x] Target face and swipe-delete affordances announced to
      assistive tech.
- [x] Undo is an icon beside the end total — one tap from the
      pad, live during the hold.
- [x] Rounds grouped Outdoor / Indoor on the setup screen.

Open notes: i18n (all UI strings are hardcoded English — a
prerequisite for the club-scale open-source direction, cheapest
done incrementally), and the two adjacent icon buttons by the
equipment dropdown (acceptable). Visual verification on a real
device remains the reviewer the code cannot be.

## Feedback round 4 — issue #14 (triaged 2026-12-17)

- [x] **#14 Duplicate-spot miss penalty on multi-spot faces**
      (landed 2026-12-17, three commits: domain, UI, repository) — M,
      a correctness bug, and top of the dev queue. On a 3-spot
      face, two positioned arrows in the same spot within one end
      must leave only the lowest-scoring arrow counting; the
      higher one(s) score M (X ranks above 10, so an X paired with
      a 10 on one spot is the X that turns M). Today `addArrow`
      appends blind and every read path sums raw `arrow.value`:
      `ShootingEnd.total`, `_EndPanel`'s running total, and — the
      one path that bypasses `ShootingEnd` entirely — the history
      summary aggregation in the repository, which joins arrow
      rows directly. Two design decisions before coding:
      - **Derive, don't store.** Compute the penalty at read time
        from the end's positioned arrows (group by `spot`, only
        arrows with `hasPosition`), keeping raw values in the
        model and DB. Undo is then trivially correct (a pure
        function of the current arrows), positions stay intact
        for hole tracking and the Phase 3 flywheel, and there is
        no schema bump. Cost: the repository summary query groups
        its joined rows per end — it already selects everything
        needed (`spot`, nullable `x`/`y` are persisted) and the
        aggregate is order-insensitive, so no ordinal is needed.
      - **Scoring-phase ends only** (round *and* free practice —
        both feed `stats`); practice ends stay penalty-free and
        unmarked, because nothing is scored there and an M would
        lie. Value-pad arrows (`!hasPosition`) never trigger the
        penalty even though they default to `spot = 0`.
      No sub-issues: one vertical slice through three layers that
      all hang off a single domain helper. Land as three commits —
      (1) domain helper + `ShootingEnd`/`SessionStats` spot-count
      plumbing + unit tests, (2) `_EndPanel`/`_EndsStrip` effective
      notation, running total and visual cue + widget tests,
      (3) repository summary aggregation + tests. Ranked above
      Phase 3(a) and the Phase 2 open items: a silently wrong
      competition score outranks any missing feature, it depends
      on nothing else on the board, and it pre-builds the
      positioned-per-spot machinery the Phase 2 3-spot recognition
      item will need anyway.

## Phase 1 — photo capture (see DESIGN.md "Input strategy")

- [x] `PhotoStore` (content-addressed files, SHA-256) + image pipeline
      (image_picker → downscale → EXIF strip → store).
- [x] Photo per end; tap-to-score *on the photo* with perspective
      correction — v1 via user-guided four-point calibration (the
      same transform Phase 2's detector will solve automatically);
      automatic ring-based homography can refine this later.
- [ ] **HEIC captures.** A camera saving HEIC produces photos the
      pure-Dart decoder rejects; the failure is now reported (with a
      HEIC hint) instead of swallowed, but converting at capture
      time or decoding HEIC outright is still open.

## Phase 2 — assisted recognition

- [x] `LocalCvEngine` (OpenCV on-device): face detection, ring mapping,
      hole detection → `ArrowCandidate` list.
- [x] Confirmation UI: unmatched candidates highlighted, known-hole
      matches dimmed but promotable, arrow-count gap ("2 arrows
      missing — tap where they went"), provenance recorded
      (`recognized`/`corrected`).
- [x] **PeakEngine (2026-12-16).** Disk-template peak detection,
      ported from the debug-harness prototype after real-photo
      testing showed the blob engines lose whole clusters of
      touching holes to the area filter and fire on creases via the
      light sign. Now the default engine; thresholds tunable in the
      settings panel under developer mode.
- [ ] **Second real-photo round.** The peak engine is validated on
      exactly one photo (the framed 40 cm WebP); run it over the
      remaining `debug_photos/` shots — a close-up with arrows
      still in (out of v1 scope, but a stress test) and a zoomed-out
      whole target — and keep collecting real photos: numbers from
      `tool/recognition_debug_test.dart`, verdicts from eyes on the
      overlay PNGs in `debug_out/`. Every round feeds the per-engine
      accuracy story and, later, the training set.
- [ ] **3-spot recognition.** v1 recognition is single-spot on
      standard WA faces (40–122 cm) only; the vertical and triangular
      3-spot layouts need per-spot calibration and rectification
      first, plus multi-face detection in the photo.
- [ ] **Per-engine accuracy stats.** Arrows already record the
      engine id and provenance; surface the recognition rate per
      provider (and per face size) in the stats screen — the point
      of keeping the engines selectable.
- [ ] **Auto-calibration on real photos.** The rim-seeking estimator
      fails whenever the rim blends into the background (dim indoor
      photos — diagnosed 2026-12-16); the validated direction, zone
      color radial profiles around inner rings, is prototyped in
      `tool/photo_stats_test.dart` and needs porting. Afterwards, a
      second concentric ring can pin the true perspective (the
      estimator is affine-only v1).

## Phase 3 — recognition data flywheel & learned engines

Restructured 2026-12-16 for club-scale open-source adoption: both
tasks (hole detection, alignment) stay on-device; the cloud only
collects labels for periodic offline refinement. Service detail,
provider inventory, and its milestone sub-roadmap live in
[DATA_SERVICE.md](DATA_SERVICE.md); the decision rationale in
DESIGN.md ("Decided", 2026-12-16). Capture (a) is pure-local and
can land before any cloud exists.

- [x] **(a) Corpus capture (local only), 2026-12-17.** Persist what
      the photo-scoring widget throws away: engine id + params
      version, calibration (mode, four taps, homography, auto-failure
      and re-do flags), every `ArrowCandidate` with its outcome —
      accepted / moved (proposal→final delta) / dismissed / missed —
      and known-hole coverage (hole subtraction already computes it;
      low coverage marks club-shared faces where dismissed ≠ false
      positive). Written as a PhotoStore sidecar (JSON keyed by the
      photo's content hash, appended per run) — no schema bump, so it
      dodges the #7/#12 v4/v5 queue — and swept by the same
      orphan-cleanup path #4 added. Share-sheet export from the
      photo viewer. Opt-in beyond the original spec: recording needs
      developer mode AND the record switch — nothing written locally
      without agreement.
- [ ] **(b) Collection service** (DATA_SERVICE.md M1–M3; detailed
      spec drafted in [WORKER_DESIGN.md](WORKER_DESIGN.md)): the
      opt-in setting (off by default; consent text covering training
      and publication), device-keypair registration, signed run
      uploads through the Worker into R2, per-device quotas,
      delete-my-data. Re-prioritized 2026-12-17: begins as soon as
      (a)'s contract exists rather than after it is exercised —
      adoption is live (second user, club branding underway) and
      remote usage only becomes corpus through the upload path.
- [ ] **(c) Training loop** (dev-time, periodic; DATA_SERVICE.md M4):
      export → local train on the dev laptop (YOLO11n; Kaggle only
      as an escape hatch) → eval against held-out corrections
      (task A) and calibration taps (task B) → TFLite → GitHub
      Release. Human-in-the-loop gate, no auto-deploy.
- [ ] **(d) `LearnedLocalEngine`** (task A): TFLite via
      `tflite_flutter` behind `ArrowRecognitionEngine`; the classical
      engines stay the default and the fallback. Task B prefers the
      classical second-ring homography (Phase 2 open item) — the
      accumulated taps are its eval set; a learned keypoint detector
      only if contour extraction keeps failing on glare/blur. The
      full training design for both tasks is the contingency in
      [TRAINING.md](TRAINING.md), triggered by measured failure
      rates, not by default.
- [ ] **(e) Publication**: HF dataset of rectified crops
      (de-identified by construction), CC BY 4.0 leaning; weights on
      Releases.

## Phase 4 — photo backup & remote fallback

Rides the Phase 3(b) Worker — one auth surface, one deployment.

- [ ] `RemotePhotoStore` on R2 (S3-compatible API) behind the existing
      `PhotoStore` interface, uploading via the Worker's presigned
      URLs. The same Worker is the seam for the future sync backend.
- [ ] `RemoteRecognitionEngine` via a `/recognize` proxy endpoint on
      the same Worker — fallback only if on-device accuracy
      disappoints (escape hatches: self-hosted Roboflow
      Inference, Modal).

## Domain debts (before competition use)

- [ ] Verify WA round definitions against the current rulebook —
      especially compound indoor inner-10-only and the outdoor 6-zone
      face. All seeded rounds carry their assumptions in doc comments.
- [ ] Countback/tiebreak rules for round comparisons.
- [x] Mid-session "new paper" action (2026-12-17) — session menu,
      confirmed, schema v6.
- [ ] Field faces (6..1, no X ring) and field rounds.
- [ ] Multi-segment rounds (distance changes mid-round) — currently
      rejected with `UnsupportedError`.

## Open decisions

- Cross-session face continuity for hole tracking.
- Sync backend design (schema is already sync-friendly).
- ~~Equipment specs storage for #2~~ — decided 2026-12-16 (#7):
  one versioned-JSON column, bow-family-shaped documents; see
  DESIGN.md "Decided".

## Later

- iOS for real: Xcode + CocoaPods setup when it stops being
  "open to it".
- App icon, branding, store listing — only if public release ever
  happens.
