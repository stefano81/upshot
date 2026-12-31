/// Conic and incidence geometry for the learned ring-edge calibration
/// (Task B): robust conic fits to ring points, the two-conic
/// rectification, and the Levenberg–Marquardt incidence polish.
///
/// A port of the numeric core of `training/common/calibration_geometry.py`
/// (`fit_conic_robust`, `conic_pair_rectify`, `fit_incidence`) so the
/// production calibration can use the same two-conic bootstrap the
/// research harness validated. The Python reference draws its RANSAC
/// samples and restart jitter from a torch generator; these ports use
/// a seeded `dart:math` generator, so results agree to the fit's own
/// accuracy rather than bit for bit.
library;

import 'dart:math' as math;

import '../photos/homography.dart';

/// A photo- or face-space point.
typedef Point2 = (double, double);

/// A row-major 3×3 matrix: `[m00, m01, m02, m10, …, m22]`.
typedef Matrix3 = List<double>;

/// The robust front-end's outcome: the fitted point-conic matrix
/// (null when no consensus survives), the inlier share of the input,
/// the inliers' angular coverage around the fitted centre (1 for a
/// full ring), and the robust (MAD) scale of the inliers' distances
/// in pixels.
class RobustConic {
  const RobustConic({
    required this.conic,
    required this.inlierFraction,
    required this.coverage,
    required this.residualScale,
  });

  final Matrix3? conic;
  final double inlierFraction;
  final double coverage;
  final double residualScale;
}

/// First-order (Sampson) distance from each of [points] to [conic],
/// in pixels: `|q| / ‖∇q‖` with q the conic's implicit equation.
List<double> conicDistance(Matrix3 conic, List<Point2> points) {
  return [
    for (final (x, y) in points)
      () {
        final q =
            conic[0] * x * x +
            (conic[1] + conic[3]) * x * y +
            conic[4] * y * y +
            (conic[2] + conic[6]) * x +
            (conic[5] + conic[7]) * y +
            conic[8];
        // ∇q / 2 for a symmetric conic: block·p + linear.
        final gx = conic[0] * x + conic[1] * y + conic[2];
        final gy = conic[3] * x + conic[4] * y + conic[5];
        return q.abs() / math.max(2 * math.sqrt(gx * gx + gy * gy), 1e-12);
      }(),
  ];
}

/// Weighted least-squares conic through [points] (Hartley-normalized
/// for conditioning), oriented so the quadratic block's trace is
/// positive.
Matrix3 _fitConicWeighted(List<Point2> points, List<double> weights) {
  var total = 0.0;
  var cx = 0.0;
  var cy = 0.0;
  for (var i = 0; i < points.length; i++) {
    total += weights[i];
    cx += points[i].$1 * weights[i];
    cy += points[i].$2 * weights[i];
  }
  cx /= total;
  cy /= total;
  var spread = 0.0;
  for (var i = 0; i < points.length; i++) {
    final dx = points[i].$1 - cx;
    final dy = points[i].$2 - cy;
    spread += (dx * dx + dy * dy) * weights[i];
  }
  spread = math.max(spread / total, 1e-30);
  final scale = math.sqrt(2.0 / spread);

  // The normal equations AᵀA of the design rows
  // [x², xy, y², x, y, 1] · sqrt(weight), in normalized coordinates.
  final normal = List.generate(6, (_) => List<double>.filled(6, 0));
  for (var i = 0; i < points.length; i++) {
    final x = (points[i].$1 - cx) * scale;
    final y = (points[i].$2 - cy) * scale;
    final row = [x * x, x * y, y * y, x, y, 1.0];
    for (var a = 0; a < 6; a++) {
      for (var b = a; b < 6; b++) {
        normal[a][b] += row[a] * row[b] * weights[i];
      }
    }
  }
  for (var a = 0; a < 6; a++) {
    for (var b = 0; b < a; b++) {
      normal[a][b] = normal[b][a];
    }
  }
  final (_, vectors) = _jacobiEigen(normal);
  final v = vectors.first;
  final normalized = <double>[
    v[0], v[1] / 2, v[3] / 2, //
    v[1] / 2, v[2], v[4] / 2,
    v[3] / 2, v[4] / 2, v[5],
  ];
  // conic = Nᵀ · normalized · N with N = [[s,0,−s·cx],[0,s,−s·cy],[0,0,1]].
  final n = <double>[scale, 0, -scale * cx, 0, scale, -scale * cy, 0, 0, 1];
  final conic = _multiply(_transpose(n), _multiply(normalized, n));
  if (conic[0] + conic[4] < 0) {
    return [for (final value in conic) -value];
  }
  return conic;
}

