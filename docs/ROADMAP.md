# Roadmap

The ordered board of **open** work. Each item links its GitHub
issue (detail and acceptance criteria live there); design context
lives in [DESIGN.md](DESIGN.md), the data service in
[DATA_SERVICE.md](DATA_SERVICE.md), the training contingency in
[TRAINING.md](TRAINING.md).

How this file works:

- **Open work only.** When an item lands it leaves the board and
  gets one line in [Done](#done); the full reasoning stays in the
  closed issue, the commits, and the design docs.
- **No specs here.** Design reasoning lives in the design docs or
  the issue body, never in a roadmap item.
- **One place per fact.** Data-service milestone status flips in
  DATA_SERVICE.md "Milestones"; decisions are recorded in
  DESIGN.md "Decided".

Deliberately unfiled as issues: the M4 → LearnedLocalEngine → M5
chain, `RemoteRecognitionEngine`, face-type detection, and the store
listing — trigger-gated contingencies whose designs live in
TRAINING.md and DATA_SERVICE.md, not scheduled work. Also parked,
on request (2026-12-21, with #78 phase 3): the impact-patterns
centroid-drift sparkline — a per-session group-center line under
the aggregate faces; build it if someone asks, not before.

## The board

Ranked 2026-12-18, re-ranked from the 2026-12-17 full-board pass.
The correctness track is all landed (see Done); what orders the
board now: the flywheel is active — adoption is live and only the
upload path turns remote usage into corpus, so every week without
it is labels lost — while photo quality is paced by photo
availability and convergence items by season.

**Track C — the data flywheel (active):**

- [ ] **#51 — native translation passes.** The full string surface
      now exists in every locale (2026-12-19 completion pass), so
      the review need widened with it: consent and enrollment
      text in all twelve non-English locales is best-effort and
      needs native review before a locale sees consented traffic
      — unreviewed binding text is a compliance risk
      (DATA_SERVICE.md); the nine widened locales' general UI
      polish rides as native speakers are found. The contribution
      call is out: #58.
- [ ] **#65 — task-B cold-start labeling.** The learned-alignment
      cold start wants 150–300 tapped real photos; the first batch
      waits in the debug set, inventoried and verdicted. Four taps
      per photo (CVAT + pre-annotations until M0 lands), the
      no-target photos in as negatives, and the rounds' gates:
      derived calibrations never label, #62's verdict runs at
      ingestion.
- [ ] **#75 — M5 publication constraints.** Per-sample consent
      filter, id stripping, provenance map, PRIVACY.md additions
      — the milestone's requirements, collected for when — and
      if — it fires.
- [ ] **M4 → LearnedLocalEngine → M5** (trigger-gated) — the
      training loop and learned engines fire on the accuracy
      signal plus corpus size, and only if the classical port's
      measured field success rate stalls; dataset publication is
      separately conditional (M5) — only if the consented corpus
      grows large enough to be worth sharing. Contingency design:
      [TRAINING.md](TRAINING.md).

**Track D — photo quality (paced by photo availability):**

- [ ] **#29 — real-photo rounds** (recurring). Validate the port,
      build the 3-spot regression set, and collect the
      consecutive same-face pairs #33 needs; harness numbers +
      eyes-on overlay verdicts per the recognition debugging
      protocol.
- [ ] **#33 — end-over-end differencing.** Static damage cancels
      in a face-space diff of consecutive same-face photos; new
      holes don't. Gated by the photo pair from the rounds.
- [ ] **#100 — capture reticle.** Frame-the-face-in-the-box capture
      UX — makes the selection's frame-center prior true by
      construction; not a gate, the prior and type check keep
      working off-reticle.
- [ ] **#102 — multi-spot selection.** The candidate+score
      interface aimed at sheet selections: rim regions scored
      against the spot layout, sheet hypotheses scored as units,
      the ambiguity question inherited unchanged.
- [ ] **#101 — stages as region-refiners.** The chain consuming
      the selection beyond the contour stage (voting and the zone
      profile learn focus regions), paced by the measured relax
      rate — restructure when the field data says the frame-wide
      fallback is common enough to matter.
- [ ] **#66 — true perspective for single faces.** The auto
      chain's dim-light stages fit circles, so on angled photos
      (a 45° view ≈ 0.71 axis ratio, field-confirmed) the
      calibration crosses the actual rim — up to ±15% by azimuth,
      zone-boundary arrows mis-scoring in the foreshortened
      direction. Manual four-tap is already perspective-correct;
      the eight-keypoint extension (TRAINING.md task B) is the
      delivery vehicle, and #63's seam is where a perspective-
      aware refinement slots. The #24 follow-up's precision bar
      needs this at ≥ ~30° viewing.
- [ ] **#23 — HEIC captures.** Jump ahead if the camera shoots
      HEIC, else rides.

**Track E — convergence / seasonal:**

- [ ] **#24 follow-up — 3-spot measurement precision.** The v1
      landed (see Done log): every real debug photo calibrates
      through the sheet fit, spots index, the app scores per
      spot. What remains is precision — the ink-blob measurement
      biases centers ~10-40% of a rim on asymmetric classification
      (dim photos classify 60-90% of a spot's ink), which four
      synthetic scenarios skip on today. The fix is the per-blob
      port of the zone-profile ray machinery (#21's ink-annulus
      technique), not more tolerance: the wedge-share measurement
      already in `inkBlobCandidates` is halfway there. Robustness
      rides with it: the fit accepted the vertical template on
      triangular photos when two rims happened to sit at template
      spacing (caught eyes-on; the harness grew FACE=3spot-tri) —
      an app-side gate rejecting derived spots with no ink nearby
      closes the silent-accept path, the session's round naming
      the printed arrangement.
- [ ] **#26 — field faces + field rounds.** Outdoor season;
      geometry confirmed against Book 4 by the rulebook pass.
- [ ] **#27 — multi-segment rounds** — distance changes
      mid-round; currently rejected with `UnsupportedError`.
- [ ] **#60 — used-face start: mark the pre-existing holes.**
      Hole subtraction starts blind on a half-shot
      face: every pre-existing hole reads as a candidate for the
      new end, dismissed by hand, every end. A one-time census at
      face start — tap the old holes, or photo-confirm the
      recognizer's proposals — seeds the known-hole set, so the
      old holes dim from the first end (the promote-a-known-match
      path already covers an arrow landing in one). The manual
      sibling of #28: no physical-face identity, the archer
      declares the baseline — and it raises `knownHoleCoverage` on
      club-shared faces, disambiguating `dismissed` in the corpus.
- [ ] **#28 — cross-session face continuity** (open decision
      below).
- [ ] **#30 — iOS for real**; **store listing** — both want
      public-release intent more than code.

**Track F — scoring UX:**

- [ ] **#103 — the failure way-out.** When recognition fails or
      the rings land wrong, the fixes that exist (recalibrate,
      tap-to-score) give no sign they are the fixes; the failure
      chip becomes actionable — plain cause, ways out inline, the
      retype suggestion riding #62's measured layout.
- [ ] **#104 — the ring overlay's visibility.** 1-px 60%-alpha
      white rings vanish over the white zone and paper exactly
      where the rim runs; dual-stroke contrast + rim hierarchy
      (painter-local).
- [ ] **#105 — back parks the session.** Scoring is the app's
      root (session-state swap), so the back gesture has nothing
      to pop; back should park the live session and land on home
      (one-tap resume already exists in the history).

**Phase 4 — remote fallback (rides the Worker):**

- [ ] **#31 — RemotePhotoStore** on R2 behind the existing
      `PhotoStore` interface — backup now, the seam for the sync
      backend later.
- [ ] **`RemoteRecognitionEngine`** — a `/recognize` proxy on the
      same Worker; only if on-device accuracy disappoints.

## Open decisions

- **#28 cross-session face continuity** — hole tracking resets
  per session; spanning sessions needs physical-face identity,
  plugging into the new-paper seam.
- **Sync backend design** — the schema is already sync-friendly;
  #31 rides the Worker.
- Service open decisions (consent wording, dataset license, image
  retention, self-hosted endpoints, labeling tooling) live in
  DATA_SERVICE.md; training open questions in TRAINING.md.

## Done

One line per landed item, oldest first; new lines append at the
end. The reasoning lives in the linked issue and the commits;
durable design decisions in DESIGN.md "Decided".

### 2026-12-14–15

- Phase 0 — manual scoring: value pad, tap-on-target, domain
  rules, drift persistence, stats.
- Phase 1 — photo capture: `PhotoStore` (content-addressed) +
  image pipeline; photo-per-end tap-to-score with four-point
  perspective calibration.
- Phase 2 v1 — assisted recognition: `LocalCvEngine`,
  confirmation UI, hole subtraction, provenance recording.
- Session history & resume; stats beyond totals.
- Cloud decisions: R2 photo backup, thin Worker proxy, flywheel
  topology — DESIGN.md "Decided".

### 2026-12-16

- #1 — incomplete-round flags in History.
- #6 — Material Symbols icon migration.
- #5 — ring-colored score keypad.
- #4 — delete sessions from History (transaction + orphan
  cleanup).
- #3 — per-session grouping stats + animated replay.
- #2 / #7–#10 — equipment profiles: versioned-JSON specs
  (schema v5), management screen, type-specific fields + sight
  marks, setup summaries.
- #11 — end hold before clearing the slots.
- #12 — line-breaker moved to session creation (schema v4).
- #13 — card-based Home screen.
- UI/UX review round — ten fixes across all screens.
- PeakEngine — disk-template peak detection, now the default.
- App icon (generated mark); app name → Upshot.

### 2026-12-17

- CI green (single-ABI build, caches, parallel jobs) + local
  pre-commit format gate mirroring CI.
- First real Android session — full end-to-end scoring flow on a
  physical device.
- #14 — duplicate-spot penalty (derive-don't-store; domain, UI,
  repository).
