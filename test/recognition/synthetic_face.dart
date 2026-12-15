/// Synthetic rectified faces for engine tests: painted WA rings,
/// punched arrow holes, camera-like softening.
///
/// Matches the v1 recognition scope (docs/DESIGN.md): single-spot,
/// standard WA coloring, metric 10-zone faces.
library;

import 'dart:math' as math;

import 'package:image/image.dart' as img;

import 'package:archery_scorer/domain/target_face.dart';

/// One punched hole at a face-normalized position. [color] overrides
/// the automatic hole color (dark on light zones, light boss-through
/// on the black zone) — used to test contrast sensitivity.
class PunchedHole {
  const PunchedHole(this.x, this.y, {this.color});

  final double x;
  final double y;
  final img.ColorRgb8? color;
}

/// WA 10-zone colors by score value, 10 (center) → 1 (rim).
final List<img.ColorRgb8> _zoneColors = [
  img.ColorRgb8(255, 214, 10), // 10 gold
  img.ColorRgb8(255, 214, 10), // 9 gold
  img.ColorRgb8(227, 28, 35), // 8 red
  img.ColorRgb8(227, 28, 35), // 7 red
  img.ColorRgb8(0, 158, 224), // 6 blue
  img.ColorRgb8(0, 158, 224), // 5 blue
  img.ColorRgb8(24, 24, 24), // 4 black
  img.ColorRgb8(24, 24, 24), // 3 black
  img.ColorRgb8(248, 248, 242), // 2 white
  img.ColorRgb8(248, 248, 242), // 1 white
];

/// Paints a rectified [face] at [resolution]² pixels with [holes]
/// punched, softened like a camera photo (blur + JPEG round-trip)
/// unless [soften] is false. [pinHole] adds the small (~2 mm) center
/// pin present on real faces.
img.Image paintFace(
  TargetFace face, {
  required int resolution,
  List<PunchedHole> holes = const [],
  bool soften = true,
  bool pinHole = false,
}) {
  final image = img.Image(
    width: resolution,
    height: resolution,
    numChannels: 3,
  );
  // The boss behind the face fills the square's corners.
  img.fillRect(
    image,
    x1: 0,
    y1: 0,
    x2: resolution - 1,
    y2: resolution - 1,
    color: img.ColorRgb8(112, 102, 92),
  );

  // Rings, rim to center: zone z spans radii [z/zoneCount,
  // (z+1)/zoneCount] of the face.
  final faceRadius = (resolution - 1) / 2;
  final centerX = (resolution - 1) ~/ 2;
  final centerY = (resolution - 1) ~/ 2;
  for (var zone = face.zoneCount - 1; zone >= 0; zone--) {
    img.fillCircle(
      image,
      x: centerX,
      y: centerY,
      radius: math.max(1, ((zone + 1) / face.zoneCount * faceRadius).ceil()),
      color: _zoneColors[10 - (face.maxValue - zone)],
    );
  }

  final mmToPx = resolution / (face.diameterCm * 10);
  if (pinHole) {
    img.fillCircle(
      image,
      x: centerX,
      y: centerY,
      radius: math.max(1, (1.0 * mmToPx).round()),
      color: img.ColorRgb8(28, 25, 22),
    );
  }

  final holeRadius = face.shaftRadiusMm * mmToPx;
  for (final hole in holes) {
    img.fillCircle(
      image,
      x: ((hole.x + 1) / 2 * (resolution - 1)).round(),
      y: ((hole.y + 1) / 2 * (resolution - 1)).round(),
      radius: math.max(1, holeRadius.round()),
      color: hole.color ?? _holeColor(face, hole.x, hole.y),
    );
  }

  if (!soften) return image;
  final blurred = img.gaussianBlur(image, radius: 1);
  return img.decodeJpg(img.encodeJpg(blurred, quality: 85))!;
}

/// What a hole looks like on [face] at face position (x, y): the
/// boss showing through the paper — near-black on the light zones,
/// light tan against the black zone's ink.
img.ColorRgb8 _holeColor(TargetFace face, double x, double y) {
  final radial = math.sqrt(x * x + y * y);
  final zone = math.min(face.zoneCount - 1, (radial * face.zoneCount).floor());
  final value = face.maxValue - zone;
  // The 4-3 ring on 10-zone faces.
  final zoneIsBlack = value >= 3 && value <= 4;
  return zoneIsBlack
      ? img.ColorRgb8(196, 176, 148)
      : img.ColorRgb8(28, 25, 22);
}
