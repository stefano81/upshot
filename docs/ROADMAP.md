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
      Update (later that day): every push of the afternoon went red
      on the format gate — four files committed without
      `dart format` across two work streams. Beyond formatting at
      HEAD, a local pre-commit gate (`.githooks/pre-commit`, enabled
      per clone with `git config core.hooksPath .githooks`) mirrors
      the CI check on staged content only, so unformatted commits
      stop at the machine that made them and parallel sessions'
      unstaged edits are never blocked. The gate grew a TypeScript
      branch when service/ landed (2026-12-17): staged service
      files run the Worker's own worker-ci steps — biome
      format:check (formatter-only, the Worker stream's decision,
      landed a0acfdb) and tsc --noEmit. Both are working-tree
      scoped, so they run only when service/ has no unstaged edits
      and defer to worker-ci otherwise.
- [x] **First real Android session** (2026-12-17). A physical
      device ran the app on 2026-12-16 — photo capture and the
      scoring flow work (the silent-capture bug found that day is
      fixed). Remaining was: drive a full session end-to-end on
      device — shoot an end, calibrate, let the peak engine propose,
      confirm — with developer mode on
      so failures explain themselves in the chips and console; the
      emulator pass (`flutter_dev` AVD, adb taps + screenshots) can
      ride along as CI-visible evidence.