/// Outlier-rejected conic fit for contaminated ring evidence (arrow
/// shafts, shadows, decoy circles): RANSAC-seeded, then MAD-thresholded
/// refits on the consensus. Deterministic under [seed].
RobustConic fitConicRobust(
  List<Point2> points, {
  int seed = 0,
  int ransacDraws = 24,
  int refineRounds = 3,
}) {
  if (points.length < 5) {
    throw ArgumentError('robust conic fit needs >=5 points');
  }
  const none = RobustConic(
    conic: null,
    inlierFraction: 0,
    coverage: 0,
    residualScale: double.infinity,
  );
  final random = math.Random(seed);
  final count = points.length;
  var mx = 0.0;
  var my = 0.0;
  for (final (x, y) in points) {
    mx += x;
    my += y;
  }
  mx /= count;
  my /= count;
  var spread = 0.0;
  for (final (x, y) in points) {
    spread += math.sqrt((x - mx) * (x - mx) + (y - my) * (y - my));
  }
  spread /= count;
  final band = 0.03 * spread;

  Matrix3? bestConic;
  var bestCount = 4;
  final unit = List<double>.filled(5, 1);
  for (var draw = 0; draw < ransacDraws; draw++) {
    final chosen = <int>{};
    while (chosen.length < 5) {
      chosen.add(random.nextInt(count));
    }
    final sample = [for (final index in chosen) points[index]];
    final candidate = _fitConicWeighted(sample, unit);
    final inliers = conicDistance(candidate, points).where((d) => d < band);
    if (inliers.length > bestCount) {
      bestConic = candidate;
      bestCount = inliers.length;
    }
  }
  if (bestConic == null) return none;

  var weights = [
    for (final d in conicDistance(bestConic, points)) d < band ? 1.0 : 0.0,
  ];
  var conic = bestConic;
  for (var round = 0; round < refineRounds; round++) {
    if (weights.fold<double>(0, (a, b) => a + b) < 5) return none;
    conic = _fitConicWeighted(points, weights);
    final distances = conicDistance(conic, points);
    final scale = 1.4826 * _lowerMedian(_where(distances, weights));
    final limit = math.max(3.0 * scale, 1e-9);
    weights = [for (final d in distances) d < limit ? 1.0 : 0.0];
  }
  final finalDistances = conicDistance(conic, points);
  final residualScale = 1.4826 * _lowerMedian(_where(finalDistances, weights));

  // Angular coverage: the largest gap between consecutive inlier
  // angles around the fitted centre.
  final (centreX, centreY) = _ellipseCentre(conic);
  final angles = <double>[
    for (var i = 0; i < count; i++)
      if (weights[i] > 0.5)
        math.atan2(points[i].$2 - centreY, points[i].$1 - centreX),
  ]..sort();
  var largestGap = 0.0;
  for (var i = 0; i < angles.length; i++) {
    final next = i + 1 < angles.length
        ? angles[i + 1]
        : angles[0] + 2 * math.pi;
    largestGap = math.max(largestGap, next - angles[i]);
  }
  return RobustConic(
    conic: conic,
    inlierFraction: weights.fold<double>(0, (a, b) => a + b) / count,
    coverage: 1.0 - largestGap / (2 * math.pi),
    residualScale: residualScale,
  );
}

