/// The two-conic calibration bootstrap over learned ring-edge evidence
/// (Task B): fits conics to the per-ring edge points, rectifies the
/// two largest, and gates the result on how well the whole point set
/// agrees with it.
///
/// A port of `bootstrap` and `joint_fit` in
/// `training/tools/bootstrap_vet.py`, with the gates unmodified. The
/// evidence (the points per printed ring) and the layout check (a
/// second pass over the rectified face) are inputs, so this file is
/// pure geometry.
library;

import 'dart:math' as math;

import 'conic_geometry.dart';

/// The printed boundary each adjacent colour pair marks, as a
/// fraction of the face radius — also the evidence channel names.
const Map<String, double> conicRingRadii = {
  'G-R': 0.2,
  'R-B': 0.4,
  'B-K': 0.6,
  'K-W': 0.8,
};

/// Gate limits (face radii). With at least [wellSupportedRings] rings the
/// incidence and stability limits are twice the Python bootstrap's vetted
/// 0.015 and 0.02: hand taps on 40 FITA photos (25 accepted, 15 rejected
/// by the vetted limits, up to twice them) put every tap within 0.29 ring
/// of the rim and red ring. With fewer rings the vetted limits stay: on
/// 3-spot papers the two-ring fit lands between the faces with
/// `inc_p95` up to 0.029 and `stability` up to 0.035, inside the doubled
/// limits and outside the vetted ones.
const int wellSupportedRings = 3;
const double maxIncidenceP95 = 0.03;
const double maxStability = 0.04;
const double maxIncidenceP95ThinEvidence = 0.015;
const double maxStabilityThinEvidence = 0.02;
const double maxLayoutMedian = 0.015;

/// Pair-consistency limits, about three times the worst of 194 real
/// fitted pairs (coaxiality 0.040, radius 0.025, eigenvalue ratio
/// 0.083, centre gap 0); a wrong-ring pair misses them by an order of
/// magnitude (`training/tests/test_calibration_geometry.py`).
const double maxPairCoaxiality = 0.12;
const double maxPairCenterGap = 0.05;
const double maxPairRadiusError = 0.08;
const double maxPairEigenvalueError = 0.25;
const double maxInnerLayoutP95 = 0.03;

/// The incidence and stability limits for a fit supported by [rings] rings.
({double incidenceP95, double stability}) conicGateLimits(num rings) =>
    rings >= wellSupportedRings
    ? (incidenceP95: maxIncidenceP95, stability: maxStability)
    : (
        incidenceP95: maxIncidenceP95ThinEvidence,
        stability: maxStabilityThinEvidence,
      );

/// How the transform was obtained.
enum ConicRoute {
  /// Two robustly fitted ring conics rectified in closed form.
  pair,

  /// The sparse fallback: every point pooled into the incidence solver.
  joint,
}

/// The outcome of a bootstrap that produced a transform.
class ConicBootstrapResult {
  const ConicBootstrapResult({
    required this.estimate,
    required this.route,
    required this.gates,
    required this.accepted,
  });

  /// Photo → face, row-major with h33 = 1; the outer printed ring maps
  /// to its face radius. The rotation about the centre is a gauge.
  final Matrix3 estimate;
  final ConicRoute route;

  /// `inc_p95`, `stability`, `layout_median`, `inner_p95`, `n_rings`,
  /// `n_points`.
  final Map<String, double> gates;

  /// Whether every gate is within its limit.
  final bool accepted;
}

/// Per-ray (signed displacement in face radii, boundary name) of the
/// edge evidence on the face rectified by an estimate.
typedef LayoutDisplacements = List<(double, String)>;