- Rulebook verification pass (WA 2026-08-15 edition): compound
  indoor inner-10 model cleared as correct; #15 compound outdoor
  face → WA 80 cm 6-ring; #16 triple spots re-tiled as 5-ring;
  #17 no X ring on 60/40 cm faces; #18 compound 720 → 24 ends of
  3; #19 countback implemented.
- Mid-session new-paper action (schema v6).
- Identifier rename → `upshot` (package, applicationId; DB
  filename deliberately kept).
- #22 — i18n infrastructure, en/it/fr/ga, language picker.
- #20 — per-engine accuracy stats (kept rate per engine × face
  size).
- M0 — corpus capture (opt-in sidecar run records, default off).
- Worker M1 + M2 worker side — register, runs, quotas,
  hash-verified image PUT behind the budget fuse (#25; remainder
  now #37).
- #32 — gradient-voting calibration stage ported (pure Dart).
- 3-spot triangular scoring layout (face entry + painted
  layout).

### 2026-12-18

- #22 widened — nine more locales (de/es/nl/pl/pt/pt-BR/cs/hu/
  tr), best-effort machine translations pending native passes.
- Enrollment procedure decided (two doors, admins) — supersedes
  bearer-only registration; spec in DATA_SERVICE.md.
- Server-side EXIF/GPS strip on image PUT.
- Release pipeline — signing from an upload keystore, tagged
  builds ship a signed APK + AAB to Play internal testing; About
  section (version, build, repo link). One-time console setup:
  RELEASE.md.