/// The values of [values] whose weight exceeds one half.
List<double> _where(List<double> values, List<double> weights) => [
  for (var i = 0; i < values.length; i++)
    if (weights[i] > 0.5) values[i],
];

/// The lower of the two middle values, as `torch.median` returns.
double _lowerMedian(List<double> values) {
  final sorted = List<double>.of(values)..sort();
  return sorted[(sorted.length - 1) ~/ 2];
}

/// The centre of the ellipse a point-conic matrix describes.
Point2 _ellipseCentre(Matrix3 conic) {
  final det = conic[0] * conic[4] - conic[1] * conic[3];
  if (det == 0) throw ArgumentError('degenerate conic');
  final bx = -conic[2];
  final by = -conic[5];
  return (
    (bx * conic[4] - conic[1] * by) / det,
    (conic[0] * by - conic[3] * bx) / det,
  );
}

/// A pair rectification and the consistency residuals the Python
/// reference reports with it. All are zero for two exact concentric
/// rings of the claimed radii; a wrong-ring pair, or conics that are
/// not concentric rings at all, leaves at least one large.
typedef ConicPairResult = ({
  Matrix3 homography,

  /// Relative mismatch of the two rings' ellipse shapes once the
  /// vanishing line is at infinity.
  double coaxialityError,

  /// Distance between the two ring centres, in outer-ring radii.
  double centerGap,

  /// The inner radius the pair implies minus the claimed one (face
  /// radii); infinite when the inner conic is not a real ellipse.
  double radiusRatioError,

  /// Relative mismatch of the pencil's simple/double eigenvalue ratio
  /// against `(radiusOuter / radiusInner)²`.
  double eigenvalueRatioError,
});

