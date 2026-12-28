/// Geometric agreement between two candidate calibrations (#186's
/// both-pass-but-disagree policy): how far apart two photo→face
/// transforms place the scoring geometry, measured where it
/// matters — on the face disc's radii.
///
/// The measure is `b ∘ a⁻¹` evaluated over the unit disc: the
/// radial displacement of sample points, maxed. Radial by design:
/// a pure face-plane rotation between the candidates (the incidence
/// family's gauge — two solutions of the ring construction can
/// differ by exactly this) displaces no radius and reads zero
/// disagreement, while any boundary-relevant difference (a ring
/// locked at the wrong scale, a shifted center, a different
/// projective branch) moves radii and reads its worst displacement
/// in face units. One ring width is 0.1; the layout check's own
/// boundary tolerance is 0.075 — disagreements beyond that put
/// boundaries in different places, which is the policy's conflict.
library;

import 'dart:math' as math;

import '../photos/homography.dart';

/// The conflict threshold: two accepted candidates whose scoring
/// geometry disagrees by more than the layout check's own boundary
/// tolerance (0.075 face radii) are geometrically incompatible —
/// picking one silently is the failure mode the policy exists to
/// remove.
const double kCalibrationDisagreementTolerance = 0.075;

/// The worst radial disagreement between [a] and [b] over the face
/// disc, in face units (rim = 1). Both must be photo→face
/// transforms of the same photo.
double geometricDisagreement(Homography a, Homography b, {int perRing = 24}) {
  final roundTrip = b.compose(a.inverse);
  var worst = 0.0;
  for (final radius in const [0.4, 0.7, 1.0]) {
    for (var i = 0; i < perRing; i++) {
      final angle = 2 * math.pi * i / perRing;
      final (x, y) = roundTrip.apply(
        radius * math.cos(angle),
        radius * math.sin(angle),
      );
      final disagreement = (math.sqrt(x * x + y * y) - radius).abs();
      if (disagreement > worst) worst = disagreement;
    }
  }
  return worst;
}
