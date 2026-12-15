import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;

import 'package:archery_scorer/photos/homography.dart';
import 'package:archery_scorer/photos/rectify.dart';

/// Builds the photo→face homography the rectifier consumes from a
/// face→photo scene mapping (the direction a tilt defines), via the
/// same four cardinal correspondences the calibration UI taps.
Homography _homographyFromTilt(
  (double, double) Function(double u, double v) tilt,
) => Homography.fromPointPairs([
  for (final (u, v) in [(0.0, -1.0), (1.0, 0.0), (0.0, 1.0), (-1.0, 0.0)])
    HomographyPointPair(
      photoX: tilt(u, v).$1,
      photoY: tilt(u, v).$2,
      faceX: u,
      faceY: v,
    ),
]);

/// Face coordinates → output pixels, per the rectifier's contract.
int _px(double u, int resolution) => ((u + 1) / 2 * (resolution - 1)).round();

void main() {
  test('a flat scene rectifies the face square onto itself', () {
    // 200×200 photo, face radius 100 px centered: photo pixels already
    // are face pixels.
    final photo = img.Image(width: 200, height: 200);
    img.fillRect(
      photo,
      x1: 0,
      y1: 0,
      x2: 199,
      y2: 199,
      color: img.ColorRgb8(255, 255, 255),
    );
    // Red marker at face (0.5, 0) = photo (150, 100).
    img.fillRect(
      photo,
      x1: 148,
      y1: 98,
      x2: 152,
      y2: 102,
      color: img.ColorRgb8(255, 0, 0),
    );

    final homography = _homographyFromTilt(
      (u, v) => (100 + 100 * u, 100 + 100 * v),
    );
    const resolution = 201;
    final rectified = rectifyToFace(photo, homography, resolution: resolution);

    final marker = rectified.getPixel(_px(0.5, resolution), _px(0, resolution));
    expect(marker.r, greaterThan(200));
    expect(marker.g, lessThan(50));
    expect(marker.b, lessThan(50));

    // Away from the marker the face stays white (and opaque).
    final paper = rectified.getPixel(
      _px(-0.4, resolution),
      _px(-0.4, resolution),
    );
    expect(paper.r, greaterThan(200));
    expect(paper.a, 255);
  });

  test('a perspective tilt un-warps markers to their face positions', () {
    (double, double) tilt(double u, double v) {
      final w = 1 + 0.05 * u;
      return (100 + 100 * (u + 0.15 * v) / w, 100 + 100 * (v - 0.1 * u) / w);
    }

    final photo = img.Image(width: 200, height: 200);
    img.fillRect(
      photo,
      x1: 0,
      y1: 0,
      x2: 199,
      y2: 199,
      color: img.ColorRgb8(255, 255, 255),
    );
    // Red marker at the tilt's image of face (0.3, -0.2) ≈ (126.6, 77.3).
    final (mx, my) = tilt(0.3, -0.2);
    img.fillRect(
      photo,
      x1: mx.round() - 4,
      y1: my.round() - 4,
      x2: mx.round() + 4,
      y2: my.round() + 4,
      color: img.ColorRgb8(255, 0, 0),
    );

    const resolution = 201;
    final rectified = rectifyToFace(
      photo,
      _homographyFromTilt(tilt),
      resolution: resolution,
    );

    // The marker must land at the output pixel for face (0.3, -0.2).
    final marker = rectified.getPixel(
      _px(0.3, resolution),
      _px(-0.2, resolution),
    );
    expect(marker.r, greaterThan(200));
    expect(marker.g, lessThan(50));
    // ...and the scene's white stays white elsewhere.
    final paper = rectified.getPixel(
      _px(-0.4, resolution),
      _px(-0.4, resolution),
    );
    expect(paper.r, greaterThan(200));
  });

  test('face regions outside the photo extend the edge pixels', () {
    // The face pokes out of the photo on the right: its center sits
    // at photo (60, 100) with radius 145, so u = 1 maps to x = 205,
    // past the 200-pixel-wide photo.
    final photo = img.Image(width: 200, height: 200);
    img.fillRect(
      photo,
      x1: 0,
      y1: 0,
      x2: 199,
      y2: 199,
      color: img.ColorRgb8(255, 255, 255),
    );

    final homography = _homographyFromTilt(
      (u, v) => (60 + 145 * u, 100 + 100 * v),
    );
    const resolution = 201;
    final rectified = rectifyToFace(photo, homography, resolution: resolution);

    // Face (1, 0) samples past the photo edge: the edge pixel is
    // replicated — opaque white paper, no synthetic black boundary
    // for the detectors to trip over.
    final extended = rectified.getPixel(_px(1, resolution), _px(0, resolution));
    expect(extended.a, 255);
    expect(extended.r, greaterThan(200));
    // The face center (photo 60, 100) is well inside: same paper.
    final paper = rectified.getPixel(_px(0, resolution), _px(0, resolution));
    expect(paper.a, 255);
    expect(paper.r, greaterThan(200));
  });
}
