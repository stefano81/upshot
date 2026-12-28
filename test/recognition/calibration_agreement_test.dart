/// #186's disagreement measure: the properties the policy depends
/// on — zero for agreeing transforms, zero for the rotational
/// gauge (the incidence family's freedom), the exact magnitude for
/// a scale conflict — and the winner policy's cases: contested
/// accepted candidates are flagged, never silently resolved.
library;

import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';

import 'package:upshot/photos/homography.dart';
import 'package:upshot/recognition/calibration_agreement.dart';

Homography _circle(double cx, double cy, double r) =>
    Homography.fromPointPairs([
      HomographyPointPair(photoX: cx, photoY: cy - r, faceX: 0, faceY: -1),
      HomographyPointPair(photoX: cx + r, photoY: cy, faceX: 1, faceY: 0),
      HomographyPointPair(photoX: cx, photoY: cy + r, faceX: 0, faceY: 1),
      HomographyPointPair(photoX: cx - r, photoY: cy, faceX: -1, faceY: 0),
    ]);

Homography _rotation(double degrees) {
  final angle = degrees * math.pi / 180;
  final cos = math.cos(angle);
  final sin = math.sin(angle);
  return Homography.fromMatrix([cos, -sin, 0, sin, cos, 0, 0, 0, 1]);
}

void main() {
  test('identical transforms disagree by zero', () {
    final a = _circle(200, 200, 100);
    expect(geometricDisagreement(a, a), lessThan(1e-9));
  });

  test('the rotational gauge reads zero — radii are what scoring sees', () {
    // Two solutions of the ring construction can differ by a pure
    // face-plane rotation (the incidence family's gauge). The
    // measure must read zero: it compares scoring geometry, not
    // overlay orientation.
    final a = _circle(200, 200, 100);
    for (final degrees in [17.0, 90.0, -113.0]) {
      expect(
        geometricDisagreement(a, _rotation(degrees).compose(a)),
        lessThan(1e-9),
        reason: '$degrees degrees',
      );
    }
  });

  test('a scale conflict reads its worst radial displacement', () {
    // Locks on circles 20% apart in radius: the round trip scales
    // face radii by 100/120, so the worst disagreement (at the
    // rim) is 1 - 100/120.
    final a = _circle(200, 200, 100);
    final b = _circle(200, 200, 120);
    expect(geometricDisagreement(a, b), closeTo(1 - 100 / 120, 1e-6));
  });

  test('a center shift reads its magnitude', () {
    // A 5%-of-radius shift between the candidates displaces radii
    // by up to the shift's magnitude.
    final a = _circle(200, 200, 100);
    final b = _circle(205, 200, 100);
    expect(geometricDisagreement(a, b), closeTo(0.05, 0.01));
  });
}
