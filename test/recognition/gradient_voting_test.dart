import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;

import 'package:upshot/domain/rounds.dart';
import 'package:upshot/photos/rectify.dart';
import 'package:upshot/recognition/gradient_voting.dart';

import 'synthetic_face.dart';

/// Pads a painted face with boss margin, as a real photo has (same
/// helper shape as ring_homography_test.dart, kept local because
/// that copy is private).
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

/// Pure-Dart affine warp (the inverse mapping out = src(M⁻¹·(x, y))),
/// so the tilt tests need no OpenCV native library — unlike
/// ring_homography_test.dart's cv.warpAffine, these run everywhere.
img.Image _warpAffine(
  img.Image src,
  double m11,
  double m12,
  double tx,
  double m21,
  double m22,
  double ty,
) {
  final det = m11 * m22 - m12 * m21;
  final out = img.Image(width: src.width, height: src.height, numChannels: 3);
  for (var y = 0; y < src.height; y++) {
    for (var x = 0; x < src.width; x++) {
      final rx = x - tx;
      final ry = y - ty;
      final u = (m22 * rx - m12 * ry) / det;
      final v = (-m21 * rx + m11 * ry) / det;
      if (u < 0 || v < 0 || u > src.width - 1 || v > src.height - 1) {
        out.setPixelRgba(x, y, 112, 102, 92, 255);
      } else {
        final p = src.getPixel(u.round(), v.round());
        out.setPixelRgba(
          x,
          y,
          p.r.round(),
          p.g.round(),
          p.b.round(),
          255,
        );
      }
    }
  }
  return out;
}

/// Erases an angular wedge of the outer zones into boss tan — the
/// partial-rim failure mode #32 exists for. The wedge must reach
/// through the white zone's full depth (0.8 of the rim radius):
/// a shallower cut only dents the rim contour, which the contour
/// estimator still fits; at full depth the rim edge is gone in the
/// sector and the largest closed contour becomes an inner zone
/// boundary instead.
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

/// Scales every channel by [factor] — the dim-photo failure mode:
/// gradients weaken in absolute terms, which rank selection ignores.
img.Image _dim(img.Image src, double factor) {
  final out = img.Image(width: src.width, height: src.height, numChannels: 3);
  for (final p in src) {
    out.setPixelRgba(
      p.x,
      p.y,
      (p.r * factor).round(),
      (p.g * factor).round(),
      (p.b * factor).round(),
      255,
    );
  }
  return out;
}

void main() {
  // These tests are pure Dart on purpose: the voting estimator has
  // no native dependency, so unlike ring_homography_test.dart they
  // run without the OpenCV native library (CI included).
  const estimator = GradientVotingEstimator();

  test('a flat shot calibrates to the painted face', () {
    const resolution = 400;
    const margin = 40;
    final photo = _withBossMargin(
      paintFace(face40Single, resolution: resolution),
      margin,
    );
    final result = estimator.estimateDetailed(photo);
    expect(result.rejection, isNull, reason: result.rejection);
    expect(result.homography, isNotNull);

    final center = margin + (resolution - 1) / 2;
    final rimRadius = (resolution - 1) / 2;
    final (x, y) = result.homography!.apply(center, center);
    expect(x, closeTo(0, 0.05));
    expect(y, closeTo(0, 0.05));
    final (edgeX, edgeY) = result.homography!.apply(
      center + rimRadius,
      center,
    );
    expect(math.sqrt(edgeX * edgeX + edgeY * edgeY), closeTo(1, 0.05));
  });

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
    final tilted = _warpAffine(flat, m11, m12, tx, m21, m22, ty);

    final result = estimator.estimateDetailed(tilted);
    expect(result.rejection, isNull, reason: result.rejection);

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
      final (ux, uy) = result.homography!.apply(sx, sy);
      expect(
        math.sqrt(ux * ux + uy * uy),
        closeTo(math.sqrt(fx * fx + fy * fy), 0.05),
      );
    }
  });

  test('a partial rim still calibrates — the #32 failure mode', () {
    // A 90° wedge of the outer zones erased into the boss: the rim
    // contour is gone in the sector, so the contour estimator locks
    // onto an inner zone boundary — a silently wrong ~1.25-scale
    // calibration, not a null (asserted in
    // ring_homography_test.dart). The voting estimator must recover
    // the true rim.
    const resolution = 400;
    const margin = 40;
    final face = _eraseRimWedge(
      paintFace(face40Single, resolution: resolution),
      -45,
      45,
    );
    final photo = _withBossMargin(face, margin);

    final result = estimator.estimateDetailed(photo);
    expect(result.rejection, isNull, reason: result.rejection);

    final center = margin + (resolution - 1) / 2;
    final rimRadius = (resolution - 1) / 2;
    final (x, y) = result.homography!.apply(center, center);
    expect(x, closeTo(0, 0.05));
    expect(y, closeTo(0, 0.05));
    // The true rim maps to face radius 1 — an estimator that slid
    // onto the 0.9 boundary would map it to ~0.9.
    final (edgeX, edgeY) = result.homography!.apply(
      center + rimRadius,
      center,
    );
    expect(math.sqrt(edgeX * edgeX + edgeY * edgeY), closeTo(1, 0.05));
    // The arc gate did its job on a 270° arc: coverage reported,
    // but comfortably above the floor.
    expect(result.arcFraction!, greaterThanOrEqualTo(0.5));
  });

  test('a dim photo still calibrates — rank selection', () {
    const resolution = 400;
    const margin = 40;
    final photo = _dim(
      _withBossMargin(paintFace(face40Single, resolution: resolution), margin),
      0.3,
    );
    final result = estimator.estimateDetailed(photo);
    expect(result.rejection, isNull, reason: result.rejection);

    final center = margin + (resolution - 1) / 2;
    final (x, y) = result.homography!.apply(center, center);
    expect(x, closeTo(0, 0.05));
    expect(y, closeTo(0, 0.05));
  });

  test('a photo without a rim yields null, with the reason', () {
    final blank = img.Image(width: 400, height: 400, numChannels: 3);
    img.fillRect(
      blank,
      x1: 0,
      y1: 0,
      x2: 399,
      y2: 399,
      color: img.ColorRgb8(112, 102, 92),
    );
    final result = estimator.estimateDetailed(blank);
    expect(result.homography, isNull);
    expect(result.rejection, isNotNull);
  });

  test('the estimate composes with rectification', () {
    // End-to-end geometry: rectifying a flat painted face through
    // the estimate must place the rim back at radius 1 — i.e. the
    // rectified image is the face again.
    const resolution = 400;
    final photo = _withBossMargin(
      paintFace(face40Single, resolution: resolution),
      40,
    );
    final homography = estimator.estimate(photo);
    expect(homography, isNotNull);
    final rectified = rectifyToFace(photo, homography!, resolution: 200);
    // The rectified center pixel is the face center: gold.
    final center = (rectified.width - 1) ~/ 2;
    final p = rectified.getPixel(center, center);
    expect(p.r, greaterThan(180));
    expect(p.b, lessThan(120));
  });
}
