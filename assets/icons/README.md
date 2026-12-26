# Equipment type icons

One glyph per `EquipmentType` (recurve, compound, barebow,
traditional, longbow, historical, other), rendered by
`lib/ui/equipment_icon.dart` via `flutter_svg`. `horsebow` has no
dedicated glyph yet and shares `equipment_historical.svg` (the siyah
recurve is already horsebow-adjacent) via the `_sharedGlyphs` map in
`equipment_icon.dart`; give it its own entry when the SVG lands.

## Provenance and license

All glyphs — `equipment_barebow.svg`, `equipment_compound.svg`,
`equipment_historical.svg`, `equipment_longbow.svg`, `equipment_other.svg`,
`equipment_recurve.svg`, and `equipment_traditional.svg` — are original
drawings designed by Fabio Lorenzi (maintainer).

## App logo

`logo.png` is the brand mark itself — the Millennium Archers logo
the app theme is derived from (lib/ui/app_theme.dart). The source
art lives at `tool/app_icon/logo_2.png`; the icon generator
(`tool/app_icon/generate.dart --install .`) installs this copy
alongside the launcher icons it renders from the same mark. Shown
by the startup splash (lib/ui/splash_screen.dart). Like the
equipment glyphs, the mark is an original drawing by Fabio
Lorenzi (maintainer) — florenzi002 on GitHub.

## Acknowledgement mark

`millennium_archers.svg` is the Millennium Archers club mark, traced
from the club's reference image
(`309435667_1073846986652326_7570973689112192953_n.jpg`, 2026-12-24)
with potrace: gold and white layers on the coin's black field. It
is the club's mark, not the app's — that one is `logo.svg`. Shown
by the About screen's acknowledgement row.

## About-screen brand marks

`logo_github.svg` and `logo_sponsors.svg` are the GitHub and
GitHub Sponsors marks, path data from
[simple-icons](https://simpleicons.org) (CC0). The marks
themselves are GitHub, Inc. trademarks; this use — the About
screen's links to the repository and the sponsor campaign —
follows GitHub's logo guidelines. `logo_gnu.svg` is the GNU head
(also simple-icons, CC0 shape), a Free Software Foundation
trademark, used to identify the license the app ships under —
its sanctioned identification use. Rendered by
`lib/ui/about_screen.dart` via `flutter_svg`, tinted by the
surrounding `IconTheme`.