/// Runs the bootstrap on [rings] (the edge points per boundary name in
/// photo pixels). [layout] measures the estimate on the rectified
/// face. Returns null when the evidence cannot support any transform;
/// otherwise the result carries `accepted`.
ConicBootstrapResult? conicBootstrap(
  Map<String, List<Point2>> rings,
  LayoutDisplacements Function(Matrix3 estimate) layout,
) {
  final fitted = <double, ({List<Point2> points, RobustConic fit})>{};
  for (final entry in rings.entries) {
    final radius = conicRingRadii[entry.key];
    if (radius == null || entry.value.length < 8) continue;
    final fit = fitConicRobust(entry.value);
    if (fit.conic == null || fit.coverage < 0.8) continue;
    fitted[radius] = (points: entry.value, fit: fit);
  }

  final Matrix3 estimate;
  final List<Point2> photo;
  final List<double> radii;
  final ConicRoute route;
  final int ringCount;
  if (fitted.length < 2) {
    final joint = _jointFit(rings);
    if (joint == null) return null;
    (estimate, photo, radii, ringCount) = joint;
    route = ConicRoute.joint;
  } else {
    final order = fitted.keys.toList()..sort((a, b) => b.compareTo(a));
    final rectified = conicPairRectify(
      fitted[order[0]]!.fit.conic!,
      fitted[order[1]]!.fit.conic!,
      order[0],
      order[1],
    );
    if (rectified == null) return null;
    // A pair that is not two concentric rings of the claimed radii is
    // refused here rather than left to the downstream gates.
    if (rectified.coaxialityError > maxPairCoaxiality ||
        rectified.centerGap > maxPairCenterGap ||
        rectified.radiusRatioError.abs() > maxPairRadiusError ||
        rectified.eigenvalueRatioError > maxPairEigenvalueError) {
      return null;
    }
    estimate = rectified.homography;
    photo = [];
    radii = [];
    for (final entry in fitted.entries) {
      final ring = entry.value;
      final distances = conicDistance(ring.fit.conic!, ring.points);
      // Floored: an exact ring (zero residual scale) must keep its points.
      final limit = math.max(3 * ring.fit.residualScale, 1e-9);
      for (var i = 0; i < distances.length; i++) {
        if (distances[i] < limit) {
          photo.add(ring.points[i]);
          radii.add(entry.key);
        }
      }
    }
    route = ConicRoute.pair;
    // The rings that contribute points, not the rings fitted: a ring
    // the band filter emptied supports nothing, and the loosened gates
    // are for fits that several rings actually support.
    ringCount = radii.toSet().length;
  }
  if (photo.isEmpty) return null;

  // The incidence residuals are photo pixels; the gates are face
  // radii. Convert by the points' mean distance from their centroid.
  final centroidX = photo.fold<double>(0, (s, p) => s + p.$1) / photo.length;
  final centroidY = photo.fold<double>(0, (s, p) => s + p.$2) / photo.length;
  var pixelRadius = 0.0;
  for (final (x, y) in photo) {
    pixelRadius += math.sqrt(
      (x - centroidX) * (x - centroidX) + (y - centroidY) * (y - centroidY),
    );
  }
  pixelRadius /= photo.length;
  List<double> normalized(Matrix3 transform) => [
    for (final r in geometricIncidenceResiduals(
      transform.sublist(0, 8),
      photo,
      radii,
    ))
      r.abs() / pixelRadius,
  ];
  final incidence = normalized(estimate);

  // Stability: refit on every other point in angular order and
  // measure the worst residual of the refit over all points.
  final angles = [
    for (final (x, y) in photo) math.atan2(y - centroidY, x - centroidX),
  ];
  final byAngle = List<int>.generate(photo.length, (i) => i)
    ..sort((a, b) => angles[a].compareTo(angles[b]));
  final half = [for (var i = 0; i < byAngle.length; i += 2) byAngle[i]];
  final (refit, _) = fitIncidence(
    [for (final i in half) photo[i]],
    [for (final i in half) radii[i]],
    estimate,
    restarts: 1,
    iterations: 60,
  );
  final stability = normalized(refit).reduce(math.max);

  final perBoundary = <String, List<double>>{};
  for (final (displacement, boundary) in layout(estimate)) {
    perBoundary.putIfAbsent(boundary, () => []).add(displacement.abs());
  }
  var layoutMedian = perBoundary.isEmpty ? double.infinity : 0.0;
  var innerP95 = double.infinity;
  for (final entry in perBoundary.entries) {
    final sorted = List<double>.of(entry.value)..sort();
    layoutMedian = math.max(layoutMedian, sorted[sorted.length ~/ 2]);
    if (conicRingRadii[entry.key]! <= 0.4) {
      final p95 = sorted[(0.95 * (sorted.length - 1)).floor()];
      innerP95 = innerP95.isInfinite ? p95 : math.max(innerP95, p95);
    }
  }
  final gates = <String, double>{
    'inc_p95': _quantile(incidence, 0.95),
    'stability': stability,
    'layout_median': layoutMedian,
    'inner_p95': innerP95,
    'n_rings': ringCount.toDouble(),
    'n_points': photo.length.toDouble(),
  };
  final limits = conicGateLimits(ringCount);
  final accepted =
      gates['inc_p95']! <= limits.incidenceP95 &&
      gates['stability']! <= limits.stability &&
      layoutMedian <= maxLayoutMedian &&
      innerP95 <= maxInnerLayoutP95;
  return ConicBootstrapResult(
    estimate: estimate,
    route: route,
    gates: gates,
    accepted: accepted,
  );
}

