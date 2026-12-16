# Equipment type icons

One stroke glyph per `EquipmentType` (recurve, compound, barebow,
traditional, longbow, historical, other), rendered by
`lib/ui/equipment_icon.dart` via `flutter_svg`.

## Provenance and license

All glyphs derive from the `bow` icon of
[Tabler Icons](https://github.com/tabler/tabler-icons) (`icons/outline/bow.svg`):

- `equipment_other.svg` — Tabler's `bow` verbatim.
- `equipment_barebow.svg` — Tabler's `bow` with the arrow removed
  (smooth D-profile limb curve + string only).
- `equipment_recurve.svg` — recurve-profile limbs
  (S-curve, tips curling past the string nocks), plus a sight
  (stem + pin circle on the upper limb) and a long stabilizer rod from the
  grip crossing the string.
- `equipment_compound.svg` — redrawn in the same 24×24 stroke-2 style:
  straight riser and limbs, round cams at the tips, string grazing the cams.
- `equipment_traditional.svg` — recurve-profile limbs, no accessories.
- `equipment_longbow.svg` — same frame stretched longer and shallower:
  a tall D-profile arc and string.
- `equipment_historical.svg` — same frame with siyahs: the limbs kink
  at the string nocks into short angled tips (Asiatic/horsebow profile).

Tabler Icons is MIT-licensed; the notice below is retained as required.

```
MIT License

Copyright (c) 2020-2026 Paweł Kuna

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE.
```