/// The photo→face homography from the fitted conics of two
/// concentric rings of known face radii, with its consistency
/// residuals, or null when the pair is not a recoverable
/// concentric-ring image (singular pencil, complex spectrum,
/// hyperbolic conic after projective removal).
///
/// Stratified, as the Python reference: the pencil `Q_outer·Q_inner⁻¹`
/// has one simple eigenvalue whose eigenvector is the vanishing line;
/// sending it to infinity leaves concentric co-axial ellipses, and
/// whitening the outer one fixes the similarity. The rotation (and
/// reflection) about the face centre is a gauge the rings cannot
/// determine.
ConicPairResult? conicPairRectify(
  Matrix3 conicOuter,
  Matrix3 conicInner,
  double radiusOuter,
  double radiusInner,
) {
  final Matrix3 pencil;
  try {
    pencil = _multiply(conicOuter, _inverse(conicInner));
  } on ArgumentError {
    return null;
  }
  final values = _realEigenvalues(pencil);
  if (values == null) return null;

  // The simple eigenvalue: the one farthest from its nearest neighbour.
  var simple = 0;
  var simpleGap = -1.0;
  for (var i = 0; i < 3; i++) {
    final gap = [
      for (var j = 0; j < 3; j++)
        if (j != i) (values[i] - values[j]).abs(),
    ].reduce(math.min);
    if (gap > simpleGap) {
      simple = i;
      simpleGap = gap;
    }
  }
  final double0 = values[(simple + 1) % 3];
  final double1 = values[(simple + 2) % 3];
  if (double0 * double1 == 0) return null;
  final claimedRatio = math.pow(radiusOuter / radiusInner, 2).toDouble();
  final eigenvalueRatioError =
      ((values[simple] / double0) - claimedRatio).abs() / claimedRatio;

  final line = _nullVector(pencil, values[simple]);
  if (line[2].abs() < 1e-12) return null;

  // Affine: the vanishing line to infinity.
  final projective = <double>[1, 0, 0, 0, 1, 0, line[0], line[1], line[2]];
  final Matrix3 inverse;
  try {
    inverse = _inverse(projective);
  } on ArgumentError {
    return null;
  }
  final inverseT = _transpose(inverse);
  final outerAffine = _multiply(inverseT, _multiply(conicOuter, inverse));
  final innerAffine = _multiply(inverseT, _multiply(conicInner, inverse));
  final Point2 centre;
  final Point2 innerCentre;
  try {
    centre = _ellipseCentre(outerAffine);
    innerCentre = _ellipseCentre(innerAffine);
  } on ArgumentError {
    return null;
  }
  final centerGap =
      math.sqrt(
        (centre.$1 - innerCentre.$1) * (centre.$1 - innerCentre.$1) +
            (centre.$2 - innerCentre.$2) * (centre.$2 - innerCentre.$2),
      ) /
      radiusOuter;
  final translate = <double>[1, 0, -centre.$1, 0, 1, -centre.$2, 0, 0, 1];
  final back = <double>[1, 0, centre.$1, 0, 1, centre.$2, 0, 0, 1];
  final backT = _transpose(back);
  final outerCentred = _multiply(backT, _multiply(outerAffine, back));
  final innerCentred = _multiply(backT, _multiply(innerAffine, back));
  final constant = outerCentred[8];
  final (blockValues, blockVectors) = _jacobiEigen([
    [outerCentred[0], outerCentred[1]],
    [outerCentred[3], outerCentred[4]],
  ]);
  if (blockValues[0] <= 0 || constant >= 0) return null;
  // A degenerate inner block refuses rather than dividing by zero.
  if (innerCentred[0] == 0) return null;

  // Metric: whiten the outer ring to a circle at radiusOuter.
  final k = radiusOuter / math.sqrt(-constant);
  final metric = <double>[
    for (var row = 0; row < 2; row++) ...[
      for (var column = 0; column < 2; column++)
        math.sqrt(blockValues[row]) * blockVectors[row][column] * k,
      0.0,
    ],
    0,
    0,
    1,
  ];
  final homography = _multiply(metric, _multiply(translate, projective));
  if (homography[8].abs() < 1e-12) return null;

  // Ring-2 co-axiality on the common orientation, and the radius the
  // pair implies for it.
  final scaleInner = outerCentred[0] / innerCentred[0];
  double frobenius(List<double> block) =>
      math.sqrt(block.fold<double>(0, (sum, v) => sum + v * v));
  final blockOuter = [
    outerCentred[0],
    outerCentred[1],
    outerCentred[3],
    outerCentred[4],
  ];
  final coaxialityError =
      frobenius([
        scaleInner * innerCentred[0] - blockOuter[0],
        scaleInner * innerCentred[1] - blockOuter[1],
        scaleInner * innerCentred[3] - blockOuter[2],
        scaleInner * innerCentred[4] - blockOuter[3],
      ]) /
      frobenius(blockOuter);
  final innerConstant = scaleInner * innerCentred[8];
  final radiusRatioError = innerConstant >= 0
      ? double.infinity
      : math.sqrt(innerConstant / constant) * radiusOuter - radiusInner;
  return (
    homography: [for (final value in homography) value / homography[8]],
    coaxialityError: coaxialityError,
    centerGap: centerGap,
    radiusRatioError: radiusRatioError,
    eigenvalueRatioError: eigenvalueRatioError,
  );
}

