# Roadmap / TODO

Working list, ordered roughly by priority. Design context lives in
[DESIGN.md](DESIGN.md); items here are about *doing*.

## Now — housekeeping

- [ ] **Push to GitHub and get CI running.** 14 local commits, CI never
      executed (the debug-APK build step is untested). After the first
      green run: enable branch protection requiring the CI check on PRs.
- [ ] **First run on Android.** System image is downloading; then: create
      the `flutter_dev` AVD → boot emulator → `flutter run` → drive a
      session end-to-end (adb taps + screenshots). Nothing has run on a
      real Android runtime yet — only the host test VM.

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

## Phase 1 — photo capture (see DESIGN.md "Input strategy")

- [ ] `PhotoStore` (content-addressed files, SHA-256) + image pipeline
      (image_picker → downscale → EXIF strip → store).
- [x] Photo per end; tap-to-score *on the photo* with perspective
      correction — v1 via user-guided four-point calibration (the
      same transform Phase 2's detector will solve automatically);
      automatic ring-based homography can refine this later.

## Phase 2 — assisted recognition

- [ ] `LocalCvEngine` (OpenCV on-device): face detection, ring mapping,
      hole detection → `ArrowCandidate` list.
- [ ] Confirmation UI: unmatched candidates highlighted, known-hole
      matches dimmed but promotable, arrow-count gap ("2 arrows
      missing — tap where they went"), provenance recorded
      (`recognized`/`corrected`).
- [ ] **3-spot recognition.** v1 recognition is single-spot on
      standard WA faces (40–122 cm) only; the vertical and triangular
      3-spot layouts need per-spot calibration and rectification
      first, plus multi-face detection in the photo.

## Domain debts (before competition use)

- [ ] Verify WA round definitions against the current rulebook —
      especially compound indoor inner-10-only and the outdoor 6-zone
      face. All seeded rounds carry their assumptions in doc comments.
- [ ] Countback/tiebreak rules for round comparisons.
- [ ] Mid-session "new paper" action — the `isNewFace` marker exists in
      the model but no UI sets it mid-round.
- [ ] Field faces (6..1, no X ring) and field rounds.
- [ ] Multi-segment rounds (distance changes mid-round) — currently
      rejected with `UnsupportedError`.

## Open decisions (from DESIGN.md)

- Photo backup destination (local export / cloud / sync).
- Cross-session face continuity for hole tracking.
- Remote recognition service — provider, cost, privacy posture.
- Sync backend design (schema is already sync-friendly).

## Later

- iOS for real: Xcode + CocoaPods setup when it stops being
  "open to it".
- App icon, branding, store listing — only if public release ever
  happens.