- Release workflow fix — the tag workflow was invalid on arrival
  (`secrets` in a step `if:` fails file validation; every main push
  went red with a 0s workflow-file run), routed through job env.
  Its first real run still awaits the first tag.
- #40 — backup archive: export/validate/replace-all engine, plus
  data export & import in settings.
- CI fix for #40 — file_picker 9.2.3 pinned Android compileSdk 34
  while its flutter_plugin_android_lifecycle dependency demands 36
  (Flutter 3.50.1), redding every android build since #40; bumped
  to 10.3.10, same pickFiles API, compileSdk follows the toolchain.
- CI disk fix — the compileSdk bump fixed the build but the runner
  still died: ubuntu-26.04 ships three unused NDKs plus .NET/GHC/
  CodeQL, and the full build no longer fits (even the last green
  run ended at 67 MB free, so the NDK cache never once saved).
  Both APK workflows now strip the unused preinstalls first.
- #36 — admin surface, both halves: the worker enrollment
  procedure (two-door register, status polling, codes, approvals,
  admins, caps) and the app admin section (token entry, minting +
  QR, pending approvals, promotion) — compile-gated out of release
  builds until #43 lifts the gate.
- Privacy policy drafted for the Play listing (PRIVACY.md).
- #37 — split into #41–#44 (worker M3 data rights; device
  identity + enrollment; consent setting + text; upload queue);
  image retention decided at 12 months.
- #43 — consent setting + screen (the operator's wording,
  versioned), admin section's final placement lifting #36's
  compile gate, release INTERNET permission (online by consent);
  consent tracked as signed receipts, no third-party CMP. it/fr/ga
  translations pending review.
- #41 — worker M3 data rights: signed delete-my-data (stamp-first
  converging wipe; the right outlives revocation), device
  revocation with audit trail, 12-month imgs/ lifecycle as
  checked-in desired state (maxAge in seconds — the review caught
  a 365-vs-31536000 near-miss; a contract test pins it).
- #45 — built-in Kotlin: file_picker 13 / package_info_plus 10 /
  share_plus 13 off the KGP shim (win32 unified on 6), the
  file_picker 13 single-file API migration, and the
  android.builtInKotlin flip. The issue's two-commit plan
  collapsed — share_plus 13 does not compile under the shim — so
  upgrade and flag landed together; KGP warning gone from the
  build.
- #46 — settings panel restyle: M3 grouped sections (shared
  SettingsSection widget), recognition-data + admin
  developer-mode-gated (supersedes #43's placement; UI gate only),
  About onto its own screen.
- #47 — About enrichment: authors (git history), GPLv3 license
  row, GitHub Sponsors support entry (URL live when the campaign
  is created).
- #48 — admin screen restyle on the same section grouping.
- #42 / #35 — device identity and enrollment: Ed25519 keypair
  (seed in secure storage, SPKI-derived deviceId), the exact
  Worker signature contract, both doors with QR scan and status
  polling, dead-identity recovery via in-app fresh start; the HTTP
  transport extracted and shared by both clients. The enrollment
  entry appears only with consent granted — no network call
  before the opt-in.
- #49 — admin entry visibility: `GET /v1/admin/me` actor echo on
  the worker (operator, token admin, or promoted device — the
  deviceId when the signature opened the door), and the app's
  settings entry re-gated on it: service-verified, so no stored
  credentials means no entry and no request, last-known state
  survives an offline cold start, and a 401 re-hides. Supersedes
  #46's developer-mode placement for the entry; consent and
  enrollment keep that placement until #50.
- #50 — consent section un-gating: the recognition-data section
  (the consent toggle, and the enrollment entry under it) is
  first-class — no developer-mode involvement, so a regular archer
  can opt in; with #49 this dissolves the section #46 created.
  Placement only: stored consent and the consent-gated network
  behavior unchanged.
- #39 — descending-order end records: completed ends read like
  the paper scorecard, high-to-low with X above a plain 10 (stable
  for equals), from the moment the end completes — strip, hold,
  summary, stats, and the persisted rows alike. The sort lives at
  derivation (`completedEnds`/`practiceEnds`/`endRecords`); the
  raw flat lists keep entry order, so undo still pops the
  last-entered arrow and the end in progress keeps the slot rhythm.
  Old sessions display sorted with no migration (decision:
  DESIGN.md "Decided").
- #56 — per-spot grouping stats: on multi-spot faces the groups
  split per spot, per end and whole-session alike — the cross-spot
  spread was face layout, not shooting. The stats view shows one
  block per spot (per-end lines fan out per spot too), the replay
  draws each spot's group circle relative to its own spot (fixing
  the old first-spot approximation), reads the current end's
  per-spot medians, and trends one series per spot with a legend.
  Single-spot faces render exactly as before.
- #21 — zone-color radial-profile calibration, the chain's third
  stage: measures the inner zone boundaries directly (ring-share
  ink annulus → windowed per-ray crossings → the shared harmonic
  ring fit), deriving the rim as boundary ÷ 0.6 — no rim needed,
  so the clipped close-up and the blended rim calibrate where
  both rim-measuring stages refuse (live on the first unprocessed
  debug photo: contour and voting both reject, stage 3 accepts).
  The harmonic fit and the ink palette extracted into shared
  libraries (ring_fit.dart, wa_ink.dart); the run-start gate
  rejects washed-out faces whose classified "ink" is background
  structure (the framed photo's wall read 0.62 and produced a
  confident wrong calibration before the gate). Stage numbers in
  the debug harness (CALIB=zone); overlay verdicts pending with
  #32's.