/// The three real eigenvalues of a 3×3 matrix with one simple and one
/// double eigenvalue (the pencil of two concentric ring conics), or
/// null for a degenerate matrix or a complex spectrum. Trigonometric cubic solution; the
/// rounding-level split of the double root is harmless because only
/// the simple root's value and eigenvector are used.
List<double>? _realEigenvalues(Matrix3 m) {
  final trace = m[0] + m[4] + m[8];
  final minors =
      (m[0] * m[4] - m[1] * m[3]) +
      (m[0] * m[8] - m[2] * m[6]) +
      (m[4] * m[8] - m[5] * m[7]);
  final det =
      m[0] * (m[4] * m[8] - m[5] * m[7]) -
      m[1] * (m[3] * m[8] - m[5] * m[6]) +
      m[2] * (m[3] * m[7] - m[4] * m[6]);
  // λ³ + aλ² + bλ + c = 0 with a = −trace, b = minors, c = −det,
  // depressed by λ = t − a/3: t³ + pt + q = 0.
  final a = -trace;
  final p = minors - a * a / 3;
  final q = 2 * a * a * a / 27 - a * minors / 3 - det;
  if (p >= 0) return null;
  final radius = 2 * math.sqrt(-p / 3);
  final rawCosine = 3 * q / (2 * p) * math.sqrt(-3 / p);
  // |cosine| > 1 is a complex pair, not a real root to clamp onto: the
  // eigenvector of a fabricated root is no vanishing line. A pair of
  // concentric rings has a double root, so |cosine| = 1 up to the
  // fits' noise, which on 194 real photos never exceeded it.
  if (rawCosine.abs() > 1 + 1e-3) return null;
  final cosine = rawCosine.clamp(-1.0, 1.0);
  final angle = math.acos(cosine) / 3;
  return [
    for (var k = 0; k < 3; k++)
      radius * math.cos(angle - 2 * math.pi * k / 3) - a / 3,
  ];
}

/// A unit vector in the null space of `m − value·I` (rank 2): the
/// cross product of its two most independent rows.
List<double> _nullVector(Matrix3 m, double value) {
  final rows = [
    for (var i = 0; i < 3; i++)
      [for (var j = 0; j < 3; j++) m[i * 3 + j] - (i == j ? value : 0.0)],
  ];
  List<double>? best;
  var bestNorm = -1.0;
  for (final (i, j) in const [(0, 1), (0, 2), (1, 2)]) {
    final a = rows[i];
    final b = rows[j];
    final cross = [
      a[1] * b[2] - a[2] * b[1],
      a[2] * b[0] - a[0] * b[2],
      a[0] * b[1] - a[1] * b[0],
    ];
    final norm = math.sqrt(cross.fold<double>(0, (s, v) => s + v * v));
    if (norm > bestNorm) {
      best = cross;
      bestNorm = norm;
    }
  }
  return [for (final value in best!) value / math.max(bestNorm, 1e-300)];
}

/// The photo-space first-order distance of each observation to the
/// ring the candidate transform assigns it: `|q| / ‖∇q‖`, q the
/// ring's implicit equation in photo coordinates under [params] (the
/// first eight entries of a transform with h33 = 1).
List<double> geometricIncidenceResiduals(
  List<double> params,
  List<Point2> photo,
  List<double> radii,
) {
  final h = [...params, 1.0];
  return [
    for (var i = 0; i < photo.length; i++)
      () {
        final (x, y) = photo[i];
        final m0 = h[0] * x + h[1] * y + h[2];
        final m1 = h[3] * x + h[4] * y + h[5];
        final m2 = h[6] * x + h[7] * y + h[8];
        final r2 = radii[i] * radii[i];
        final q = m0 * m0 + m1 * m1 - r2 * m2 * m2;
        final s2 = -r2 * m2;
        final gx = 2 * (m0 * h[0] + m1 * h[3] + s2 * h[6]);
        final gy = 2 * (m0 * h[1] + m1 * h[4] + s2 * h[7]);
        return q / math.max(math.sqrt(gx * gx + gy * gy), 1e-12);
      }(),
  ];
}

/// The cardinal DLT over four photo points in top/right/bottom/left
/// order, paired with the canonical cardinals at [radius]: the
/// starting estimate for an incidence fit.
Matrix3 cardinalFromPoints(List<Point2> points, {double radius = 1.0}) {
  const cardinal = <Point2>[(0, -1), (1, 0), (0, 1), (-1, 0)];
  return Homography.fromPointPairs([
    for (var i = 0; i < 4; i++)
      HomographyPointPair(
        photoX: points[i].$1,
        photoY: points[i].$2,
        faceX: cardinal[i].$1 * radius,
        faceY: cardinal[i].$2 * radius,
      ),
  ]).matrix;
}

