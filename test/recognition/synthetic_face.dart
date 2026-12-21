/// Synthetic rectified faces for engine tests: painted WA rings,
/// punched arrow holes, camera-like softening.
///
/// Matches the v1 recognition scope (docs/DESIGN.md): single-spot,
/// standard WA coloring, metric 10-zone faces.
library;

import 'dart:math' as math;
import 'dart:typed_data';

import 'package:image/image.dart' as img;

import 'package:upshot/domain/target_face.dart';
import 'package:upshot/photos/homography.dart';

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
  return zoneIsBlack ? img.ColorRgb8(196, 176, 148) : img.ColorRgb8(28, 25, 22);
}

/// The WA zone color for [face]'s zone [zone] (0 = innermost) —
/// the painter's own palette, public for tests that repaint spots
/// (the paper-bow test displaces one).
img.ColorRgb8 zoneColor(TargetFace face, int zone) =>
    _zoneColors[10 - (face.maxValue - zone)];

/// The paper multi-spot sheets are printed on — the color between
/// spots (kept identical by the occlusion tests, which must leave
/// no edge).
final img.ColorRgb8 sheetPaperColor = img.ColorRgb8(248, 248, 242);

/// One punched hole on a painted multi-spot sheet: spot-local,
/// face-normalized position.
class SheetHole {
  const SheetHole(this.spot, this.x, this.y);

  final int spot;

  /// Face-normalized, spot-local (see [paintFace]).
  final double x;
  final double y;
}

/// Paints a whole printed multi-spot sheet (#24 tests): white
/// paper, the spots at their template positions
/// ([TargetFace.sheetSpotCentersCm]) with WA zone colors, holes
/// punched spot-locally. Sheet centimeters map to pixels via
/// [cmToPx] with the sheet-space origin at the canvas center, so
/// the caller can reconstruct every correspondence the estimator
/// should find. [marginCm] of blank paper surrounds the print.
img.Image paintSheet(
  TargetFace face, {
  required double cmToPx,
  List<SheetHole> holes = const [],
  double marginCm = 2,
  bool soften = true,
}) {
  final centers = face.sheetSpotCentersCm;
  final r = face.radiusCm;
  var minX = -marginCm;
  var maxX = marginCm;
  var minY = -marginCm;
  var maxY = marginCm;
  for (final (cx, cy) in centers) {
    minX = math.min(minX, cx - r - marginCm);
    maxX = math.max(maxX, cx + r + marginCm);
    minY = math.min(minY, cy - r - marginCm);
    maxY = math.max(maxY, cy + r + marginCm);
  }
  final width = ((maxX - minX) * cmToPx).ceil();
  final height = ((maxY - minY) * cmToPx).ceil();
  final image = img.Image(width: width, height: height, numChannels: 3);
  img.fillRect(
    image,
    x1: 0,
    y1: 0,
    x2: width - 1,
    y2: height - 1,
    color: sheetPaperColor,
  );

  // Sheet cm → sheet px: the bounds' top-left is the canvas's
  // top-left. (The layout's centroid is NOT the bounds' center —
  // anchoring (0, 0) at the canvas middle would clip the apex rim
  // on triangular sheets.)
  (int, int) toPx(double x, double y) =>
      (((x - minX) * cmToPx).round(), ((y - minY) * cmToPx).round());

  for (final (cx, cy) in centers) {
    final (centerX, centerY) = toPx(cx, cy);
    // Rings, rim to center — same indexing [paintFace] uses.
    for (var zone = face.zoneCount - 1; zone >= 0; zone--) {
      img.fillCircle(
        image,
        x: centerX,
        y: centerY,
        radius: math.max(1, ((zone + 1) / face.zoneCount * r * cmToPx).ceil()),
        color: _zoneColors[10 - (face.maxValue - zone)],
      );
    }
  }

  final holeRadius = face.shaftRadiusMm * cmToPx / 10;
  for (final hole in holes) {
    final (cx, cy) = centers[hole.spot];
    final (px, py) = toPx(cx + hole.x * r, cy + hole.y * r);
    img.fillCircle(
      image,
      x: px,
      y: py,
      radius: math.max(1, holeRadius.round()),
      color: img.ColorRgb8(28, 25, 22),
    );
  }

  if (!soften) return image;
  final blurred = img.gaussianBlur(image, radius: 1);
  return img.decodeJpg(img.encodeJpg(blurred, quality: 85))!;
}

/// Warps [source] into a [width]×[height] photo through [toSource]
/// (target photo px → source px), edge-replicated exactly like the
/// recognition pipeline's rectification — the synthetic-photo twin
/// of `rectifyToFace`.
img.Image warpThrough(
  img.Image source,
  Homography toSource, {
  required int width,
  required int height,
}) {
  final out = img.Image(width: width, height: height, numChannels: 3);
  final maxX = source.width - 1.0;
  final maxY = source.height - 1.0;
  for (var y = 0; y < height; y++) {
    for (var x = 0; x < width; x++) {
      final (sx, sy) = toSource.apply(x.toDouble(), y.toDouble());
      out.setPixel(
        x,
        y,
        source.getPixelInterpolate(sx.clamp(0.0, maxX), sy.clamp(0.0, maxY)),
      );
    }
  }
  return out;
}

/// A painted [face] photo, boss-padded, with the rim [rimPx] from
/// the canvas center — the geometry the UI tests' manual
/// calibration taps assume (the tap circle is the rim). JPEG like
/// a camera photo, so the layout check classifies it the way it
/// classifies real captures.
Uint8List paintedFacePhotoBytes(
  TargetFace face, {
  int rimPx = 100,
  int canvasPx = 400,
}) {
  final painted = paintFace(face, resolution: rimPx * 2);
  final image = img.Image(width: canvasPx, height: canvasPx, numChannels: 3);
  img.fillRect(
    image,
    x1: 0,
    y1: 0,
    x2: canvasPx - 1,
    y2: canvasPx - 1,
    color: img.ColorRgb8(112, 102, 92),
  );
  final offset = (canvasPx - rimPx * 2) ~/ 2;
  img.compositeImage(image, painted, dstX: offset, dstY: offset);
  return Uint8List.fromList(img.encodeJpg(image));
}

/// The vertical 3-spot sheet photo the UI tests' sheet taps assume:
/// rims at 50 px, spot centers at (140, 95), (140, 200) and
/// (140, 305) on the 400×400 canvas (5 px/cm, the sheet's printed
/// 2.1-radii spacing) — the compositing offset below lands the
/// 120-px-wide sheet paint at x=80..200, so the measured centers
/// sit at x=140, not the canvas center.
Uint8List paintedSheetPhotoBytes(TargetFace face, {int canvasPx = 400}) {
  final sheet = paintSheet(face, cmToPx: 5);
  final image = img.Image(width: canvasPx, height: canvasPx, numChannels: 3);
  img.fillRect(
    image,
    x1: 0,
    y1: 0,
    x2: canvasPx - 1,
    y2: canvasPx - 1,
    color: img.ColorRgb8(112, 102, 92),
  );
  img.compositeImage(image, sheet, dstX: 80, dstY: 35);
  return Uint8List.fromList(img.encodeJpg(image));
}
