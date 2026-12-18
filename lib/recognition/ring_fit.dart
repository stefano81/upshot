/// The harmonic ring fit shared by the calibration family's
/// estimators (extracted from gradient_voting.dart when the
/// zone-profile estimator (#21) needed the same machinery): a
/// measured ring — the rim, or an inner zone boundary — as a
/// harmonic polar curve fitted to (angle, radius) samples.
library;

import 'dart:math' as math;
import 'dart:typed_data';

import '../photos/homography.dart';

/// One ring measurement, in pixel coordinates relative to the
/// measurement center (ray paths), or normalized to the ring's
/// radius (the fit's input — the estimators normalize before
/// fitting).
class RingPoint {
  const RingPoint(this.x, this.y);
  final double x;
  final double y;
}

double _square(double x) => x * x;

/// A fitted ring: `r(θ) = R + c1·cosθ + s1·sinθ + c2·cos2θ + s2·sin2θ`
/// (normalized: R in units of the ring radius).
///
/// The first harmonics absorb the center offset — a circle seen
/// off-center reads as a first-harmonic radius modulation — and
/// the second harmonics the eccentricity of a tilted ring. One
/// linear equation per ring point: no degenerate-conic failures,
/// and no subset collapse. This is the classic star-scan fit from
/// metrology; it replaced a direct conic OLS that a single garbage
/// ray could pull off the true rim, after which the trim amputated
/// the legitimate spread instead of the garbage (58 rays → 17
/// inliers on the framed debug photo, 2026-12-17).
class RingFit {
  const RingFit({
    required this.centerX,
    required this.centerY,
    required this.semiMajor,
    required this.semiMinor,
    required this.majorAngle,
    required this.coefficients,
  });

  /// Fitted center offset from the measurement center, normalized
  /// units (ring radius = 1).
  final double centerX;
  final double centerY;

  /// Semi-axes, normalized units, and the major-axis direction in
  /// radians.
  final double semiMajor;
  final double semiMinor;
  final double majorAngle;

  /// (R, c1, s1, c2, s2).
  final List<double> coefficients;

  /// The model's radius at [theta], normalized units.
  double radiusAt(double theta) =>
      coefficients[0] +
      coefficients[1] * math.cos(theta) +
      coefficients[2] * math.sin(theta) +
      coefficients[3] * math.cos(2 * theta) +
      coefficients[4] * math.sin(2 * theta);
}

/// Fits the harmonic ring. Null when the system is degenerate or
/// the result is not a closed ring (R ≤ 0, or eccentricity beyond
/// the ~2:1 the plausibility gates allow anyway).
RingFit? fitRing(List<RingPoint> points) {
  final n = List.generate(5, (_) => List.filled(5, 0.0));
  final q = List.filled(5, 0.0);
  for (final p in points) {
    final theta = math.atan2(p.y, p.x);
    final r = math.sqrt(p.x * p.x + p.y * p.y);
    final row = [
      1.0,
      math.cos(theta),
      math.sin(theta),
      math.cos(2 * theta),
      math.sin(2 * theta),
    ];
    for (var j = 0; j < 5; j++) {
      q[j] += row[j] * r;
      for (var k = j; k < 5; k++) {
        n[j][k] += row[j] * row[k];
      }
    }
  }
  for (var j = 0; j < 5; j++) {
    for (var k = 0; k < j; k++) {
      n[j][k] = n[k][j];
    }
  }
  List<double> p;
  try {
    p = Homography.solveLinearSystem(n, q);
  } on ArgumentError {
    return null;
  }
  final r0 = p[0];
  final c1 = p[1];
  final s1 = p[2];
  final c2 = p[3];
  final s2 = p[4];
  if (r0 <= 0) return null;
  final ecc = math.sqrt(c2 * c2 + s2 * s2) / r0;
  if (ecc >= 1 / 3) return null;
  return RingFit(
    centerX: c1,
    centerY: s1,
    semiMajor: r0 * (1 + ecc),
    semiMinor: r0 * (1 - ecc),
    majorAngle: 0.5 * math.atan2(s2, c2),
    coefficients: p,
  );
}

/// Radial residual (|measured − model|) of every point against
/// [fit], then the subset within the cut and its mean absolute
/// residual. The 2% floor keeps tight fits from trimming
/// themselves apart: a partial arc's fit is slightly
/// ill-conditioned, and a pure 2σ rule nibbles the arc ends round
/// over round (diagnosed on the partial-rim synthetic: 53 rays →
/// 24 in three rounds). Real outliers sit far above the floor.
(List<RingPoint>, double) trimRing(RingFit fit, List<RingPoint> points) {
  final residuals = Float32List(points.length);
  var sum = 0.0;
  for (var j = 0; j < points.length; j++) {
    final p = points[j];
    final theta = math.atan2(p.y, p.x);
    final r = math.sqrt(p.x * p.x + p.y * p.y);
    final res = (r - fit.radiusAt(theta)).abs();
    residuals[j] = res;
    sum += res;
  }
  final mean = sum / points.length;
  var variance = 0.0;
  for (final r in residuals) {
    variance += _square(r - mean);
  }
  final sigma = math.sqrt(variance / points.length);
  // The 5% floor is the measured ray noise on real photos (~7 px
  // on a 148-px rim): below it, the trim shaves genuine scatter
  // round over round (58 rays → 20 inliers on the framed photo)
  // and before it existed, tight fits nibbled partial arcs apart.
  // Real outliers sit far above it.
  final cut = math.max(2 * sigma, 0.05);
  final kept = <RingPoint>[
    for (var j = 0; j < points.length; j++)
      if (residuals[j] <= cut) points[j],
  ];
  if (kept.isEmpty) return (points, mean);
  var keptSum = 0.0;
  for (var j = 0; j < points.length; j++) {
    if (residuals[j] <= cut) keptSum += residuals[j];
  }
  return (kept, keptSum / kept.length);
}

/// Angular coverage of the ring points around the fitted center
/// (normalized space): the occupied fraction of 36 ten-degree bins,
/// and the span they extend over (360° minus the largest empty
/// gap).
(double, double) arcCoverage(List<RingPoint> points, RingFit fit) {
  final bins = List.filled(36, false);
  for (final p in points) {
    final angle = math.atan2(p.y - fit.centerY, p.x - fit.centerX);
    var bin = (angle / (math.pi / 18)).floor();
    if (bin < 0) bin += 36;
    bins[bin.clamp(0, 35)] = true;
  }
  var occupied = 0;
  for (final b in bins) {
    if (b) occupied++;
  }
  // Largest circular run of empty bins: scan two passes so a gap
  // wrapping the 0°/360° seam counts once.
  var maxGap = 0;
  var run = 0;
  for (var pass = 0; pass < 2; pass++) {
    for (final b in bins) {
      if (b) {
        run = 0;
      } else {
        run++;
        if (run > maxGap) maxGap = run;
      }
    }
  }
  if (maxGap > 36) maxGap = 36;
  return (occupied / 36, 10.0 * (36 - maxGap));
}
