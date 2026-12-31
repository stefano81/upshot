import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:upshot/photos/homography.dart';
import 'package:upshot/recognition/conic_geometry.dart';

/// A tilted view: face (-1…1)² → photo pixels, as the inverse of a
/// photo → face transform.
final _truth = Homography.fromMatrix(const [
  0.0021,
  0.0004,
  -1.1,
  -0.0003,
  0.0027,
  -1.3,
  0.00004,
  0.00009,
  1.0,
]);

List<Point2> _photoRing(double radius, int count, {double phase = 0}) => [
  for (var i = 0; i < count; i++)
    _truth.inverse.apply(
      radius * math.cos(phase + 2 * math.pi * i / count),
      radius * math.sin(phase + 2 * math.pi * i / count),
    ),
];

double _faceRadius(Matrix3 estimate, Point2 photo) {
  final (x, y) = Homography.fromMatrix(estimate).apply(photo.$1, photo.$2);
  return math.sqrt(x * x + y * y);
}

void main() {
  test('fitConicRobust recovers a ring through contamination', () {
    final ring = _photoRing(0.8, 48);
    final contaminated = [
      ...ring,
      // Decoy points well off the ring.
      for (var i = 0; i < 10; i++) (ring[i].$1 + 60, ring[i].$2 - 45),
    ];
    final fit = fitConicRobust(contaminated);
    expect(fit.conic, isNotNull);
    expect(fit.coverage, greaterThan(0.95));
    expect(fit.inlierFraction, closeTo(48 / 58, 0.02));
    for (final distance in conicDistance(fit.conic!, ring)) {
      expect(distance, lessThan(0.05));
    }
  });

  test('fitConicRobust reports the arc an occlusion leaves', () {
    final arc = _photoRing(0.8, 96).sublist(0, 48);
    final fit = fitConicRobust(arc);
    expect(fit.coverage, closeTo(0.5, 0.05));
  });

  test('conicPairRectify rebuilds the face from two concentric rings', () {
    final outer = fitConicRobust(_photoRing(0.8, 48)).conic!;
    final inner = fitConicRobust(_photoRing(0.4, 48)).conic!;
    final estimate = conicPairRectify(outer, inner, 0.8, 0.4)!.homography;
    // Rotation about the face centre is a gauge: compare radii.
    for (final radius in [0.2, 0.4, 0.6, 0.8, 1.0]) {
      for (final photo in _photoRing(radius, 24, phase: 0.3)) {
        expect(_faceRadius(estimate, photo), closeTo(radius, 1e-6));
      }
    }
  });

  test('conicPairRectify reports zero residuals for exact rings', () {
    final outer = fitConicRobust(_photoRing(0.8, 48)).conic!;
    final inner = fitConicRobust(_photoRing(0.4, 48)).conic!;
    final pair = conicPairRectify(outer, inner, 0.8, 0.4)!;
    expect(pair.coaxialityError, lessThan(1e-6));
    expect(pair.centerGap, lessThan(1e-6));
    expect(pair.radiusRatioError.abs(), lessThan(1e-6));
    expect(pair.eigenvalueRatioError, lessThan(1e-6));
  });

  test('conicPairRectify exposes a wrong claimed ring radius', () {
    final outer = fitConicRobust(_photoRing(0.8, 48)).conic!;
    final inner = fitConicRobust(_photoRing(0.4, 48)).conic!;
    // The inner ring is 0.4, claimed to be 0.6.
    final pair = conicPairRectify(outer, inner, 0.8, 0.6)!;
    expect(pair.eigenvalueRatioError, greaterThan(0.5));
    expect(pair.radiusRatioError, lessThan(-0.15));
  });

  test('conicPairRectify refuses a pencil with complex eigenvalues', () {
    // Two non-concentric ellipses: Q_outer·Q_inner⁻¹ has the eigenvalues
    // 0.9453 and 0.5421 ± 0.2273i. Clamping onto three real roots built
    // a finite homography out of that.
    final outer = [
      2.751012, 0.754064, 0.127395, //
      0.754064, 2.950054, 0.000742, //
      0.127395, 0.000742, -1.0,
    ];
    final inner = [
      4.208247, -0.500957, -0.642716, //
      -0.500957, 4.271344, 1.024657, //
      -0.642716, 1.024657, -1.0,
    ];
    expect(conicPairRectify(outer, inner, 0.8, 0.4), isNull);
  });

  test('conicPairRectify refuses a singular inner conic', () {
    final circle = fitConicRobust(_photoRing(0.8, 48)).conic!;
    final singular = [1.0, 0.0, 0.0, 0.0, 1.0, 0.0, 0.0, 0.0, 0.0];
    expect(conicPairRectify(circle, singular, 0.8, 0.4), isNull);
  });

  test('fitIncidence polishes a perturbed transform onto the rings', () {
    final photo = [
      for (final radius in [0.4, 0.8]) ..._photoRing(radius, 48, phase: 0.1),
    ];
    final radii = [for (var i = 0; i < 96; i++) i < 48 ? 0.4 : 0.8];
    final start = [..._truth.matrix];
    for (var i = 0; i < 8; i++) {
      start[i] *= 1 + 0.02 * (i.isEven ? 1 : -1);
    }
    final (fitted, cost) = fitIncidence(
      photo,
      radii,
      start,
      restarts: 1,
      iterations: 100,
    );
    expect(cost, lessThan(1e-6));
    for (final radius in [0.4, 0.8]) {
      for (final p in _photoRing(radius, 12, phase: 0.7)) {
        expect(_faceRadius(fitted, p), closeTo(radius, 1e-4));
      }
    }
  });

  test('alignToCardinalGauge removes the rotation and reflection gauge', () {
    final outer = fitConicRobust(_photoRing(0.8, 48)).conic!;
    final inner = fitConicRobust(_photoRing(0.4, 48)).conic!;
    final base = conicPairRectify(outer, inner, 0.8, 0.4)!.homography;
    Matrix3 rotated(double angle, double mirror) {
      final c = math.cos(angle);
      final s = math.sin(angle);
      final gauge = <double>[c, -s * mirror, 0, s, c * mirror, 0, 0, 0, 1];
      final product = List<double>.filled(9, 0);
      for (var i = 0; i < 3; i++) {
        for (var j = 0; j < 3; j++) {
          for (var k = 0; k < 3; k++) {
            product[i * 3 + j] += gauge[i * 3 + k] * base[k * 3 + j];
          }
        }
      }
      return product;
    }

    final reference = alignToCardinalGauge(rotated(0, 1));
    for (final (angle, mirror) in [(1.1, 1.0), (2.9, -1.0), (-0.6, -1.0)]) {
      final aligned = alignToCardinalGauge(rotated(angle, mirror));
      for (final photo in _photoRing(0.8, 16, phase: 0.2)) {
        final a = Homography.fromMatrix(aligned).apply(photo.$1, photo.$2);
        final b = Homography.fromMatrix(reference).apply(photo.$1, photo.$2);
        expect(a.$1, closeTo(b.$1, 2e-3));
        expect(a.$2, closeTo(b.$2, 2e-3));
      }
    }
    // The aligned face keeps the photo's orientation: the photo's
    // topmost ring point lands near the face's top (0, -r).
    final ring = _photoRing(1.0, 720);
    final top = ring.reduce((a, b) => a.$2 < b.$2 ? a : b);
    final (x, y) = Homography.fromMatrix(reference).apply(top.$1, top.$2);
    // A rotation cannot match the cardinal DLT exactly under a
    // tilted view, hence the tolerance.
    expect(x, closeTo(0, 0.05));
    expect(y, closeTo(-1, 0.05));
  });
}
