import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:opencv_dart/opencv_dart.dart' as cv;

import 'package:upshot/domain/rounds.dart';
import 'package:upshot/photos/rectify.dart';
import 'package:upshot/recognition/ring_homography.dart';

import 'synthetic_face.dart';

/// An image-package RGB copy of a 3-channel Mat (warpAffine output).
img.Image _matToImage(cv.Mat mat) {
  final image = img.Image(width: mat.cols, height: mat.rows, numChannels: 3);
  for (var y = 0; y < mat.rows; y++) {
    for (var x = 0; x < mat.cols; x++) {
      image.setPixelRgba(
        x,
        y,
        mat.atNum(y, x * 3).round(),
        mat.atNum(y, x * 3 + 1).round(),
        mat.atNum(y, x * 3 + 2).round(),
        255,
      );
    }
  }
  return image;
}

/// Pads a painted face with boss margin, as a real photo has: a face
/// exactly inscribed in the frame loses its rim edge at the image
/// border (see the estimator docs).
img.Image _withBossMargin(img.Image face, int margin) {
  final padded = img.Image(
    width: face.width + 2 * margin,
    height: face.height + 2 * margin,
    numChannels: 3,
  );
  img.fillRect(
    padded,
    x1: 0,
    y1: 0,
    x2: padded.width - 1,
    y2: padded.height - 1,
    color: img.ColorRgb8(112, 102, 92),
  );
  img.compositeImage(padded, face, dstX: margin, dstY: margin);
  return padded;
}

/// Erases an angular wedge of the outer zones into boss tan — the
/// partial-rim failure mode (issue #32). Full white-zone depth, so
/// the rim edge is truly gone in the sector.
img.Image _eraseRimWedge(img.Image face, double fromDeg, double toDeg) {
  final c = (face.width - 1) / 2;
  final r = (face.width - 1) / 2;
  final out = face.clone();
  for (var y = 0; y < out.height; y++) {
    for (var x = 0; x < out.width; x++) {
      final dx = x - c;
      final dy = y - c;
      final dist = math.sqrt(dx * dx + dy * dy);
      if (dist < 0.8 * r || dist > r + 6) continue;
      final angle = math.atan2(dy, dx) * 180 / math.pi;
      final rel = ((angle - fromDeg) % 360 + 360) % 360;
      if (rel <= toDeg - fromDeg) {
        out.setPixelRgba(x, y, 112, 102, 92, 255);
      }
    }
  }
  return out;
}

