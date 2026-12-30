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
///
/// A zone's score is [TargetFace.zoneValue] — the face's explicit
/// table when it carries one (non-WA rulesets: the Kings of Archery
/// recurve qualification scores the whole gold as 10), otherwise the
/// linear `maxValue − zoneIndex`.
ArrowScore scoreArrow(TargetFace face, double x, double y) {
  // A blank bale has no rings to score against (#193): every
  // arrow records its position and nothing else. The 0 keeps
  // totals and averages honestly empty rather than inventing a
  // one-zone score.
  if (face.blankBale) return const ArrowScore(value: 0, isX: false);

  final radiusMm = _effectiveRadiusMm(face, x, y);
  final zoneIndex = face.zoneIndexForRadiusMm(radiusMm);

  // Outside the last zone is a miss.
  if (zoneIndex >= face.zoneCount) {
    return const ArrowScore(value: 0, isX: false);
  }

  var value = face.zoneValue(zoneIndex);
  // The inner-ten boundary sits at [TargetFace.xRingZoneFraction] of
  // the innermost zone's width — half of it, the printed WA ring, by
  // default; the whole innermost zone where a ruleset marks it all
  // as X. Where the small ring is not an X but WA's compound 10
  // (the 60/40 cm compound faces), `value` alone separates it from
  // the 9 (#17).
  final inInnerTen = zoneIndex == 0 && radiusMm <= face.xRingRadiusCm * 10;
  final isX = inInnerTen && face.hasXRing;

  // Compound variant: outside the inner ten, the rest of the
  // innermost zone scores one less.
  if (face.innerTenOnly && zoneIndex == 0 && !inInnerTen) {
    value = face.zoneValue(0) - 1;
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
