/// The WA colored-ink palette, shared by the calibration family's
/// zone-color stages: the gradient-voting estimator's scale anchor
/// (#32) and the zone-profile estimator (#21) both classify pixels
/// against it. Black and white are deliberately absent from
/// [waColoredInk]: dark backgrounds classify as black and white
/// walls as white, but nothing background-ish classifies as
/// saturated ink — which is the whole reason ink anchors zone
/// structure. The full zone palette ([waZonePalette]) is the
/// appearance data home the face contracts (#185) compose.
library;

import 'dart:math' as math;

import 'package:image/image.dart' as img;

/// The WA zone palette, zone letter → RGB — the appearance data
/// every classification stage reads, in its single home. RGB
/// values match the federated face spec as printed on the debug
/// photos' faces. The [FaceAppearanceProfile] composes this per
/// face type; nothing else should carry a copy.
const Map<String, (int, int, int)> waZonePalette = {
  'G': (255, 214, 10), // gold (10/9)
  'R': (227, 28, 35), // red (8/7)
  'B': (0, 158, 224), // blue (6/5)
  'K': (24, 24, 24), // black (4/3)
  'W': (248, 248, 242), // white (2/1)
};

/// The palette in ring order, gold outward.
const List<String> waPaletteOrder = ['G', 'R', 'B', 'K', 'W'];

/// The WA colored-ink rings (gold, red, blue) — the saturated
/// subset that pins face scale and structure: dark backgrounds
/// classify as black and white walls as white, but nothing
/// background-ish classifies as saturated ink.
final List<(int, int, int)> waColoredInk = [
  for (final key in const ['G', 'R', 'B']) waZonePalette[key]!,
];

/// Ink-classification tolerance — the value the photo-stats tool
/// has proven on the real debug photos (shading and JPEG must not
/// break it, backgrounds must not pass it).
const double waInkTolerance = 80.0;

/// Whether the pixel at ([x], [y]) is colored face ink (gold, red
/// or blue) within [waInkTolerance] of the palette.
bool isColoredInk(img.Image photo, int x, int y) {
  final p = photo.getPixel(x, y);
  for (final (r, g, b) in waColoredInk) {
    final d = math.sqrt(
      (p.r.toDouble() - r) * (p.r.toDouble() - r) +
          (p.g.toDouble() - g) * (p.g.toDouble() - g) +
          (p.b.toDouble() - b) * (p.b.toDouble() - b),
    );
    if (d <= waInkTolerance) return true;
  }
  return false;
}