- [x] **Release pipeline: Play internal testing + a real About
      section** (2026-12-18). A tag now ships two ways: the signed
      APK on the GitHub release (sideloading, as before but with
      the upload keystore instead of the debug key) and a signed
      AAB on the Play Store's **internal testing** track — chosen
      over closed/production because sharing with authorized
      people should need no review (see
      [RELEASE.md](RELEASE.md) for the one-time console setup,
      which is the remaining manual half). Decisions recorded
      there: Play App Signing via export-and-upload from the same
      keystore (Play and sideload builds share a signature), build
      number = workflow run + 100 (Play's strictly-increasing
      version codes vs. the run counter's rename fragility). The
      settings screen gained an About section — version + build
      number and the repo link — from the same source
      (`lib/app_info.dart`) the M2 upload will use for the run
      record's `appVersion`, so a tester's report and an uploaded
      record name the same build.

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

*Issue coverage (2026-12-17):* every open item on this roadmap now
has a GitHub issue (#15–#31), so the board is visible to
contributors outside this file. Deliberately unfiled: the
M4 → LearnedLocalEngine → M5 chain, `RemoteRecognitionEngine`, and
the store listing — trigger-gated contingencies whose designs live
in TRAINING.md, DATA_SERVICE.md and DESIGN.md, not in scheduled
work.

**Track A — correctness (indoor season):**

- [x] **#14 duplicate-spot penalty** (landed 2026-12-17) — three
      commits, spec'd in round 4 below. Independent of everything;
      correctness first.
- [x] **Rulebook verification pass** (2026-12-17) — the Domain-debts
      WA round check merged with countback/tiebreak: one source
      document, one kind of work. Findings become issues; a confirmed
      compound inner-10 bug is #14-severity.
      Outcome: the flagged compound indoor inner-10 model is
      **correct** (cleared). The pass found two #14-severity
      face-model bugs instead — the retired 122 cm compound outdoor
      face (#15) and 10-zone-per-spot triple faces where WA spots
      are 5-ring 10–6 (#16) — plus phantom X rings on 60/40 cm
      faces (#17), the compound end-structure decision (#18), and
      the countback spec, now filed as #19. Summary and spec in the
      "Rulebook verification pass" section below.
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
- [x] **i18n setup (#22)** (2026-12-17, widened 2026-12-18) —
      gen-l10n with real-file output in `lib/l10n` (no synthetic
      package), every UI string migrated in one sweep, and a
      language picker in settings (System default + endonyms in
      their own language, persisted as `app.language`, null =
      system locale). Thirteen locales: en/it/fr/ga (the club set,
      reviewed), then de/es/nl/pl/pt/pt-BR/cs/hu/tr added after a
      federation-membership survey (de = biggest missing EU
      federation, es = Spain + Latin America, the rest
      opportunistic). The nine additions are best-effort machine
      translations with federation vocabulary where known — every
      one needs a native-speaker pass before real use. Deliberately not localized, recorded here so
      it is a decision rather than an omission: round and face
      names, bowstyle labels and engine names (competition
      terminology archers use cross-language), scorecard notation
      (X/M/digits), unit symbols, and the domain-built session
      titles ('Free practice · 18 m' — no BuildContext there); the
      history date format localizes through intl. The Irish
      translations need a native-speaker pass before club use.
      Hard gate for M2's consent text now passable.

**Track C — the flywheel (start once A lands):**

- [x] **Per-engine accuracy stats (#20)** (Phase 2, 2026-12-17) —
      landed: kept rate (recognized / engine-attributed arrows)
      per engine × face size in the stats screen, unused engines
      shown as empty. Practice arrows count — the rate measures
      the recognizer, not the archer — so the section also shows
      for practice-only sessions (the engine-testing case).
- [x] **M0 corpus capture** (Phase 3(a), 2026-12-17) — done, with
      one addition over the original spec: recording is opt-in
      (developer mode + a record switch, default off) — nothing is
      written locally without agreement. New-paper markers and the
      stats semantics remain open and improve coverage/trigger
      quality when they land.
- [ ] **M1–M2 Worker (#25)** (Phase 3(b)) — pulled ahead
      (2026-12-17):
      starts as soon as M0's contract exists, not after it is
      exercised. Adoption is live — a second user since 2026-12-16,
      club-facing branding underway — and only the upload path
      turns remote usage into corpus: sidecars without it trap data
      on other people's devices. The visible feedback loop (images
      + proposals + corrections) is itself an adoption incentive.
      M2 still gated by i18n + consent wording; until then,
      share-sheet sidecar exports from consenting early users
      bridge the gap. M3 (data rights) rides with M2.
      Landed so far (both 2026-12-17): M1 (register + runs)
      and the worker-side M2 image PUT — hash-verified
      artifacts behind the budget fuse. What remains of M2 is
      app-side: opt-in, consent text, upload queue — and the
      envelope's `appVersion`/`deviceId` fill, using
      `lib/app_info.dart`'s version string so records name the
      build the About section shows.
      **Pre-deployment security gate** (decided 2026-12-17; the
      service takes no real traffic until these land — procedure
      design discussion follows the M2 security review):
      - Operator approval per new device; global daily
        registration cap of 100.
      - Registration requires its own minimal authentication,
        deliberately separate from the Ed25519 identity used for
        storage keys — join permission and data identity must
        not be the same credential (candidate: operator-issued
        enrollment credentials).
      - Keys stay client-minted; the server *authorizes* identity
        creation upon approval — two doors, enrollment codes
        (sync) and pending-request approval (async), decided
        2026-12-18 in WORKER_DESIGN.md "Enrollment procedure"
        (QR scan: #35). Deletion is sticky: re-registering after
        delete-my-data yields a fresh identity, never a revival.
      - Admins: per-admin tokens (shared personally, revocable,
        hashed at rest) or promoted registered devices (no secret
        in transit; admin issue filed). Passkeys and club-level
        permissions deferred until genuine multi-admin scale.
      - EXIF/GPS stripping on the server before storage —
        landed 2026-12-18 (APP1/COM marker drop, 422 on
        unparseable bytes); the app-side strip at encode time
        rides with the app-side M2 work.
- [ ] **M4 → LearnedLocalEngine → M5 → Phase 4** — triggered by
      the accuracy signal plus corpus size; [TRAINING.md](TRAINING.md)
      is the contingency design. Learned alignment fires only if
      the classical port's measured success rate stalls
      (2026-12-17 model-vs-classical discussion).

**Track D — photo quality (paced by photo availability):**

- [ ] **Auto-calibration port (#21)** (Phase 2) — validated
      direction; its test set is the real-photo rounds.
      Deliberately parallel to Track C, not behind it: the run
      records measure this
      port's field success rate, and that measurement — not
      intuition — decides whether learned alignment is ever built.
      Tap friction suppresses the corpus, so the port is days-sized
      and lands while the service is built, not after. #32's
      gradient-voting stage landed 2026-12-17 (zone-color-anchored,
      pure Dart; run records name the winning stage) — the chain
      exists, and #21's port refines it from inside.
- [ ] **Real-photo rounds** (Phase 2; photo donations tracked in
      #29) — recurring, eyes-on; validates the port, builds the
      3-spot regression set.
- [ ] **End-over-end differencing (#33)** (Phase 2) — the classical
      attack on hole-shaped damage: static damage cancels in a
      face-space diff of consecutive same-face photos, new holes
      don't. Paced by the photo pair it needs from the rounds.
- [ ] **HEIC captures (#23)** (Phase 1) — jump ahead if the camera
      shoots HEIC, else rides.

**Track E — convergence / seasonal:**

- [ ] **3-spot recognition (#24)** (Phase 2) — convergence of #14's
      spot machinery, the rulebook pass's 3-spot definitions (#16),
      sheet-level calibration (decided 2026-12-17, see the Phase 2
      entry), and 3-spot photos. The scoring-side triangular
      arrangement (face entry + painted layout) landed 2026-12-17,
      ahead of the recognition work.
- [ ] **Field faces + multi-segment rounds (#26, #27)**
      (Domain debts) — outdoor season; multi-segment wants the
      rulebook pass.
- [ ] **Cross-session face continuity (#28), iOS for real (#30),
      store listing** — continuity plugs into the new-paper seam;
      all want the rename settled.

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

## Rulebook verification pass (2026-12-17) — issues #15–#19

One source document: the current World Archery rulebook, 2026-08-15
edition (Books 2 Events and 3 Target Archery, from WA's official
document library), cross-checked against the 2022-09-01 edition for
dating and Book 4 (Field/3D) for the deferred field faces. Archery
Ireland hosts no rules of its own — the site defers to the WA
rulebook and runs competitions on ianseo — so the WA text is
authoritative for domestic sessions too.

**Cleared:** the compound indoor inner-10-only model is exactly
right ("only the inner 10-ring will score 10, and the rest of the
yellow scoring zone will score 9", Book 2 §7.2.2.3) — `scoreArrow`
reproduces the radial split precisely (10 = 0–1 cm radius, 9 = 1–4
cm on the 40 cm face). The #14-severity suspect the re-rank worried
about does not exist.

**Findings, all filed:**

- **#15 — compound outdoor face (bug, #14-severity).** The compound
      50 m qualification face is the WA 80 cm 6-ring (zones 10–5,
      4 cm ring widths, X = 4 cm diameter, printed diameter 48 cm,
      3–4 per butt) — already so in the 2022 edition; the seeded
      122 cm 6-zone face is retired. Tap values are coincidentally
      identical (same zone fractions), but every physical quantity
      is 2.54× off — cm stats, calibration scale, line-breaker
      fraction — and the picker misinforms. **Fixed 2026-12-17:**
      `compoundFace80` (id `wa-80-6ring`, 48 cm printed diameter,
      zone widths 4 cm, X 4 cm); the retired `wa-122-6zone` id
      restores onto it as a `faceById` alias, so persisted sessions
      keep loading. Stored arrow positions predate the fix and keep
      their old normalization — no data migration (two-user app,
      scores were never wrong).
- **#16 — triple spots are 5-ring (bug, #14-severity).** Each spot
      on the 40 cm triples is a 5-ring face (10–6, 2 cm rings, 20
      cm printed spot; "any arrow missing the outermost blue 6-zone
      will be scored as a miss", Book 3 §12.2.2.2). The app models
      10 zones per spot: taps between 50–100% of the modeled spot
      radius score 5..1 where WA scores M, and cm stats are 2×
      oversized. The compound C-spot split (10 = 0–1 cm, 9 = 1–4
      cm) is already exact — the fix is a lowest-scoring-value
      floor, not a re-tiling. **Fixed 2026-12-17:** the triple
      faces model each spot as the printed 20 cm 5-ring face
      (`diameterCm` 20, `zoneCount` 5 — a re-tiling, not a floor,
      because the normalized unit itself was wrong); cm stats,
      painted spots and the value pad (no 5..1 keys) follow. The
      issue's acceptance line "a tap at 60% of the spot radius
      scores M" conflated the old and new normalization — the
      rulebook-correct behavior (pinned by tests): 60% of the 10 cm
      spot radius is the 8-ring, and only taps beyond the rim are
      misses. Stored positions keep their old 2× normalization —
      same no-migration call as #15.
- **#17 — phantom X rings (bug).** X rings exist only on 122/80 cm
      faces; 60/40 cm faces have none (the compound small ring is
      the 10-ring itself, and short-distance countback is 10s then
      9s with no X criterion). The app records X and xCount at 18 m
      that don't exist in competition. **Fixed 2026-12-17:**
      `hasXRing: false` on the 60/40 cm faces; the compound
      inner-ten boundary is decoupled from the X bit in
      `scoreArrow` (value 10 vs 9 carries it — chosen over keeping
      `isX` as a hidden marker, so the countback's "number of 10s"
      is `countValue(10)`); the pad drops the X key and every X
      count display (live stats row, summary, per-session stats,
      history tiles via `SessionSummary.hasXRing`) hides where the
      face has no ring. Historical isX rows keep their recorded
      notation.
- **#18 — compound 720 end structure (decision).** International
      practice is 24 ends of 3 (each archer on their own face, 3–4
      per butt); the app models 12×6. Decide while #15 touches the
      same round definition. **Decided + landed 2026-12-17:**
      24 ends of 3 — every seeded round models the international
      structure, the end panel matches what the archer does between
      walks, and practice defaults (3 per end) line up with scoring
      ends; clubs running 6-arrow ends use free practice, whose
      arrows-per-end is configurable. In-flight pre-#18 compound
      sessions re-chunk on resume (single-spot face, so no
      duplicate-spot drift; totals are chunk-independent).
- **#19 — countback (enhancement, spec'd).** Long distances
      (incl. 50 m compound and barebow): greatest number of Xs,
      then 10s, then equal. Short distances (18/25 m): greatest
      number of 10s, then 9s, then equal. Xs-first is the current
      order — the reverse of the classic references. Shoot-offs are
      event-only; the app's comparison stops at "equal".

Verified correct, no action: round structures (recurve 70 m on the
122 cm face, barebow 50 m on the 122 cm face, 72 arrows, 12×6; 18 m
= 60 arrows, ends of 3, triple faces at international events with
single-face as club choice), the line-breaker rule and the 9.3 mm
shaft max, #14's duplicate-spot rule (field's 20 cm same-face rule
has the same shape, so the helper generalizes), practice = 3 ends,
and the painted ring colors including the 6-zone compound pattern.

Minor notes, no issues: the 25 m round (60 arrows, 60 cm face,
compound inner-10-only) is unseeded — optional addition; official
round names are now "70m Round" / "Compound 50m Round" / "Barebow
50m Round" / "18m Round", with "WA 720" as legacy branding; the
triangular triple layout is equally legal and folds into the 3-spot
recognition item; field faces confirmed 6..1 with no X (Book 4).

## Phase 1 — photo capture (see DESIGN.md "Input strategy")

- [x] `PhotoStore` (content-addressed files, SHA-256) + image pipeline
      (image_picker → downscale → EXIF strip → store).
- [x] Photo per end; tap-to-score *on the photo* with perspective
      correction — v1 via user-guided four-point calibration (the
      same transform Phase 2's detector will solve automatically);
      automatic ring-based homography can refine this later.
- [ ] **HEIC captures (#23).** A camera saving HEIC produces
      photos the pure-Dart decoder rejects; the failure is now
      reported (with a HEIC hint) instead of swallowed, but
      converting at capture time or decoding HEIC outright is
      still open.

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
- [ ] **Second real-photo round** (photos via #29). The peak
      engine is validated on exactly one photo (the framed 40 cm
      WebP); run it over the
      remaining `debug_photos/` shots — a close-up with arrows
      still in (out of v1 scope, but a stress test) and a zoomed-out
      whole target — and keep collecting real photos: numbers from
      `tool/recognition_debug_test.dart`, verdicts from eyes on the
      overlay PNGs in `debug_out/`. Every round feeds the per-engine
      accuracy story and, later, the training set.
- [ ] **End-over-end differencing (#33).** PeakEngine's plateau is
      hole-shaped damage — creases and tears survive the disk
      template and the zone-sign gate. But the same face is
      photographed end after end and damage is static: rectify the
      consecutive pair into face space (both homographies are in
      the run record), register, normalize, difference — new holes
      appear, damage cancels. The classical attempt at the plateau
      TRAINING.md justifies the learned engine with; gated by the
      new-paper marker. Needs a consecutive same-face photo pair in
      `debug_photos/` — the rounds should start collecting them.
- [ ] **3-spot recognition (#24).** v1 recognition is single-spot on
      standard WA faces (40–122 cm) only; the vertical and triangular
      3-spot layouts need multi-face detection, the printed sheet
      geometry in the domain, and calibration. Calibration approach
      decided 2026-12-17: **sheet-level** — one joint fit of the
      printed spot layout to every detected rim — over three
      independent per-spot calibrations. Four rim extremes exactly
      determine a homography (8 equations, 8 DoF): per-spot
      calibration has zero redundancy, so localization noise passes
      straight through and a bad rim cannot be outvoted. The sheet
      fit merges all rim evidence: noise averages, a bad rim shows up
      as layout disagreement and is dropped (two rims still exactly
      determine), the constraints span the whole sheet (the lever arm
      conditions the homography far better than one 20 cm spot), and
      three rims agreeing with the layout is itself the multi-face
      detector, the spot indexer and the false-positive filter on
      exactly the dim photos where rim detection struggles. Manual
      calibration becomes four rim extremes spanning the sheet (top
      of the top spot, bottom of the bottom spot, left and right of a
      middle one) instead of twelve taps — fewer and better
      conditioned. Caveats handled by shape, not by abandoning the
      merge: paper bow and single-visible-spot photos (extrapolation
      beyond the constraints) → per-spot refinement in a constrained
      neighborhood after the sheet fit, the same coarse→refined
      cascade TRAINING.md draws for learned task B — classical at
      both stages, and where the true-perspective second-ring
      upgrade lands; template correctness (spot offsets, vertical vs
      triangular, tolerances) is rulebook data pinned with #16; and
      per-spot provenance (rim seen vs derived) joins the run
      record's calibration fields, flagged in the confirmation UI.
- [x] **Per-engine accuracy stats (#20)** (2026-12-17). Arrows
      already record the engine id and provenance; the stats
      screen surfaces the kept rate per provider and face size —
      the point of keeping the engines selectable.
- [ ] **Auto-calibration on real photos (#21).** The rim-seeking
      estimator fails whenever the rim blends into the background
      (dim indoor photos — diagnosed 2026-12-16); the validated
      direction, zone
      color radial profiles around inner rings, is prototyped in
      `tool/photo_stats_test.dart` and needs porting. #32's
      gradient-voting estimator (ported 2026-12-17 as the chain's
      second stage, `AutoCalibration` + `gradient_voting.dart`)
      converged on that same zone-color direction from the geometry
      side: the ink run anchors the rim's scale after pure
      geometric peak-picking decoyed in every direction on the
      real photos — the two issues share the anchor, and #21's
      port is now the inner-ring refinement of one estimator
      family rather than a separate technique. Numerically
      verified on the debug photos (`tool/rectified_profile_test`
      .dart); eyes-on overlay verdicts pending. #21 proper — the
      zone-color estimator working when the rim AND the gradients
      are gone — remains open, as does the second concentric ring
      for true perspective (the chain is affine-only v1).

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
- [ ] **(b) Collection service (#25)** (DATA_SERVICE.md M1–M3; detailed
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

- [ ] `RemotePhotoStore` (#31) on R2 (S3-compatible API) behind
      the existing `PhotoStore` interface, uploading via the
      Worker's presigned
      URLs. The same Worker is the seam for the future sync backend.
- [ ] `RemoteRecognitionEngine` via a `/recognize` proxy endpoint on
      the same Worker — fallback only if on-device accuracy
      disappoints (escape hatches: self-hosted Roboflow
      Inference, Modal).

## Domain debts (before competition use)

- [x] Verify WA round definitions against the current rulebook —
      done 2026-12-17 (the rulebook pass above): compound indoor
      inner-10-only cleared as correct; the outdoor compound face
      turned out retired (#15), triple spots are 5-ring (#16), and
      60/40 cm faces have no X ring (#17). All seeded rounds carry
      their assumptions in doc comments.
- [x] Countback/tiebreak rules for round comparisons (2026-12-17,
      #19) — `lib/domain/countback.dart`: Book 3 §12.5.1, long
      distances (X-ring faces, incl. 50 m compound/barebow) rank
      ties by Xs then 10s, short distances (18/25 m) by 10s then
      9s, then declared equal — no shoot-offs. Surfaced in the
      round summary: the completed round is compared against the
      best stored round of the same definition, with a visible tie
      outcome ("ahead/behind/equal on countback") instead of an
      arbitrary order. History stays chronological on purpose —
      it is a journal, not a ranking.
- [x] Mid-session "new paper" action (2026-12-17) — session menu,
      confirmed, schema v6.
- [ ] Field faces (6..1, no X ring) and field rounds (#26) — geometry
      confirmed against Book 4 by the 2026-12-17 pass; the 20 cm
      same-face rule has the same shape as #14's helper.
- [ ] Multi-segment rounds (#27) (distance changes mid-round) —
      currently rejected with `UnsupportedError`.

## Open decisions

- Cross-session face continuity for hole tracking (#28).
- Sync backend design (schema is already sync-friendly; #31 rides
  the Worker).
- ~~Equipment specs storage for #2~~ — decided 2026-12-16 (#7):
  one versioned-JSON column, bow-family-shaped documents; see
  DESIGN.md "Decided".

## Later

- iOS for real (#30): Xcode + CocoaPods setup when it stops being
  "open to it".
- App icon, branding, store listing — only if public release ever
  happens.