- #57 — https-only service endpoints: the enrollment and admin
  endpoint fields refuse plain http to non-loopback hosts — over
  cleartext the keypair registration, signatures, bearer token,
  run records, and image artifacts are all readable (signatures
  keep integrity, not confidentiality). Plain http survives for
  loopback only (`localhost`, `127.0.0.1`, `::1`, `10.0.2.2` —
  the wrangler dev flow), as one shared `checkEndpoint` policy in
  the transport library that the #52 QR endpoint will validate
  through too; a distinct message says why an http endpoint is
  refused. PRIVACY.md now states the encrypted connection.
- #53 — the official service domain:
  `https://archery-scorer-collect.stefanob.workers.dev` — the
  workers.dev fork: free, default-on routing, automatic TLS,
  rename-stable; custom-domain exit optionality deferred, not
  rejected (a domain can layer on later without stranding QRs).
  Deployed and health-checked; now the app's built-in default,
  prefilled in the endpoint fields and overridden by any stored
  or QR-carried endpoint. CI stays independent of the instance —
  the suite is fake-backed and asserts the default as a constant,
  never dials it, and the two prefill tests are CI-skipped as
  belt-and-braces; any future live smoke test is opt-in, not CI.
  Unblocks #52's minting.
- #52 — the enrollment QR carries the endpoint: a versioned JSON
  envelope ({"v":1,"code","url"}) makes the scan the full
  bootstrap — endpoint + code, zero typing — with bare codes and
  typed codes still accepted and future versions asking for an app
  update instead of failing as a bad code. The APP_TOKEN never
  rides a QR (codec-pinned); the QR's endpoint passes #57's
  https policy, non-official domains are confirmed once with the
  host named, and on confirm it becomes the device's stored
  endpoint so polling and the future queue talk to the service
  the code lives on. Minting composes the envelope at mint time
  from {code, the endpoint the mint ran against}; the QR view is
  a widget of our own so tests can read the payload. Supersedes
  the no-URL decision (DATA_SERVICE.md "Enrollment codes").
- #54 — release-baked APP_TOKEN: the release workflow feeds its
  UPSHOT_APP_TOKEN secret into the build via --dart-define (a
  missing secret fails the workflow loudly, never ships a silent
  401-everywhere build); dev builds keep the manual field, and the
  enrollment screen's token field turns read-only when a bake
  exists. The store's resolution is stored-dev-override → bake,
  and the bake is never written to storage (a stored copy would
  shadow the next build's generation). Rotation is a windowed
  procedure: the Worker accepts APP_TOKEN_PREVIOUS alongside
  APP_TOKEN — at most two generations valid, the next rotation
  replaces the previous — so old builds keep passing until the
  fleet updates; a dead generation surfaces as "this app version
  is too old", and a signature-authenticated refresh is the
  designed, trigger-gated escalation (DATA_SERVICE.md "Auth
  model"). RELEASE.md carries the runbook.
- #44 — the upload queue: the flywheel's engine. Recording
  follows consent alone (the M0 record switch retired — consented
  devices produce sidecars); the queue enumerates them, applies
  the upload policy (interesting runs always — moved/dismissed/
  missed, calibration failure or re-do — clean runs a
  deterministic ~10% subsample), fills deviceId, appVersion, the
  consent receipt, and the 1024-px artifact, and sends the signed
  record followed by the hash-verified image PUT. Checkpointed
  per record on the sidecar: kill-and-resume without duplicates,
  idempotency making even un-checkpointed retries free; 429s
  reschedule to UTC midnight; consent revocation drops pending
  entries. The consent receipt rides inside the signed body
  (required on ingress — GDPR art. 7(1)); the in-app
  delete-my-data button rides #41's endpoint. M2 complete.
- #29 round — first 3-spot and multi-target photos (four
  triangular sheets, one two-target shot, one dim single face):
  stats + per-spot radial profiles + 15 harness runs in
  debug_out/, the baseline #24 builds on. The chain on 3-spot
  sheets today: the contour stage locks a spot rim only when one
  spot dominates the photo (photo 3's apex — exact fit), else a
  between-spots contour fragment (photo 2 — confidently wrong,
  the worst outcome) or all three stages reject loudly (photo 1,
  dim gold — the app falls back to manual taps); the
  zone-profile stage's rim = boundary ÷ 0.6 is 10-zone geometry
  and would misread a 5-zone spot's ink-to-rim run. Rim-calibrated
  per-spot runs with the new FACE=3spot harness knob: engines
  return 3–14 candidates per spot, all instrumented/engine
  cross-checks green. Eyes-on verdicts (same day): photo 3's
  auto apex lock confirmed exact; photo 2's between-spots lock
  confirmed wrong; the reference spot's peak candidates 2-of-8
  real (false positives: arrow nocks and paper creases — nocks
  are a new false-positive source); kgqx's rim calibration
  confirmed; the mixed photo's auto lock confirmed on the left
  stack's bottom spot, and the FACE=3spot rerun (5 rings, right
  hole scale) cuts candidates 12/12/4 → 3/3/3 — matching the
  face to whatever the calibration locked is #24's to own.

### 2026-12-19

- Theme selector — system / light / dark in settings, persisted
  as `app.theme` and fed to MaterialApp's `themeMode` beside the
  locale override; both color schemes already existed, this adds
  the user's choice between them.
- Language picker reorder — the picker runs the system default
  (the actual default choice) first, then English, Gaeilge,
  Italiano, Français, the rest alphabetical; the order is pinned
  by a widget test.
- English as the explicit system-locale fallback — the generated
  supportedLocales list is alphabetical (Czech first) and Flutter's
  resolution falls back to the first entry, so any device locale
  outside the thirteen came up Czech; the app now passes an
  English-first list (appSupportedLocales in l10n/delegates.dart),
  pinned by a Korean-locale test.
- Translation completion — all thirteen locales now carry the
  full string surface: the nine widened locales gained the
  consent, enrollment, About and spot clusters; keep-photos
  landed everywhere it sat in English; equipment jargon
  translated where a validated local term exists (nl middenstuk/
  drukpunt, pl majdan/kliker/button, pt punho, hu középrész/
  kattintó/Berger, de Nocken — validated against the Wikipedia
  archery pages, the crawlable proxy for federation glossaries)
  and left as the English term where the communities use it
  (spine, tiller, let-off, scope, clicker in several locales).
  Best effort throughout; #51's native passes own the refinement.
- App icon → the brand logo — the Millennium Archers mark
  (tool/app_icon/logo_2.png, the one the theme derives from)
  replaces the generated target-and-arrow mark: the coin on
  obsidian (brandBlack — retiring the pre-rebrand green the
  launcher icon still carried), one generator covering iOS, the
  Android legacy icon, the adaptive layers, and the Android 13+
  monochrome silhouette; the raw mark also lands as the in-app
  logo asset (assets/icons/logo.png).
- Startup splash — the logo coin on obsidian with a gold loading
  bar, a 1.2 s floor on every cold start: the same composition as
  the new launcher icon (no visual jump opening the app), and a
  deliberate hold rather than a wait — the settings load resolves
  well inside it, and a zero-floor provider seam keeps the widget
  suites off the hold. No text, so nothing to translate.
- #24 v1 — 3-spot recognition, the sheet flow end to end. The
  domain grows the printed sheet template (spot centers in sheet
  cm, photo-pinned 2.1-radii spacing; the four span-the-sheet
  manual-tap extremes; the ink-run-end fraction); the sheet fit
  matches ink-blob rim candidates to the layout (pair-derived
  similarity hypotheses scored by spots-then-rotation-then-
  residual — symmetric layouts permute beyond ±90°, the
  documented limit), merges the matched rims' cardinal support
  points into one least-squares homography, drops disagreeing
  rims, derives unseen spots, and refines seen spots with
  wedge-share ink rays (seenRefined provenance, iterated ring
  fits, divergence-guarded). Ink blobs instead of contour
  ellipses because real 3-spot photos' rims never close under
  Canny (measured at every threshold) while ink classification
  reads them — the #21 lesson, applied at the candidate stage.
  The photo flow: automatic sheet calibration ('sheetFit'),
  four spot-named manual taps, per-spot recognition with
  spot-stamped candidates, per-spot ring overlay, nearest-spot
  tap attribution, layout-placed spots flagged in the chip; the
  run record carries per-spot provenance (old records parse).
  The chain's zone-profile stage is face-aware (5-ring and
  6-ring ink-to-rim geometry). Homography gains the
  over-determined least-squares fit and composition. The
  harness runs FACE=3spot CALIB=auto through the sheet fit with
  per-spot artifacts. All five 2026-12-18 photos calibrate
  (centers 10-40% of a rim — proposals-grade, not
  zone-boundary-grade; the follow-up above owns the remainder).
