# Upshot

<p align="center"><img src="assets/icons/logo.svg" width="120" alt="Upshot"></p>

Personal archery scoring app: training log and competition scoring for a
single archer, with photo-based arrow recognition as the long-term input
method.

> **Status:** the scoring core, photo capture, and assisted recognition
> have shipped — single-spot and 3-spot faces, WA field faces, and
> Kings of Archery rounds; automatic calibration with target selection
> on crowded photos; per-spot and same-face scoring; and a default
> hybrid Peak + AI proposer. The opt-in recognition-data program is
> live. Android is the primary target; tagged releases also carry an
> unsigned iOS IPA for sideloading. The plan, data model and
> architecture decisions live in [docs/DESIGN.md](docs/DESIGN.md);
> open work is tracked in
> [the issues](https://github.com/stefano81/upshot/issues), the
> ordering narrative in [docs/ROADMAP.md](docs/ROADMAP.md).

<p align="center">
  <img src="docs/screenshots/03_pad_scoring.png" width="280" alt="Scoring an end on a 40 cm face with the value pad, two of three arrows in">
  <img src="docs/screenshots/04_lens_triangular.png" width="280" alt="Marking an arrow through the magnifier lens on a triangular 3-spot face">
  <img src="docs/screenshots/06_progression.png" width="280" alt="End-by-end replay with the group overlay and the per-end score trend">
</p>
<p align="center"><sub>Value-pad scoring · the magnifier lens · end-by-end replay and trends</sub></p>

<details>
<summary>More screenshots</summary>

<p align="center">
  <img src="docs/screenshots/01_home_history.png" width="280" alt="The home screen: action cards over a session history with competition rounds and practice sessions">
  <img src="docs/screenshots/02_equipment.png" width="280" alt="The equipment manager with three bow profiles and their specs">
  <img src="docs/screenshots/05_groupings.png" width="280" alt="Grouping statistics: per-spot groups, extreme spread and tightness in centimeters">
</p>
<p align="center"><sub>The home screen · equipment profiles · grouping stats</sub></p>

</details>

## What it does today

- **Manual scoring, two input modes** — a value pad (X/10–1/M) and a
  tap-on-target face that computes the score from where you tap, with
  the WA line-breaker rule toggleable (shaft touching a line scores
  higher, or strict point scoring)
- **Competition-grade round flow** — seeded WA 720 outdoor
  (recurve/compound/barebow), WA 18 m indoor, and Kings of Archery 30
  qualification rounds; WA field faces (80/60/40/20 cm, including the
  20 cm same-face rule) in free practice. Practice ends are recorded
  but never scored, and the explicit, never-automatic
  practice→scoring transition asks whether faces were changed (it
  decides whether practice holes count as known holes later)
- **Persistence and history** — every arrow syncs to SQLite as you
  score; sessions survive app kills and reopen from History exactly
  where they stopped
- **Equipment profiles** — sessions tagged with bow setups: eight
  bow types (recurve, compound, barebow, traditional, longbow,
  historical, Mongolian horsebow, other), shown with division glyphs
  in the pickers, carrying versioned per-type specs (draw weight,
  brace height, sight marks, …)
- **Photo scoring** — one photo per end (camera or gallery:
  downscaled, EXIF-stripped, content-addressed by SHA-256;
  retaking replaces): automatic single-face calibration arbitrates
  classical candidates (contour, gradient voting, zone-color
  profile) with learned rim and ring-edge/conic proposers through a
  verify/refine gate, with a four-tap manual fallback; 3-spot sheets
  use a joint sheet fit. Taps land *on the photo* with perspective
  correction, and on-device recognition proposes the end's arrows for
  confirmation. The default hybrid combines Peak and the real-photo
  fine-tuned LiteRT AI; Holes (pure Dart or OpenCV) and the
  individual engines stay selectable. Earlier-end holes are
  subtracted, including the same-hole and close-group cases. 3-spot
  sheets calibrate as one sheet and score per spot
- **Stats** — per-distance average trends, equipment comparison,
  arrow-value distributions, group spread in on-face centimeters
  (extreme spread + centroid-based tightness), animated end replay,
  and per-spot groups on multi-spot faces
- **Backup** — a full data export / validate / replace-all archive
  from Settings
- **Fourteen locales** (English default) and a system / light /
  dark theme selector
- **Optional recognition-data program** — off by default behind its
  own consent screen: contributes recognition runs and a re-encoded
  photo to improve detection. Nothing leaves the phone without the
  opt-in (see [docs/PRIVACY.md](docs/PRIVACY.md))

## Where it is going

Making recognition better: improving the learned on-device engines
with the consent-gated corpus the program above collects,
end-over-end differencing on consecutive photos, full field rounds
on the multi-segment engine, and signed iOS distribution. See
"Input strategy" in the [design doc](docs/DESIGN.md).

## Tech stack

- [Flutter](https://flutter.dev) — Android first; tagged iOS builds
  are unsigned IPAs for sideloading
- Pure-Dart domain layer (scoring rules, round math, hole tracking,
  stats) with no Flutter imports, unit-testable on the host VM
- drift (SQLite) for persistence behind a repository interface;
  photos as content-addressed files via a `PhotoStore`
- Riverpod for state; one recognition-engine interface covering Peak,
  Holes (pure Dart or `opencv_dart`), the real-photo fine-tuned LiteRT
  AI model, and the default hybrid
- An optional thin Cloudflare Worker ([service/](service/)) collects
  consented recognition telemetry — labels only, never inference

## Development

Prerequisites: the [Flutter SDK](https://docs.flutter.dev/get-started/install),
plus Android Studio when running on an Android device or emulator.

```sh
flutter pub get     # install dependencies
flutter test        # run the test suite (no device needed)
flutter run         # run on a connected device or emulator
```

A pre-commit hook mirrors the CI gates that can be scoped to the
commit: staged `.dart` files must be `dart format`-clean (checked
as staged blobs, so unrelated working-tree changes never block a
commit), and staging `service/` files runs the Worker's biome
format check and `tsc --noEmit` — the same steps worker-ci runs —
only when `service/` has no unstaged edits, since both see the
working tree rather than the commit; they defer to CI otherwise.
A commit-msg hook additionally requires the DCO `Signed-off-by:`
trailer (`git commit -s`) on every commit — see
[CONTRIBUTING.md](CONTRIBUTING.md).
Enable the hooks once per clone:

```sh
git config core.hooksPath .githooks
```

Bypass with `git commit --no-verify` for throwaway WIP commits — CI
still checks everything pushed.

macOS without full Xcode (Command Line Tools only): the opencv_dart
native build needs a one-time cache seed — run
`tool/bootstrap_opencv_native.sh` after `flutter clean` or fresh
clones (it is idempotent and explains itself). Linux and full-Xcode
machines, including CI, are not affected.

Building for Android additionally needs `ninja` on the PATH
(`brew install ninja`): dartcv4's native build generates the Android
CMake project with the Ninja generator. CI's Ubuntu runners ship it
preinstalled; macOS and Linux desktops may not.

Running on a physical device: enable Developer options → USB
debugging on the phone, plug in, accept the debugging prompt.

After changing the drift tables, regenerate the database code:

```sh
dart run build_runner build --delete-conflicting-outputs
```

The launcher icon is generated, not hand-drawn: this renders the
sources and installs the iOS and Android icon sets (including the
Android adaptive and monochrome layers):

```sh
dart run tool/app_icon/generate.dart --install .
```

## Project layout

- [lib/domain/](lib/domain/) — scoring engine, faces and rounds,
  session model, hole tracking, statistics (pure Dart)
- [lib/db/](lib/db/) — drift schema and the session repository
- [lib/photos/](lib/photos/) — photo store and image processing
- [lib/recognition/](lib/recognition/) — the calibration chain and
  the detection engines
- [lib/l10n/](lib/l10n/) — the fourteen locales' strings (`.arb`)
- [lib/ui/](lib/ui/) — screens, controllers, target face widget
- [assets/icons/](assets/icons/) — equipment-type glyphs and the
  brand mark, rendered with flutter_svg (provenance in its README)
- [service/](service/) — the collection Worker for the opt-in data
  program (Cloudflare Workers + R2 + D1)
- [training/](training/) — the learned engines' models, data
  generators, and export stack (PyTorch → LiteRT)
- [tool/](tool/) — dev-time scripts: opencv native bootstrap, the app
  icon generator, the recognition debug harness, release/version
  helpers

## Documentation

- [docs/DESIGN.md](docs/DESIGN.md) — requirements, data model,
  architecture, and the design decision record
- [docs/DATA_SERVICE.md](docs/DATA_SERVICE.md) — the collection
  service: topology, run-record contract, enrollment, milestones
- [docs/TRAINING.md](docs/TRAINING.md) — the training contingency:
  tasks, data, export stack, and the measurement layer
- [docs/RELEASE.md](docs/RELEASE.md) — how a tag becomes a release:
  channels, signing, local Android builds, the one-time console setup
- [docs/PRIVACY.md](docs/PRIVACY.md) — the privacy policy
- [docs/ROADMAP.md](docs/ROADMAP.md) — what orders the work and why
  (open items live in the issues)

## Contributing

Issues and PRs are welcome — the ground rules live in
[CONTRIBUTING.md](CONTRIBUTING.md). Native speakers of the thirteen
non-English locales can especially help: validating or improving
translations ([#58](https://github.com/stefano81/upshot/issues/58)).

## License

Copyright (c) 2026 Stefano Braghin.

Licensed under the [GNU General Public License v3](LICENSE).