/// [estimate] (photo → face) with its face frame rotated, and
/// mirrored when needed, to the cardinal gauge the other proposers
/// use: the photo-frame extremes of the ring at [radius] (top, right,
/// bottom, left) land on the face's cardinal points.
///
/// Two concentric rings fix the face only up to a rotation and a
/// reflection about its centre. Radial scoring is blind to that gauge,
/// but the rectified face fed to the hole detector and the overlays
/// drawn on the photo are not.
Matrix3 alignToCardinalGauge(Matrix3 estimate, {double radius = 1.0}) {
  final inverse = Homography.fromMatrix(estimate).inverse;
  const samples = 720;
  final faceRing = [
    for (var i = 0; i < samples; i++)
      (
        radius * math.cos(2 * math.pi * i / samples),
        radius * math.sin(2 * math.pi * i / samples),
      ),
  ];
  final photoRing = [for (final (x, y) in faceRing) inverse.apply(x, y)];
  var top = photoRing.first;
  var right = photoRing.first;
  var bottom = photoRing.first;
  var left = photoRing.first;
  for (final p in photoRing) {
    if (p.$2 < top.$2) top = p;
    if (p.$1 > right.$1) right = p;
    if (p.$2 > bottom.$2) bottom = p;
    if (p.$1 < left.$1) left = p;
  }
  final cardinal = Homography.fromMatrix(
    cardinalFromPoints([top, right, bottom, left], radius: radius),
  );
  final target = [for (final (x, y) in photoRing) cardinal.apply(x, y)];

  // The rotation (after an optional mirror) taking the estimate's
  // face points to where the cardinal convention puts them.
  var bestCost = double.infinity;
  var best = const <double>[1, 0, 0, 0, 1, 0, 0, 0, 1];
  for (final mirror in const [1.0, -1.0]) {
    var cross = 0.0;
    var dot = 0.0;
    for (var i = 0; i < samples; i++) {
      final ax = faceRing[i].$1;
      final ay = mirror * faceRing[i].$2;
      cross += ax * target[i].$2 - ay * target[i].$1;
      dot += ax * target[i].$1 + ay * target[i].$2;
    }
    final angle = math.atan2(cross, dot);
    final c = math.cos(angle);
    final s = math.sin(angle);
    var cost = 0.0;
    for (var i = 0; i < samples; i++) {
      final ax = faceRing[i].$1;
      final ay = mirror * faceRing[i].$2;
      final dx = c * ax - s * ay - target[i].$1;
      final dy = s * ax + c * ay - target[i].$2;
      cost += dx * dx + dy * dy;
    }
    if (cost < bestCost) {
      bestCost = cost;
      best = [c, -s * mirror, 0, s, c * mirror, 0, 0, 0, 1];
    }
  }
  final aligned = _multiply(best, estimate);
  return [for (final value in aligned) value / aligned[8]];
}

/// Levenberg–Marquardt on the geometric incidence residuals,
/// multi-start around [init] (restart 0 is [init] itself, the others
/// jitter it), returning the best-cost transform with h33 = 1 and its
/// cost.
(Matrix3, double) fitIncidence(
  List<Point2> photo,
  List<double> radii,
  Matrix3 init, {
  int restarts = 8,
  int iterations = 300,
  double jitter = 0.02,
  int seed = 0,
}) {
  List<double> residuals(List<double> params) =>
      geometricIncidenceResiduals(params, photo, radii);

  final base = [for (var i = 0; i < 8; i++) init[i] / init[8]];
  final random = math.Random(seed);
  List<double>? bestParams;
  var bestCost = double.infinity;
  for (var restart = 0; restart < restarts; restart++) {
    final start = restart == 0
        ? List<double>.of(base)
        : [for (final value in base) value + jitter * _gaussian(random)];
    final (params, cost) = _levenbergMarquardt(residuals, start, iterations);
    if (cost < bestCost) {
      bestParams = params;
      bestCost = cost;
    }
  }
  return ([...bestParams!, 1.0], bestCost);
}

