/// Arrow scoring: face-normalized coordinates in, score out.
library;

import 'dart:math' as math;

import 'target_face.dart';

/// The score of one arrow: [value] points (0 = miss) and [isX] when it
/// landed in the inner-10 ring.
class ArrowScore {
  const ArrowScore({required this.value, required this.isX});

  final int value;
  final bool isX;

  /// Scorecard notation: `X`, `M` or the plain number.
  String get notation => isX ? 'X' : (value == 0 ? 'M' : '$value');
}

/// Scores a single arrow hit against [face].
///
/// [x], [y] are face-normalized coordinates for the spot that was hit:
/// `(0, 0)` is the spot center, `1.0` is the spot radius.
///
/// Zone lookup uses the arrow's radial distance from the spot center.
/// With [TargetFace.lineBreaker] enabled (WA rules) the shaft radius is
/// subtracted first, so an arrow whose shaft reaches across a zone line
/// scores the inner zone. An arrow whose *center* lies exactly on a
/// line scores the outer zone — a measure-zero case for tapped or
/// recognized positions, documented here so the convention is explicit.
ArrowScore scoreArrow(TargetFace face, double x, double y) {
  final radiusMm = _effectiveRadiusMm(face, x, y);
  final zoneWidthMm = face.zoneWidthCm * 10;
  final zoneIndex = (radiusMm / zoneWidthMm).floor();

  // Outside the last zone is a miss.
  if (zoneIndex >= face.zoneCount) {
    return const ArrowScore(value: 0, isX: false);
  }

  var value = face.maxValue - zoneIndex;
  final isX =
      zoneIndex == 0 && face.hasXRing && radiusMm <= face.xRingRadiusCm * 10;

  // Compound variant: the outer half of the innermost zone is a 9.
  if (face.innerTenOnly && zoneIndex == 0 && !isX) {
    value = face.maxValue - 1;
  }

  return ArrowScore(value: value, isX: isX);
}

/// Radial distance from the spot center in millimeters, with the
/// line-cutter shaft allowance applied when the face enables it.
double _effectiveRadiusMm(TargetFace face, double x, double y) {
  final normalized = math.sqrt(x * x + y * y);
  final physicalMm = normalized * face.radiusCm * 10;
  if (!face.lineBreaker) {
    return physicalMm;
  }
  return math.max(0, physicalMm - face.shaftRadiusMm);
}