/// The sparse fallback: when fewer than two rings support independent
/// conic fits, pool every detected point with its ring identity into
/// the incidence solver. Initialised from a Kasa circle fit on the
/// most numerous ring, then trimmed: one joint fit, drop the
/// worst-residual fifth, refit.
(Matrix3, List<Point2>, List<double>, int)? _jointFit(
  Map<String, List<Point2>> rings,
) {
  var photo = <Point2>[];
  var radii = <double>[];
  for (final entry in rings.entries) {
    final radius = conicRingRadii[entry.key];
    if (radius != null && entry.value.length >= 6) {
      photo.addAll(entry.value);
      radii.addAll(List.filled(entry.value.length, radius));
    }
  }
  final distinct = radii.toSet().length;
  if (distinct < 2 || photo.length < 16) return null;

  // Seed from the most numerous ring that actually enters the fit,
  // never from a ring that was excluded for having too few points.
  var best = <Point2>[];
  for (final entry in rings.entries) {
    if (conicRingRadii[entry.key] == null || entry.value.length < 6) continue;
    if (entry.value.length > best.length) best = entry.value;
  }
  // Kasa circle fit: 2x·cx + 2y·cy + c = x² + y², by normal equations.
  final normal = List.generate(3, (_) => List<double>.filled(3, 0));
  final rhs = List<double>.filled(3, 0);
  for (final (x, y) in best) {
    final row = [2 * x, 2 * y, 1.0];
    final target = x * x + y * y;
    for (var a = 0; a < 3; a++) {
      for (var b = 0; b < 3; b++) {
        normal[a][b] += row[a] * row[b];
      }
      rhs[a] += row[a] * target;
    }
  }
  final List<double> solution;
  try {
    solution = _solve3(normal, rhs);
  } on ArgumentError {
    return null;
  }
  final (cx, cy, c) = (solution[0], solution[1], solution[2]);
  final radius = math.sqrt(math.max(c + cx * cx + cy * cy, 1e-9));
  final init = cardinalFromPoints([
    (cx, cy - radius),
    (cx + radius, cy),
    (cx, cy + radius),
    (cx - radius, cy),
  ]);
  var (estimate, _) = fitIncidence(
    photo,
    radii,
    init,
    restarts: 2,
    iterations: 120,
  );
  final residuals = [
    for (final r in geometricIncidenceResiduals(
      estimate.sublist(0, 8),
      photo,
      radii,
    ))
      r.abs(),
  ];
  final limit = _quantile(residuals, 0.8);
  final keep = [
    for (var i = 0; i < residuals.length; i++)
      if (residuals[i] <= limit) i,
  ];
  if (keep.length >= 16) {
    (estimate, _) = fitIncidence(
      [for (final i in keep) photo[i]],
      [for (final i in keep) radii[i]],
      estimate,
      restarts: 1,
      iterations: 80,
    );
    photo = [for (final i in keep) photo[i]];
    radii = [for (final i in keep) radii[i]];
  }
  return (estimate, photo, radii, radii.toSet().length);
}

/// Cramer's rule for a 3×3 system; throws [ArgumentError] when singular.
List<double> _solve3(List<List<double>> a, List<double> b) {
  double determinant(List<List<double>> m) =>
      m[0][0] * (m[1][1] * m[2][2] - m[1][2] * m[2][1]) -
      m[0][1] * (m[1][0] * m[2][2] - m[1][2] * m[2][0]) +
      m[0][2] * (m[1][0] * m[2][1] - m[1][1] * m[2][0]);
  final det = determinant(a);
  if (det == 0) throw ArgumentError('singular system');
  return [
    for (var column = 0; column < 3; column++)
      determinant([
            for (var i = 0; i < 3; i++)
              [for (var j = 0; j < 3; j++) j == column ? b[i] : a[i][j]],
          ]) /
          det,
  ];
}

/// Linear-interpolated quantile, as `torch.quantile`.
double _quantile(List<double> values, double q) {
  final sorted = List<double>.of(values)..sort();
  final position = q * (sorted.length - 1);
  final low = position.floor();
  final high = position.ceil();
  return sorted[low] + (sorted[high] - sorted[low]) * (position - low);
}