double _gaussian(math.Random random) {
  final u = 1.0 - random.nextDouble();
  return math.sqrt(-2 * math.log(u)) *
      math.cos(2 * math.pi * random.nextDouble());
}

/// One Levenberg–Marquardt run: damped Gauss–Newton steps with an
/// adaptive lambda, accepted only on cost decrease. The Jacobian is
/// a central difference.
(List<double>, double) _levenbergMarquardt(
  List<double> Function(List<double>) residuals,
  List<double> start,
  int iterations,
) {
  var params = start;
  var lambda = 1e-3;
  var residual = residuals(params);
  var cost = _dot(residual, residual);
  final n = params.length;
  for (var iteration = 0; iteration < iterations; iteration++) {
    final jacobian = List.generate(n, (_) => <double>[]);
    for (var j = 0; j < n; j++) {
      final step = 1e-6 * math.max(params[j].abs(), 1e-3);
      final plus = List<double>.of(params)..[j] += step;
      final minus = List<double>.of(params)..[j] -= step;
      final up = residuals(plus);
      final down = residuals(minus);
      jacobian[j] = [
        for (var i = 0; i < up.length; i++) (up[i] - down[i]) / (2 * step),
      ];
    }
    final normal = [
      for (var a = 0; a < n; a++)
        [for (var b = 0; b < n; b++) _dot(jacobian[a], jacobian[b])],
    ];
    final gradient = [for (var a = 0; a < n; a++) _dot(jacobian[a], residual)];
    for (var a = 0; a < n; a++) {
      normal[a][a] += lambda * math.max(normal[a][a], 1e-12);
    }
    final step = _solve(normal, [for (final g in gradient) -g]);
    if (step == null) {
      lambda *= 10;
      continue;
    }
    final candidate = [for (var a = 0; a < n; a++) params[a] + step[a]];
    final candidateResidual = residuals(candidate);
    final candidateCost = _dot(candidateResidual, candidateResidual);
    if (candidateCost < cost) {
      params = candidate;
      residual = candidateResidual;
      cost = candidateCost;
      lambda = math.max(lambda / 3, 1e-12);
      if (math.sqrt(_dot(step, step)) < 1e-14) break;
    } else {
      lambda *= 10;
      if (lambda > 1e10) break;
    }
  }
  return (params, cost);
}

double _dot(List<double> a, List<double> b) {
  var sum = 0.0;
  for (var i = 0; i < a.length; i++) {
    sum += a[i] * b[i];
  }
  return sum;
}

/// Gaussian elimination with partial pivoting; null when singular.
List<double>? _solve(List<List<double>> matrix, List<double> rhs) {
  final n = rhs.length;
  final a = [for (final row in matrix) List<double>.of(row)];
  final b = List<double>.of(rhs);
  for (var column = 0; column < n; column++) {
    var pivot = column;
    for (var row = column + 1; row < n; row++) {
      if (a[row][column].abs() > a[pivot][column].abs()) pivot = row;
    }
    if (!(a[pivot][column].abs() > 1e-300)) return null;
    if (pivot != column) {
      final rowSwap = a[pivot];
      a[pivot] = a[column];
      a[column] = rowSwap;
      final valueSwap = b[pivot];
      b[pivot] = b[column];
      b[column] = valueSwap;
    }
    for (var row = column + 1; row < n; row++) {
      final factor = a[row][column] / a[column][column];
      for (var k = column; k < n; k++) {
        a[row][k] -= factor * a[column][k];
      }
      b[row] -= factor * b[column];
    }
  }
  final x = List<double>.filled(n, 0);
  for (var row = n - 1; row >= 0; row--) {
    var sum = b[row];
    for (var k = row + 1; k < n; k++) {
      sum -= a[row][k] * x[k];
    }
    x[row] = sum / a[row][row];
  }
  return x.every((value) => value.isFinite) ? x : null;
}

