# Upshot

Personal archery scoring app: training log and competition scoring for a
single archer, with photo-based arrow recognition as the long-term input
method.

> **Status:** Phase 0 complete (scoring, persistence, history, stats),
> Phase 1 (photos) underway. The plan, data model and architecture
> decisions live in [docs/DESIGN.md](docs/DESIGN.md); the working list
> in [docs/ROADMAP.md](docs/ROADMAP.md).

## What it does today

- **Manual scoring, two input modes** — a value pad (X/10–1/M) and a
  tap-on-target face that computes the score from where you tap, with
  the WA line-breaker rule toggleable (shaft touching a line scores
  higher, or strict point scoring)
- **Competition-grade round flow** — seeded WA rounds (720 outdoor
  recurve/compound/barebow, 18 m indoor) with practice ends before
  scoring: recorded but never scored, and an explicit, never-automatic
  practice→scoring transition that asks whether faces were changed
  (it decides whether practice holes count as known holes later)
- **Persistence and history** — every arrow syncs to SQLite as you
  score; sessions survive app kills and reopen from History exactly
  where they stopped
- **Equipment profiles** — sessions tagged with bow setups: seven
  bowstyles (recurve, compound, barebow, traditional, longbow,
  historical, other — a World Archery/IFAA hybrid), each shown with
  its own glyph in the pickers
- **End photos** — camera or gallery per end: downscaled, EXIF-stripped,
  content-addressed by SHA-256; retaking replaces
- **Stats** — per-distance average trends, equipment comparison,
  arrow-value distributions, and group spread in on-face centimeters
  (extreme spread + centroid-based tightness) for tap-scored arrows

## Where it is going

Photograph the end, tap arrows *on the photo* with perspective
correction, then on-device recognition of arrow holes with human
confirmation — subtracting holes from earlier ends, including the
same-hole and close-group cases. See "Input strategy" in the
[design doc](docs/DESIGN.md).

## Tech stack

- [Flutter](https://flutter.dev) — Android first, iOS open
- Pure-Dart domain layer (scoring rules, round math, hole tracking,
  stats) with no Flutter imports, unit-testable on the host VM
- drift (SQLite) for persistence behind a repository interface;
  photos as content-addressed files via a `PhotoStore`
- Riverpod for state; OpenCV (`opencv_dart`, on-device) and a pure-Dart
  detector behind one recognition engine interface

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
Enable the hook once per clone:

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
- [lib/ui/](lib/ui/) — screens, controllers, target face widget
- [assets/icons/](assets/icons/) — equipment-type glyphs, rendered
  with flutter_svg (Tabler-derived; provenance and license in its
  README)
- [tool/](tool/) — dev-time scripts: opencv native bootstrap, the app
  icon generator
- [docs/DESIGN.md](docs/DESIGN.md) — requirements, data model,
  architecture; [docs/ROADMAP.md](docs/ROADMAP.md) — working list

## License

Copyright (c) 2026 Stefano Braghin.

Licensed under the [GNU General Public License v3](LICENSE).

Bundled third-party assets keep their upstream licenses: the
equipment-type glyphs in [assets/icons/](assets/icons/) derive from
[Tabler Icons](https://github.com/tabler/tabler-icons) (MIT); the
license notice and provenance live in
[assets/icons/README.md](assets/icons/README.md).
