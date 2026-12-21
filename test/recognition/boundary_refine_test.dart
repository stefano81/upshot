/// #66's boundary refinement: the measure → correct → re-verify
/// loop's correction step. These tests pin the fit's contract — a
/// known scale error is recovered end-to-end (rectify through a
/// deliberately wrong rim, measure, correct, re-check passes), the
/// composition direction against `rectifyToFace`'s contract, and the
/// null conditions (progressive displacement, too few pairs) with
/// the field set's real signatures.
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;

import 'package:upshot/domain/rounds.dart';
import 'package:upshot/photos/homography.dart';
import 'package:upshot/photos/rectify.dart';
import 'package:upshot/recognition/boundary_refine.dart';
import 'package:upshot/recognition/layout_check.dart';

import 'synthetic_face.dart';

/// The calibration a rim-circle lock produces: the photo circle
/// (cx, cy, r) mapped to the face's rim square, taps in the manual
/// calibration's order (top, right, bottom, left).
Homography _circleHomography(double cx, double cy, double r) =>
    Homography.fromPointPairs([
      HomographyPointPair(photoX: cx, photoY: cy - r, faceX: 0, faceY: -1),
      HomographyPointPair(photoX: cx + r, photoY: cy, faceX: 1, faceY: 0),
      HomographyPointPair(photoX: cx, photoY: cy + r, faceX: 0, faceY: 1),
      HomographyPointPair(photoX: cx - r, photoY: cy, faceX: -1, faceY: 0),
    ]);

/// A hand-built measurement — the fitter's input contract, for the
/// null-condition tests.
LayoutCheckResult _measurement(Map<String, double> measured) =>
    LayoutCheckResult(
      verdict: LayoutVerdict.mismatch,
      reason: 'synthetic',
      expected: expectedBoundaries(face40Single),
      measured: measured,
      unclassifiableShare: 0,
      bandMatchRate: 0,
    );

void main() {
  // The photo every rectifying test warps: a painted 40 cm face,
  // boss-padded, true rim the circle (200, 200, r=100) — the geometry
  // paintedFacePhotoBytes paints.
  final photo = img.decodeImage(
    paintedFacePhotoBytes(face40Single, rimPx: 100, canvasPx: 400),
  )!;
  final trueCalibration = _circleHomography(200, 200, 100);

  group('the scale fit recovers a known scale error', () {
    test('mismatch → correction → re-check passes', () {
      // A rim 15% too large: the calibration maps a circle 15%
      // beyond the true rim to the canvas edge, so every zone lands
      // at 1/1.15 ≈ 0.87 of its expected fraction — the displaced
      // boundary the check exists to catch.
      final wrong = _circleHomography(200, 200, 115);
      final rectified = rectifyToFace(photo, wrong, resolution: 512);
      final measured = checkLayout(rectified, face40Single);
      expect(measured.verdict, LayoutVerdict.mismatch, reason: measured.reason);
      // Displacement, not some other wrongness.
      expect(measured.reason, contains('want'));

      final refined = refineFromBoundaries(wrong, measured);
      expect(refined, isNotNull, reason: measured.reason);

      final rechecked = checkLayout(
        rectifyToFace(photo, refined!, resolution: 512),
        face40Single,
      );
      expect(
        rechecked.verdict,
        LayoutVerdict.pass,
        reason: '${measured.reason} → ${rechecked.reason}',
      );
    });

    test('the corrected rectification puts zones at expected fractions', () {
      final wrong = _circleHomography(200, 200, 115);
      final measured = checkLayout(
        rectifyToFace(photo, wrong, resolution: 512),
        face40Single,
      );
      final rechecked = checkLayout(
        rectifyToFace(
          photo,
          refineFromBoundaries(wrong, measured)!,
          resolution: 512,
        ),
        face40Single,
      );
      // The zone fractions the issue's round-trip bar names: through
      // the corrected homography, each boundary sits where the face
      // type prints it.
      expect(rechecked.measured['R'], closeTo(0.20, 0.05));
      expect(rechecked.measured['B'], closeTo(0.40, 0.05));
      expect(rechecked.measured['K'], closeTo(0.60, 0.05));
      expect(rechecked.measured['W'], closeTo(0.80, 0.05));
    });
  });

  group('the composition direction', () {
    test('scale ∘ wrong rim = the true rim calibration', () {
      // Composing on the face side (S after H) must recover the true
      // calibration: rectifying through the refined homography then
      // samples exactly where the true one would. The wrong
      // direction (H after S) scales photo coordinates and lands
      // far away — this test tells them apart.
      final wrong = _circleHomography(200, 200, 115);
      final measured = checkLayout(
        rectifyToFace(photo, wrong, resolution: 512),
        face40Single,
      );
      final refined = refineFromBoundaries(wrong, measured)!;
      for (final (px, py) in [
        (50.0, 50.0),
        (200.0, 40.0),
        (350.0, 210.0),
        (120.0, 330.0),
        (200.0, 200.0),
      ]) {
        final (fx, fy) = refined.apply(px, py);
        final (tx, ty) = trueCalibration.apply(px, py);
        expect((fx - tx).abs(), lessThan(0.05), reason: 'at ($px, $py)');
        expect((fy - ty).abs(), lessThan(0.05), reason: 'at ($px, $py)');
      }
    });

    test('the correction is a pure radial scale in face space', () {
      final refined = refineFromBoundaries(
        Homography.identity(),
        _measurement(const {'R': 0.23, 'B': 0.48, 'K': 0.73}),
      )!;
      // Composed with the identity, the result IS the scale: every
      // face-space point moves to s × itself.
      final s = refined.matrix[0];
      expect(refined.matrix[4], closeTo(s, 1e-9));
      expect(refined.matrix[8], closeTo(1, 1e-9));
      expect([
        for (final i in [1, 2, 3, 5, 6, 7]) refined.matrix[i],
      ], everyElement(closeTo(0, 1e-9)));
      // The field signature of a rim ~20% small (PXL_20261220_153624862):
      // boundaries at 0.23/0.48/0.73 against 0.20/0.40/0.60.
      expect(s, closeTo(0.828, 0.005));
    });
  });

  group('null conditions', () {
    test('progressive displacement returns null (inner-ring signature)', () {
      // PXL_20261220_153706473's reading: boundaries at 0.45/0.75
      // against 0.20/0.40 — no single scale moves both onto their
      // expected positions.
      expect(
        refineFromBoundaries(
          Homography.identity(),
          _measurement(const {'R': 0.45, 'B': 0.75}),
        ),
        isNull,
      );
    });

    test('progressive displacement returns null (perspective signature)', () {
      // p-81140-244746835's reading: 0.18/0.38/0.58/0.70 against
      // 0.20/0.40/0.60/0.80 — the outer boundary disproportionately
      // late, the ellipse error's shape.
      expect(
        refineFromBoundaries(
          Homography.identity(),
          _measurement(const {'R': 0.18, 'B': 0.38, 'K': 0.58, 'W': 0.70}),
        ),
        isNull,
      );
    });

    test('a single readable pair returns null', () {
      // One boundary cannot demonstrate a scale consensus — the
      // scenery locks' stray readings and the lone on-target boundary
      // both land here.
      expect(
        refineFromBoundaries(
          Homography.identity(),
          _measurement(const {'R': 0.23}),
        ),
        isNull,
      );
    });

    test('no readable pairs returns null', () {
      expect(
        refineFromBoundaries(Homography.identity(), _measurement(const {})),
        isNull,
      );
    });
  });
}
