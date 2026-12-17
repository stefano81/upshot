import 'package:flutter_test/flutter_test.dart';

import 'package:archery_scorer/photos/homography.dart';

void main() {
  group('Homography.fromPointPairs', () {
    test('recovers an affine transform (scale + translate)', () {
      // Face coordinates are photo coordinates shifted and scaled:
      // u = (x - 320) / 200, v = (y - 240) / 200.
      (double, double) faceOf(double x, double y) =>
          ((x - 320) / 200, (y - 240) / 200);

      final pairs = [
        for (final (x, y) in [(120, 40), (520, 40), (520, 440), (120, 440)])
          HomographyPointPair(
            photoX: x.toDouble(),
            photoY: y.toDouble(),
            faceX: faceOf(x.toDouble(), y.toDouble()).$1,
            faceY: faceOf(x.toDouble(), y.toDouble()).$2,
          ),
      ];

      final homography = Homography.fromPointPairs(pairs);
      final (u, v) = homography.apply(320, 240);
      expect(u, closeTo(0, 1e-9));
      expect(v, closeTo(0, 1e-9));
      final (u2, v2) = homography.apply(520, 240);
      expect(u2, closeTo(1, 1e-9));
      expect(v2, closeTo(0, 1e-9));
    });

    test('recovers a genuine perspective warp', () {
      // Ground truth: a projective transform with non-trivial bottom
      // row. Verified by construction: estimate from pairs generated
      // through it, then check it reproduces other points.
      (double, double) warp(double x, double y) {
        final w = 0.0005 * x + 0.0003 * y + 1;
        return ((x + 0.2 * y) / w, (0.1 * x + y) / w);
      }

      final pairs = [
        for (final (x, y) in [
          (100.0, 100.0),
          (500.0, 120.0),
          (480.0, 420.0),
          (120.0, 400.0),
        ])
          HomographyPointPair(
            photoX: x,
            photoY: y,
            faceX: warp(x, y).$1,
            faceY: warp(x, y).$2,
          ),
      ];

      final homography = Homography.fromPointPairs(pairs);
      // A point that was not part of the calibration.
      final (u, v) = homography.apply(300, 260);
      final expected = warp(300, 260);
      expect(u, closeTo(expected.$1, 1e-6));
      expect(v, closeTo(expected.$2, 1e-6));
    });

    test('inverse maps face space back to photo space', () {
      (double, double) warp(double x, double y) {
        final w = 0.0004 * x + 0.0002 * y + 1;
        return ((x - 300) / w, (y - 300) / w);
      }

      final pairs = [
        for (final (x, y) in [
          (100.0, 100.0),
          (500.0, 100.0),
          (500.0, 500.0),
          (100.0, 500.0),
        ])
          HomographyPointPair(
            photoX: x,
            photoY: y,
            faceX: warp(x, y).$1,
            faceY: warp(x, y).$2,
          ),
      ];

      final homography = Homography.fromPointPairs(pairs);
      final roundTrip = homography.inverse.apply(
        homography.apply(250, 310).$1,
        homography.apply(250, 310).$2,
      );
      expect(roundTrip.$1, closeTo(250, 1e-6));
      expect(roundTrip.$2, closeTo(310, 1e-6));
    });

    test('identity leaves points unchanged', () {
      final identity = Homography.identity();
      final (u, v) = identity.apply(123.5, -7.25);
      expect(u, 123.5);
      expect(v, -7.25);
    });

    test('degenerate configurations are rejected', () {
      // Three collinear calibration points make the system singular.
      expect(
        () => Homography.fromPointPairs([
          for (final (x, y) in [
            (100.0, 100.0),
            (200.0, 100.0),
            (300.0, 100.0),
            (200.0, 400.0),
          ])
            HomographyPointPair(photoX: x, photoY: y, faceX: x, faceY: y),
        ]),
        throwsArgumentError,
      );
    });

    test('exactly four pairs are required', () {
      expect(
        () => Homography.fromPointPairs([
          HomographyPointPair(photoX: 0, photoY: 0, faceX: 0, faceY: 0),
        ]),
        throwsArgumentError,
      );
    });

    test('matrix round-trips through fromMatrix', () {
      // The run record serializes the transform as [matrix]; the
      // rebuild must map identically.
      final homography = Homography.fromPointPairs([
        for (final (x, y, u, v) in [
          (100.0, 20.0, 0.0, -1.0),
          (300.0, 150.0, 1.0, 0.0),
          (100.0, 280.0, 0.0, 1.0),
          (-40.0, 150.0, -1.0, 0.0),
        ])
          HomographyPointPair(photoX: x, photoY: y, faceX: u, faceY: v),
      ]);
      final rebuilt = Homography.fromMatrix(homography.matrix);
      expect(rebuilt.apply(100, 20), homography.apply(100, 20));
      expect(rebuilt.apply(250, 130), homography.apply(250, 130));
      expect(
        () => Homography.fromMatrix([1, 0, 0, 0, 1, 0, 0, 0]),
        throwsArgumentError,
      );
    });
  });
}