void main() {
  // The estimator needs the OpenCV native library.
  final skip = cv.openCvVersion().startsWith('4.')
      ? false
      : 'opencv_dart native library unavailable';

  test('a flat shot calibrates to the painted face', () {
    // paintFace puts the rim at radius (resolution − 1) / 2 around
    // its center; the boss margin keeps the rim inside the frame.
    const resolution = 400;
    const margin = 40;
    final photo = _withBossMargin(
      paintFace(face40Single, resolution: resolution),
      margin,
    );
    final homography = const RingHomographyEstimator().estimate(photo);
    expect(homography, isNotNull);

    final center = margin + (resolution - 1) / 2;
    final rimRadius = (resolution - 1) / 2;
    final (x, y) = homography!.apply(center, center);
    expect(x, closeTo(0, 0.03));
    expect(y, closeTo(0, 0.03));
    // The rim maps to face radius 1 — up to the face's rotational
    // symmetry, which scoring does not see (concentric rings).
    final (edgeX, edgeY) = homography.apply(center + rimRadius, center);
    expect(math.sqrt(edgeX * edgeX + edgeY * edgeY), closeTo(1, 0.03));
  }, skip: skip);

  test('a tilted shot un-tilts', () {
    const resolution = 400;
    const margin = 40;
    final flat = _withBossMargin(
      paintFace(face40Single, resolution: resolution),
      margin,
    );

    // A known affine tilt around the photo center:
    // photo = T(20, −10) · R(6°) · diag(1.1, 0.85) · face.
    final center = margin + (resolution - 1) / 2;
    final radians = 6 * math.pi / 180;
    final m11 = 1.1 * math.cos(radians);
    final m12 = -0.85 * math.sin(radians);
    final m21 = 1.1 * math.sin(radians);
    final m22 = 0.85 * math.cos(radians);
    final tx = 20 + center - (m11 * center + m12 * center);
    final ty = -10 + center - (m21 * center + m22 * center);
    final tilted = cv.warpAffine(
      cv.Mat.fromList(flat.height, flat.width, cv.MatType.CV_8UC3, [
        for (final p in flat) ...[p.r, p.g, p.b],
      ]),
      cv.Mat.fromList(2, 3, cv.MatType.CV_64FC1, [m11, m12, tx, m21, m22, ty]),
      (flat.width, flat.height),
    );

    final homography = const RingHomographyEstimator().estimate(
      _matToImage(tilted),
    );
    expect(homography, isNotNull);

    // The estimate must undo the tilt: a face point, tilted then
    // mapped back, stays at its radial distance (the estimate's
    // axis-to-cardinal assignment may rotate the face, which the
    // radially symmetric scoring cannot see).
    (double, double) tilt(double x, double y) =>
        (m11 * x + m12 * y + tx, m21 * x + m22 * y + ty);
    final rimRadius = (resolution - 1) / 2;
    for (final (fx, fy) in [(0.0, 0.0), (0.5, 0.0), (0.0, -0.5), (0.4, 0.3)]) {
      final px = center + fx * rimRadius;
      final py = center + fy * rimRadius;
      final (sx, sy) = tilt(px, py);
      final (ux, uy) = homography!.apply(sx, sy);
      expect(
        math.sqrt(ux * ux + uy * uy),
        closeTo(math.sqrt(fx * fx + fy * fy), 0.03),
      );
    }
  }, skip: skip);

  test('a partial rim mis-scales silently — the #32 motivation', () {
    // A 90° wedge of the outer zones erased: the largest closed
    // contour is now the 0.8-radius zone boundary, which passes
    // every plausibility gate — the estimator returns a confidently
    // wrong ~1.25-scale calibration instead of null. This is the
    // failure mode the gradient-voting estimator
    // (gradient_voting.dart, issue #32) exists to catch; its
    // recovery of the true rim on this same photo is asserted in
    // gradient_voting_test.dart.
    const resolution = 400;
    const margin = 40;
    final face = _eraseRimWedge(
      paintFace(face40Single, resolution: resolution),
      -45,
      45,
    );
    final photo = _withBossMargin(face, margin);
    final homography = const RingHomographyEstimator().estimate(photo);
    expect(homography, isNotNull);
    final center = margin + (resolution - 1) / 2;
    final rimRadius = (resolution - 1) / 2;
    final (edgeX, edgeY) = homography!.apply(center + rimRadius, center);
    expect(math.sqrt(edgeX * edgeX + edgeY * edgeY), closeTo(1.25, 0.06));
  }, skip: skip);

  test('a photo without a rim yields null', () {
    final blank = img.Image(width: 400, height: 400, numChannels: 3);
    img.fillRect(
      blank,
      x1: 0,
      y1: 0,
      x2: 399,
      y2: 399,
      color: img.ColorRgb8(112, 102, 92),
    );
    expect(const RingHomographyEstimator().estimate(blank), isNull);
  }, skip: skip);

  test('the estimate composes with rectification', () {
    // End-to-end geometry: rectifying a flat painted face through the
    // estimate must place the rim back at radius 1 — i.e. the
    // rectified image is the face again.
    const resolution = 400;
    final photo = _withBossMargin(
      paintFace(face40Single, resolution: resolution),
      40,
    );
    final homography = const RingHomographyEstimator().estimate(photo)!;
    final rectified = rectifyToFace(photo, homography, resolution: 200);
    // The rectified center pixel is the face center: gold.
    final center = (rectified.width - 1) ~/ 2;
    final p = rectified.getPixel(center, center);
    expect(p.r, greaterThan(180));
    expect(p.b, lessThan(120));
  }, skip: skip);
}