- Sponsors campaign live — `FUNDING.yml` points the repo's Sponsor
  button at the maintainer's GitHub Sponsors; with the campaign
  created, #47's About-screen support entry resolves end to end.
- #61 — precise scoring, the long-press magnifier lens: one
  shared lens widget (a circular zoom floating above the finger,
  crosshair naming the effective point), wired into both surfaces.
  On the painted face it re-renders the face painter (crisp at any
  magnification); on the photo it magnifies the image plus its
  overlays. Release reuses tap semantics exactly — the equivalence
  test persists a tap-placed and a lens-placed arrow at the same
  point and asserts they match to the digit. The lens absorbs
  long-press on the photo surface: dismissal moved to a ✕ chip per
  pending proposal (a full snap radius clear of the marker — small
  snap radii on big faces taught the first placement a lesson),
  the `dismissed` outcome unchanged; the four calibration taps
  place through the lens too.

### 2026-12-20

- Recognition-data section re-gated — the consent toggle and the
  enrollment entry sit behind the developer-mode toggle again,
  reversing #50's first-class placement (placement only: stored
  consent, recording, and the upload queue are untouched; a
  consented device keeps its receipt, the section returns when
  the toggle comes back on).
- #61 device feedback — the lens tuned to how it felt in the
  hand, after a Pixel-8-sized preview ladder settled the sizes:
  the circle is a setting now (a four-step slider, the term
  shown above it — small/medium/large/x-large, 144–240 logical
  px, large the default at a whole scoring spot plus margin; the
  lift tracks the diameter so the finger's forty-pixel clearance
  below never shrinks), the crosshair became a bold gapped +
  that names the hit point without covering it, and the press
  opens at 300ms instead of the framework's fixed 500ms —
  GestureDetector cannot shorten its long-press, so a shared
  `LensGestureDetector` runs the same recognizers at the shorter
  deadline while keeping GestureDetector's screen-reader mapping
  (assistive tap and long-press at the surface's center).
- Operator promote script — `service/worker`'s `npm run promote --
  <deviceId> [--endpoint]`: the out-of-band first-admin bootstrap
  as one command (OPERATOR_TOKEN from the environment or the
  local .dev.vars, warned when aimed at a non-local endpoint;
  idempotent against a live admin row — a second row would need a
  second revocation).
- Operator enroll-qr — `npm run enroll-qr -- [count] [--endpoint]
  [--ttl] [--png]`: mint codes and render the v1-envelope QR —
  the admin screen's composition runnable from a laptop, terminal
  render plus printable PNGs; the shared operator-script plumbing
  extracted under promote's feet.
- Operator contact path — `GET /v1/operator` (public, static
  `OPERATOR_CONTACT_URL` var) and the enrollment screen's pending
  state offers "contact the operator" with a mention-your-device-
  ID hint: the codeless door's missing half, a random installer's
  path to the approver. The official instance points at the
  repo's GitHub issues (CONTRIBUTING's channel); unset,
  unreachable, or non-http(s) hides the section.
- Session X-ring override — the X (inner-ten) rule is the
  shooter's, per session: a switch beside the line-breaker one at
  session creation, defaulting to the face's own ring (WA prints
  X only on 122/80 cm — #17 stands as the default) and
  overridable both ways, for the rulesets that count inner tens
  on the short faces (Vegas-style series such as Kings of
  Archery score X at 18 m). Chosen at creation, immutable after
  (#12's pattern); schema v7 adds `sessions.x_ring` nullable on
  purpose — null follows the face, so pre-override rows keep
  #17's "data is not rewritten" without a backfill. The pad's X
  key, the X stats, history tiles and the countback's distance
  class all follow the session's effective rule: an X-on 18 m
  session ranks Xs-then-10s, like the events that score it. The
  run-record sidecar still carries no X field — isX is recorded
  per arrow, and a RunContext addition is a versioned-format
  change that rides the next sidecar touch.
- Free-practice setup memory — the sheet pre-fills with the last
  setup actually shot (face, distance, arrows per end — written
  on start, not on dropdown changes), and the seeded default
  face is now the triangular 3-spot.
- #32 — gradient-voting verdicts: the stage's field pass. Eyes-on
  coverage from the real-photo rounds: vote-fallback calibrations
  land the right target and center at proposals grade, including
  dim photos where no other stage runs. The circular fit's angled-
  photo ceiling — the ring overlay centered but crossing the rim
  at ±15% by azimuth at ~45° viewing — is the calibration model's
  boundary, not the stage's: tracked as #66.

### 2026-12-21

- Free-practice end size — 1–12 arrows per end on a slider
  (default 3, remembered with the rest of the setup): training
  is not round-shaped, and the 3-or-6 segments could not express
  blank-bale drills, walk-up ladders or stamina ends. The live
  end panel wraps its slots at a fixed width beyond six arrows —
  the scorecard strip already wrapped — and the slot's notation
  scales down instead of wrapping, so a two-digit score stays
  one line under large text-scale settings too.

### 2026-12-21

- Enrollment not-configured message split — the combined "set the
  endpoint and the app token" sent a QR-scanning developer hunting
  their endpoint when only the app token was missing (dev build,
  no bake); the snackbar now names the actually-missing piece.
- Enrollment re-entry bug — the state was screen-local, so a
  device that enrolled saw "not enrolled yet" and the doors again
  on re-opening the screen; entry now silently asks the service
  (the identity's source of truth), unknown standing in for
  offline / unconfigured / never-enrolled, and any user action
  wins over a late answer.
- Operator contact channel dropped from the official instance —
  every candidate (public issues, email, an identity-verifying
  note) loses to the consent's "no account, email address or
  name … nothing else leaves your phone"; the pending state now
  sets an expectation instead (reviewed by hand, nothing
  personal collected), the `/v1/operator` mechanism stays for
  self-hosters, and approval stays identity-free — the caps
  bound sybils, the pending row's metadata is the judgment's
  whole context.
- #53's built-in endpoint default fell — the app carries no
  official service URL anymore: the enrollment QR delivers it
  (the QR is the invitation), a stored override remains the dev
  path, every QR endpoint is confirmed once (no blessed domain),
  and an endpoint-less device sends nothing (the upload pass is
  a no-op). The official instance still exists; its scripts
  still default to it.
- Operator approval workflow — `npm run pending` lists the
  codeless door's queue and `npm run approve|reject -- <prefix>`
  decides (prefix resolved against the list, ambiguity refused
  with candidates); `/v1/admin/me` now carries
  `pendingEnrollments` and the settings admin tile shows the
  count — the app stays thin by decision, the list and the
  decision live in the CLI. The admin screen keeps its pending
  section as the mobile fallback.
- Worker deploys from CI — `worker-ci.yml` grew a deploy job:
  green tests on a main push touching `service/` run D1
  migrations, `wrangler deploy` (repo-pinned version), the R2
  lifecycle re-assert, and a health check, queued one-at-a-time;
  PRs test and stop. Needs the `CLOUDFLARE_API_TOKEN` repo secret
  before its first run.
- The promotion secret — the promoted-device admin door becomes
  two-factor: the Ed25519 signature plus a secret minted at
  promotion, riding X-Admin-Secret (signature verified first, so
  the secret adds no brute-force oracle). `POST /v1/admin/admins`
  is promote-and-mint (201 fresh, 200 upgrading a secretless
  legacy row, 409 when a secret already holds — rotation stays
  revoke-admin + re-promote); the CLI promote prints the secret
  once for the typed handoff, and the app's admin screen grows
  the signature door — a Promotion secret field, the token still
  winning when present, the minted secret shown once in a
  copyable hand-off dialog on promote. Closes the evening's
  report: the promoted phone showed the admin tile but could not
  act. The "no secret ever transits any channel" posture is
  consciously amended (reasoning in DATA_SERVICE.md "Admins").
- Kings of Archery rulesets — per-zone scoring tables land in the
  kernel (`zoneValues`, plus `xRingZoneFraction` for X regions
  wider than the printed ring), and the KOA qualification rounds
  ship seeded: 30 arrows at 18 m for recurve, barebow and
  compound on the Vegas 3-spot — recurve/barebow score the whole
  gold as 10 with the doubled X, compound keeps X-and-10 both 10.
  The value pad follows the face's score set (no 9 key on the
  recurve face); finals and Joker stay unmodeled (match play),
  and the barebow single-40 option is a free-practice face.
- #67 — consent-version enforcement: a consented device whose
  agreed text version trails the current one now reads as
  consent-off to the upload path. The policy lives on AppSettings
  (`consentStale` / `consentReceipt` — the queue's consent
  provider is a one-liner over it), and the settings screen
  re-presents the consent dialog once per visit while stale —
  following consent itself, not the recognition-data section's
  developer-mode placement, so a paused consent stays answerable.
  Cancel keeps the stored consent paused; the toggle's switch-on
  path re-presents; agreeing refreshes the receipt to the current
  version. The comparison is one-directional (a newer agreement
  than the build carries — an app downgrade — is not stale).
  Closes the gap where a consent-text bump re-gated only devices
  that toggled off and back on: the prerequisite for any consent
  rewording, including a publication-consent split.
- #68 — revocation-safe uploads: consent is re-read immediately
  before every upload (a revocation mid-pass stops the very next
  record, and the receipt riding each record is the consent
  current when it leaves the device), and the revocation sweep is
  serialized with passes through a queue gate — a pass checkpoint
  can no longer resurrect entries the sweep just dropped, so
  records collected under a revoked consent never ride a later
  consent act. The abort checkpoints what already left, so the
  sweep keeps exactly the uploaded markers. Two fake-backed race
  tests pin it: a consent closure that turns null mid-pass, and a
  pass parked inside the fake client's upload while the
  revoke-and-drop sequence runs against it.
- #69 — queue robustness: `_uploadOne` grows a catch-all beyond
  ApiException — a poison artifact the re-encode cannot decode, or
  any other unexpected throw, backs that record off and keeps the
  pass moving instead of killing it at that record forever (the
  pass dies, and every later kick dies at the same place — the
  sidecar enumeration order is stable). The corrupt-sidecar skip
  one level up was already this philosophy; the upload path now
  matches. Console loud, backoff exponential, the pass continues.
- #70 — migration fail-soft identity: a device-migration restore
  delivers the encrypted secure-storage file without its Keystore
  key (D2D deliberately keeps everything; cloud backup excludes
  the file), so reads throw instead of returning null — and
  nothing caught it: the queue pass died and the enrollment screen
  could not reach the fresh start, stranding a migrated device
  until app data was cleared. Both secure stores now read
  fail-soft — unreadable reads as absent, the app token falling
  through to the release bake (a migrated release device keeps
  uploading without re-entering anything), the seed also rejected
  when it is not 32 bytes (junk of another shape that would
  otherwise explode in newKeyPairFromSeed) — and the next write
  heals over the junk, no destructive wipe on read errors.
- #71 — photo-pipeline ingestion caps: nothing decodes before its
  bytes (32 MiB) and declared dimensions (~67 MP, probed from the
  header via startDecode — SOF/IHDR, never the pixels) pass the
  caps, so a compressed bomb is rejected before the full decode
  allocates; the picker bounds what it hands over at the source
  (2048 px platform-side, the app's 1600-px pipeline staying the
  authoritative resizer); and crash-leftover `.runs.json.tmp`
  sidecars are swept in the store's enumeration listing — never
  accumulating, never reading as records. The bomb test patches a
  real JPEG's SOF to declare 50,000 × 50,000, with honest-
  dimension controls proving the probe, not the patching, trips.
- #72 — the logging policy: every console line now rides the
  developer-mode gate — the upload queue gains a `verboseLogging`
  seam (default silent; the wiring passes the toggle) with its
  four plumbing debugPrints behind it, and the enrollment screen's
  state-unavailable line plus session_controller's two
  fire-and-forget persist failures join capture/append failures in
  the same gate (debugPrint is not stripped from release builds,
  so silence must be the default). The never-log list is written
  into DESIGN "Diagnostics": no raw image data, private keys or
  seeds, enrollment codes or promotion secrets, full request
  bodies, consent receipts, session content, unrestricted
  filesystem paths, or sensitive headers — log what happened,
  never the data itself. The stale "on by default in debug builds"
  claim in the same bullet corrected to the 2026-12-18
  opt-in-everywhere flip. A captured-debugPrint test pins the
  default-off behavior.
- #73 — the database-encryption decision, written down (DESIGN
  "Decided"): plaintext SQLite in the sandbox is deliberate —
  confidentiality rests on the platform layers (sandbox, Android
  FBE at rest, auto-backup encrypted by Android with the photo
  store and secure storage excluded), and app-level encryption
  would add a native dependency and key-management surface
  against an attacker who already owns the filesystem (a rooted
  device reads process memory anyway). The revisit triggers are
  named — a sync backend storing the DB server-side, or
  Session.notes landing with sensitive content — and the export
  zip's plaintext is documented as deliberate (user-initiated,
  user-owned channel; an optional passphrase can ride later
  without a schema change).
- #74 — CI pinning + scanning: every workflow action is pinned to
  its commit SHA with the version kept as a comment (a floating
  major tag is a mutable reference — anyone with write access to
  the upstream action repo moves what "v7" means), and
  .github/dependabot.yml makes the drift visible: weekly update
  PRs for the SHA-pinned actions, service/worker's npm manifest,
  and the app's pub deps. On the repo settings side, secret
  scanning, push protection, and Dependabot security updates are
  enabled — the last closes the loop the workflows opened by
  stripping CodeQL from the runners for disk space (the scanning
  lives at the repo level, not in CI jobs). A CI gitleaks job was
  considered and skipped: push protection already blocks the
  secret before it lands. Track F lands with this; #75 rides M5.
- Task A phase 1 — the learned hole detector's export path and
  Dart engine: `arrow_engine/export.py` validates an
  `ArrowHeatmapNet` checkpoint into a LiteRT artifact (NHWC
  float32 in, NCHW heatmap/offset out — the flat layouts the Dart
  seam consumes; torch-vs-artifact deviation gated at 1e-5, JSON
  sidecar carrying shapes, decode parameters and provenance), and
  `LearnedArrowEngine` ports the validated decode (3×3 local
  maxima, strict 0.5, offset-refined, ×2) behind an injectable
  inference seam — phase 2 is only the flutter_litert adapter and
  the settings entry. The engine id `learned` exists; nothing
  constructs the engine yet (highly experimental; the taska2
  checkpoint is synthetic-trained only).
- Task A phase 2 — the learned engine wired in as a developer-mode
  alpha: `flutter_litert` 4.5.0 (tflite_flutter's google.dev
  successor; FFI, so it runs inside the recognition isolates where
  a platform channel could not) behind the `ArrowNetInference`
  seam (`learned_inference.dart`: the sidecar's I/O contract
  checked at compile time — a layout mismatch fails with the
  contract named, never as an opaque XNNPack reshape error — and a
  per-call compile+close, ~2 ms here, because flutter_litert has
  no finalizer and a cached session would leak at the isolate's
  death), the artifact bundled at assets/models/taska2.litert
  (sha256 in the assets/models README and the commit), and the
  settings segment behind the developer gate, localized as
  "Learned (experimental)" with the description carrying the
  honest numbers — on real photos today ~29% Peak-candidate
  recovery and over-firing, so it is for trying, not trusting. A
  stored choice behind a closed gate runs (and shows) the default
  peak engine — placement only, the consent section's precedent.
  The real interpreter runs in `flutter test` (the pub cache ships
  the native library): a painted face decodes to its punched holes
  through the real model, inside the real recognition isolate;
  PeakEngine stays the default.

### 2026-12-21

- #94 — equipment profile deletion: the manager's row menu grows a
  Delete action behind a confirmation dialog. Archiving stays the
  soft removal (sessions keep resolving the profile); deleting is
  the hard one — sessions that referenced the profile are unlinked
  in the same transaction that drops it (scores and dates stay,
  the equipment tag resolves to none, matching what the soft
  `equipmentId` reference already tolerates), and the dialog says
  which case it is: the plain "removed for good" body when nothing
  references it, the session count when something does. A session
  open in memory while its equipment is deleted re-writes the
  stale id on its next sync — harmless, it resolves to none.

### 2026-12-22

- #64 — closed complete: the sheet labels joined the photo-frame
  convention — each spot's warped rim's extremes through the same
  closed form the single-face scenes and the manual taps use, with
  a convention-detector test that fails on the old canonical
  labels (rotation tilts their cross; the photo-frame cross stays
  axis-aligned). The corpus change takes effect on the next task-B
  training run.
- #63 — closed complete: the target selection — the scorer
  (region-suppressed pool, type scoring through #62's
  measurement, lexicographic ranking), the advisory seam (the
  winner's ellipse replaces the largest-contour lock; every relax
  path lands on today's behavior), the `selection` telemetry in
  the record contract, the one-tap ambiguity question (thirteen
  locales), and the upload policy's verdict events. The
  seventeen-photo field regression: every app-flow outcome
  identical to baseline. Phased pieces filed: #100 (reticle),
  #101 (region-refiners), #102 (multi-spot selection).
- #62 — closed complete: the layout check, its review fixes
  (angular consensus, thin-evidence strictness, the FP epsilon),
  the flow wiring with the derived-spot gate, the classical
  fitter's re-verify loop, the label gate's ingestion-time run,
  and the v2 telemetry riding it the same day. The one unlanded
  slice — the recovery sheet as dedicated UX — closed as
  deliberate: a mismatch falls back to manual scoring with the
  verdicts recorded; "another target" is #63's UX and "change
  type" cuts against session-face immutability.
- #64 — verified, kept open for its remaining slice: the sheet
  scenes landed (both arrangements, printed spacing, paper, the
  shared damage treatment); the relabel to the photo-frame rim
  convention is what's left (comment on the issue).
- The fp16 export question — answered by measurement:
  litert-torch cannot legalize `tfl.pad` in float16, so a
  fully-halved graph does not convert; the size lever that keeps
  the float32 interface (and the Dart seam's `Float32List`) is
  post-training weight quantization of the converted artifact —
  documented in export.py's docstring.
- #38 — closed as superseded: the worker deploys on merge, not
  on tags (tests → migrations → deploy → lifecycle → health on
  every main push touching service/**), landed 2026-12-21 and
  proven green since — RELEASE.md's Worker section carries the
  story.
- #98 — the controller-side privacy gaps: PRIVACY.md's Third
  parties now documents Cloudflare's processing reality (edge
  locations per the account's plan, its customer DPA and
  subprocessor list), the Children section asks clubs to put a
  guardian's consent *before* a junior's device contributes, and
  DATA_SERVICE's Consent & privacy states that self-hosters are
  their own controller, naming the machinery they must operate.
  Docs-only, landed before the program's first real
  contribution — the issue's trigger.
- #55 (prep) — the Data Safety declaration has its transcription
  home: RELEASE.md's one-time setup carries the form's answers
  (collected-not-shared, optional, App functionality: photos,
  app interactions, device IDs), sourced from PRIVACY.md. The
  console form-fill itself rides the first Play release, per the
  issue's pacing. Same edit: RELEASE.md's Worker section now
  describes the deploy-on-merge reality (first green deploys
  2026-12-21) instead of #38's not-yet-wired plan.
