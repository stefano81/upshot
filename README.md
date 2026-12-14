# Archery Scorer

Personal archery scoring app: training log and competition scoring for a
single archer, with photo-based arrow recognition as the long-term input
method.

> **Status:** early development (Phase 0 — domain layer). The plan,
> data model and architecture decisions live in
> [docs/DESIGN.md](docs/DESIGN.md).

## What it will do

- **Manual scoring** — value picker and tap-on-target, for WA indoor,
  outdoor and field disciplines plus free practice
- **Photo scoring** — photograph the end, tap arrows on the photo with
  perspective correction
- **Assisted recognition** — on-device detection of arrow holes with
  human confirmation, subtracting holes from earlier ends (the north
  star; see "Input strategy" in the design doc)
- **Stats** — totals, averages, group spread, per-distance trends,
  equipment comparison

## Tech stack

- [Flutter](https://flutter.dev) — Android first, iOS open
- Pure-Dart domain layer (scoring rules, round math, stats) with no
  Flutter imports, unit-testable on the host VM
- drift (SQLite) for persistence; OpenCV planned for recognition

## Development

Prerequisites: the [Flutter SDK](https://docs.flutter.dev/get-started/install),
plus Android Studio when running on an Android device or emulator.

```sh
flutter pub get     # install dependencies
flutter test        # run the test suite (no device needed)
flutter run         # run on a connected device or emulator
```

## Project layout

- [lib/domain/](lib/domain/) — scoring engine, round definitions,
  session value types, hole tracking
- [docs/DESIGN.md](docs/DESIGN.md) — requirements, data model,
  architecture

## License

Copyright (c) 2026 Stefano Braghin.

Licensed under the [GNU General Public License v3](LICENSE).