Matrix3 _multiply(Matrix3 a, Matrix3 b) {
  final out = List<double>.filled(9, 0);
  for (var i = 0; i < 3; i++) {
    for (var j = 0; j < 3; j++) {
      var sum = 0.0;
      for (var k = 0; k < 3; k++) {
        sum += a[i * 3 + k] * b[k * 3 + j];
      }
      out[i * 3 + j] = sum;
    }
  }
  return out;
}

Matrix3 _transpose(Matrix3 m) => [
  m[0], m[3], m[6], //
  m[1], m[4], m[7],
  m[2], m[5], m[8],
];

/// The inverse of a 3×3 matrix; throws [ArgumentError] when singular.
Matrix3 _inverse(Matrix3 m) {
  final c00 = m[4] * m[8] - m[5] * m[7];
  final c01 = m[5] * m[6] - m[3] * m[8];
  final c02 = m[3] * m[7] - m[4] * m[6];
  final det = m[0] * c00 + m[1] * c01 + m[2] * c02;
  if (det == 0 || !det.isFinite) {
    throw ArgumentError('singular matrix');
  }
  return [
    c00 / det,
    (m[2] * m[7] - m[1] * m[8]) / det,
    (m[1] * m[5] - m[2] * m[4]) / det, //
    c01 / det,
    (m[0] * m[8] - m[2] * m[6]) / det,
    (m[2] * m[3] - m[0] * m[5]) / det,
    c02 / det,
    (m[1] * m[6] - m[0] * m[7]) / det,
    (m[0] * m[4] - m[1] * m[3]) / det,
  ];
}

/// Eigen-decomposition of a symmetric matrix by cyclic Jacobi
/// rotations: eigenvalues ascending, and `vectors[i]` the unit
/// eigenvector of `values[i]`.
(List<double>, List<List<double>>) _jacobiEigen(List<List<double>> input) {
  final n = input.length;
  final a = [for (final row in input) List<double>.of(row)];
  final v = [
    for (var i = 0; i < n; i++)
      [for (var j = 0; j < n; j++) i == j ? 1.0 : 0.0],
  ];
  var diagonalSquares = 0.0;
  for (var i = 0; i < n; i++) {
    diagonalSquares += a[i][i] * a[i][i];
  }
  for (var sweep = 0; sweep < 60; sweep++) {
    var off = 0.0;
    for (var p = 0; p < n; p++) {
      for (var q = p + 1; q < n; q++) {
        off += a[p][q] * a[p][q];
      }
    }
    if (off <= 1e-32 * math.max(diagonalSquares, 1e-300)) break;
    for (var p = 0; p < n - 1; p++) {
      for (var q = p + 1; q < n; q++) {
        if (a[p][q] == 0) continue;
        final theta = (a[q][q] - a[p][p]) / (2 * a[p][q]);
        final t =
            (theta >= 0 ? 1.0 : -1.0) /
            (theta.abs() + math.sqrt(theta * theta + 1));
        final c = 1 / math.sqrt(t * t + 1);
        final s = t * c;
        for (var k = 0; k < n; k++) {
          final akp = a[k][p];
          final akq = a[k][q];
          a[k][p] = c * akp - s * akq;
          a[k][q] = s * akp + c * akq;
        }
        for (var k = 0; k < n; k++) {
          final apk = a[p][k];
          final aqk = a[q][k];
          a[p][k] = c * apk - s * aqk;
          a[q][k] = s * apk + c * aqk;
        }
        for (var k = 0; k < n; k++) {
          final vkp = v[k][p];
          final vkq = v[k][q];
          v[k][p] = c * vkp - s * vkq;
          v[k][q] = s * vkp + c * vkq;
        }
      }
    }
  }
  final order = List<int>.generate(n, (i) => i)
    ..sort((x, y) => a[x][x].compareTo(a[y][y]));
  return (
    [for (final i in order) a[i][i]],
    [
      for (final i in order) [for (var k = 0; k < n; k++) v[k][i]],
    ],
  );
}
