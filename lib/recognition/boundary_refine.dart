/// Boundary refinement — #66's classical path, the *correct* step of
/// the measure → correct → re-verify loop (docs/TRAINING.md, "The
/// measurement layer", consumer 4).
///
/// The layout check's measurement is not only a verdict: uniformly
/// displaced boundaries with intact ring order are a calibration
/// scale error, quantified. This library fits the correction from
/// those measurements — a small constrained fit over the boundary
/// constraints — and composes it with the original calibration, so
/// the caller can re-rectify and re-verify with the same check. No
/// new detector: the measurement is the input, the transform is the
/// output.
///
/// v1 fits a single **uniform radial scale**. The measured boundary
/// positions are fractions of the face radius, i.e. face-space
/// radii, so the correction is a scale about the face origin in face
/// space, composed *after* the calibration: with `S` the scale by s
/// and `H` the calibration, the refined transform is `S ∘ H`. Worked
/// against `rectifyToFace`'s contract — output pixel at face radius
/// g samples the photo at `H⁻¹(g/s)` — a boundary measured at m
/// lands at `s·m`, so the least-squares s over `expected = s ×
/// measured` puts every readable boundary at its expected position,
/// and the TRUE rim (measured at 1/s by construction) at the canvas
/// edge, where the contract says it belongs. The round-trip test in
/// boundary_refine_test.dart pins this direction.
///
/// The fit NEVER judges quality. It returns null when the
/// measurement does not support a uniform scale, and the caller
/// keeps a returned correction only if the re-verified verdict
/// improves — correcting, re-rectifying and re-checking costs one
/// warp, and a correction that does not help is dropped, exactly as
/// a failed correction would be. That relax-on-failure is the
/// design's safety property; this library must not preempt it.
///
/// Extension point (v2, not built): boundary pairs that disagree on
/// a single scale — a progressive displacement, the signature of the
/// circular model's ellipse error under perspective — return null
/// here. The same signature feeds an affine or ellipse-conic fit
/// over the boundary constraints, composed the same way; only this
/// library's fit and its null conditions change.
library;

import '../photos/homography.dart';
import 'layout_check.dart';

/// How far a readable boundary may sit from its scaled expected
/// position, in face radii, for the pairs to count as agreeing on
/// one scale.
///
/// Tuned on the 2026-12-21 field set: the uniform-scale mismatches
/// (rim locks 15-20% off) fit with residuals ≤ 0.013, while the
/// inner-ring locks and progressive (perspective-shaped)
/// displacements land at 0.029 and beyond — the threshold sits in
/// that gap, at roughly the boundary reading's own 0.025 grid
/// quantization (±0.0125 per midpoint). It must stay well inside
/// the check's 0.075 boundary tolerance: a correction the re-check
/// would immediately reject is wasted work, not safety.
const double kRefineMaxResidual = 0.02;

/// Fewest readable boundary pairs a fit needs. One pair cannot
/// disagree with itself, so it can demonstrate no scale consensus —
/// and the field's single-pair non-pass readings (a lone boundary
/// sitting at its expected position, or a scenery lock's stray
/// color) are exactly the measurements a scale guess would corrupt.
const int kRefineMinPairs = 2;

/// Attempts a correction of [homography] from the layout check's
/// measured boundary positions: fit the transform that moves the
/// measured boundaries onto the expected ones, compose it with the
/// original calibration, and let the caller re-rectify + re-verify.
///
/// Returns the refined homography (scale ∘ [homography]) when at
/// least [kRefineMinPairs] readable boundary pairs agree on one
/// uniform radial scale within [kRefineMaxResidual]; null when they
/// do not — too few pairs, or progressive displacement (see the
/// library docs' extension point). The result is a correction
/// proposal only: keeping it is the re-verifying caller's decision.
Homography? refineFromBoundaries(
  Homography homography,
  LayoutCheckResult measurement, {
  double maxResidual = kRefineMaxResidual,
  int minPairs = kRefineMinPairs,
}) {
  final pairs = [
    for (final boundary in measurement.expected)
      if (measurement.measured.containsKey(boundary.color))
        (
          expected: boundary.at,
          measured: measurement.measured[boundary.color]!,
        ),
  ];
  if (pairs.length < minPairs) return null;

  // Least-squares s through the origin (expected = s × measured):
  // minimizes Σ (expected − s·measured)², the radial-scale analog of
  // the homography factories' normal equations.
  var numerator = 0.0;
  var denominator = 0.0;
  for (final (:expected, :measured) in pairs) {
    numerator += expected * measured;
    denominator += measured * measured;
  }
  final s = numerator / denominator;

  // The fit's residual, in face radii (the measurement's own units).
  // The epsilon guards the exact-threshold case against binary
  // floating point, as the check's boundary rule does.
  for (final (:expected, :measured) in pairs) {
    if ((expected - s * measured).abs() > maxResidual + 1e-9) {
      return null;
    }
  }

  // Scale about the face origin, composed after the calibration —
  // see the library docs for the worked direction.
  return Homography.fromMatrix([s, 0, 0, 0, s, 0, 0, 0, 1]).compose(homography);
}
