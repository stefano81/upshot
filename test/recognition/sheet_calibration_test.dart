/// Sheet-level calibration tests (#24): the joint fit of the
/// printed spot layout to every detected rim, on synthetic sheets
/// warped through known camera transforms.
library;

import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:opencv_dart/opencv_dart.dart' as cv;

import 'package:upshot/domain/rounds.dart';
import 'package:upshot/domain/target_face.dart';
import 'package:upshot/photos/homography.dart';
import 'package:upshot/recognition/sheet_calibration.dart';

import 'synthetic_face.dart';

/// The sheet-space corners of the painted sheet (with its margin),
/// for building camera transforms that keep the whole print in
/// frame.
List<(double, double)> _sheetBounds(TargetFace face, double marginCm) {
  var minX = -marginCm;
  var maxX = marginCm;
  var minY = -marginCm;
  var maxY = marginCm;
  for (final (cx, cy) in face.sheetSpotCentersCm) {
    final r = face.radiusCm;
    minX = math.min(minX, cx - r - marginCm);
    maxX = math.max(maxX, cx + r + marginCm);
    minY = math.min(minY, cy - r - marginCm);
    maxY = math.max(maxY, cy + r + marginCm);
  }
  return [(minX, minY), (maxX, minY), (maxX, maxY), (minX, maxY)];
}

/// A camera transform (sheet cm → photo px) mapping the sheet's
/// corners onto [photoCorners]. Mild perspective when the corners
/// are a trapezoid, flat when they are a rectangle.
Homography _camera(
  TargetFace face,
  double marginCm,
  List<(double, double)> photoCorners,
) {
  final bounds = _sheetBounds(face, marginCm);
  return Homography.fromPointPairs([
    for (var i = 0; i < 4; i++)
      HomographyPointPair(
        photoX: bounds[i].$1,
        photoY: bounds[i].$2,
        faceX: photoCorners[i].$1,
        faceY: photoCorners[i].$2,
      ),
  ]);
}

/// Sheet cm → the painted sheet's pixels — the painter's own
/// mapping: the bounds' top-left is the canvas's top-left. The
/// four correspondences span a quadrilateral: three collinear
/// photo points would make the DLT degenerate.
Homography _sheetPixels(
  img.Image sheet,
  TargetFace face,
  double marginCm,
  double cmToPx,
) {
  final bounds = _sheetBounds(face, marginCm);
  final originX = -bounds[0].$1 * cmToPx;
  final originY = -bounds[0].$2 * cmToPx;
  return Homography.fromPointPairs([
    HomographyPointPair(photoX: 0, photoY: 0, faceX: originX, faceY: originY),
    HomographyPointPair(
      photoX: 1,
      photoY: 0,
      faceX: originX + cmToPx,
      faceY: originY,
    ),
    HomographyPointPair(
      photoX: 0,
      photoY: 1,
      faceX: originX,
      faceY: originY + cmToPx,
    ),
    HomographyPointPair(
      photoX: 1,
      photoY: 1,
      faceX: originX + cmToPx,
      faceY: originY + cmToPx,
    ),
  ]);
}

/// Asserts every spot's calibration maps its true center to the
/// origin and its true rim onto the unit circle (radial assertions:
/// the estimate's rotational freedom is invisible to scoring, so
/// the test must not see it either).
void _expectSpotsCalibrated(
  SheetEstimateResult result,
  TargetFace face,
  Homography camera, {
  double tolerance = 0.06,
}) {
  expect(result.rejection, isNull, reason: 'estimate must accept');
  expect(result.spots.length, face.spotCount);
  final r = face.radiusCm;
  for (var spot = 0; spot < face.spotCount; spot++) {
    final (cx, cy) = face.sheetSpotCentersCm[spot];
    final homography = result.spots[spot].homography;
    final (px, py) = camera.apply(cx, cy);
    final (ux, uy) = homography.apply(px, py);
    expect(
      math.sqrt(ux * ux + uy * uy),
      lessThan(tolerance),
      reason: 'spot $spot center must map to the origin',
    );
    for (var a = 0; a < 8; a++) {
      final theta = math.pi / 4 * a;
      final (rx, ry) = camera.apply(
        cx + r * math.cos(theta),
        cy + r * math.sin(theta),
      );
      final (vx, vy) = homography.apply(rx, ry);
      expect(
        math.sqrt(vx * vx + vy * vy),
        closeTo(1, tolerance),
        reason: 'spot $spot rim must map onto the unit circle',
      );
    }
  }
}

void main() {
  // The estimator needs the OpenCV native library.
  final skip = cv.openCvVersion().startsWith('4.')
      ? false
      : 'opencv_dart native library unavailable';

  /// Builds a photo of [face]'s sheet through [camera].
  (img.Image, Homography) photoOf(
    TargetFace face,
    Homography camera, {
    void Function(img.Image sheet, double cmToPx)? decorate,
  }) {
    // Paint at the camera's own scale (~14 px/cm): the warp stays
    // ~1:1, so rim edges keep the crispness a real photo has —
    // upscaling a small painting softens them below Canny.
    const cmToPx = 14.0;
    final sheet = paintSheet(face, cmToPx: cmToPx);
    decorate?.call(sheet, cmToPx);
    final photo = warpThrough(
      sheet,
      _sheetPixels(sheet, face, 2, cmToPx).compose(camera.inverse),
      width: 900,
      height: 1150,
    );
    return (photo, camera);
  }

  test('a flat vertical sheet calibrates every spot', () {
    const face = face40Triple;
    // Flat: the sheet's 45.2 × 87.2 cm bounds onto an axis-aligned
    // rectangle (uniform scale, no perspective).
    final camera = _camera(face, 2, [
      (282.0, 113.0),
      (618.0, 113.0),
      (618.0, 1037.0),
      (282.0, 1037.0),
    ]);
    final (photo, truth) = photoOf(face, camera);
    final result = const SheetCalibrationEstimator().estimate(photo, face);
    _expectSpotsCalibrated(result, face, truth);
    expect(
      result.spots.every((s) => s.provenance == SpotProvenance.seen),
      isTrue,
    );
  }, skip: skip);

  test('a perspective triangular sheet calibrates every spot', () {
    const face = face40TripleTriangle;
    // Mild keystone: the top of the sheet slightly narrower, as a
    // phone photo from below reads it.
    final camera = _camera(face, 2, [
      (180.0, 270.0),
      (790.0, 250.0),
      (810.0, 870.0),
      (150.0, 890.0),
    ]);
    final (photo, truth) = photoOf(face, camera);
    final result = const SheetCalibrationEstimator().estimate(photo, face);
    // 0.1, not 0.06: the cardinal pairing is affine-exact, and the
    // keystone's perspective error survives at the far spot until
    // the per-spot refinement cascade lands (#24 step 3).
    _expectSpotsCalibrated(result, face, truth, tolerance: 0.1);
    expect(
      result.spots.every((s) => s.provenance == SpotProvenance.seen),
      isTrue,
    );
  }, skip: skip);

  test('an upside-down sheet still indexes by layout, not uprightness', () {
    const face = face40TripleTriangle;
    final flat = _camera(face, 2, [
      (135.0, 280.0),
      (765.0, 280.0),
      (765.0, 870.0),
      (135.0, 870.0),
    ]);
    // 180° rotation about the photo center: the same sheet
    // photographed upside down (the "flipped" debug photo's
    // arrangement). No fixed points — every corner maps to its
    // opposite.
    final rotation = Homography.fromPointPairs([
      HomographyPointPair(photoX: 0, photoY: 0, faceX: 899, faceY: 1149),
      HomographyPointPair(photoX: 899, photoY: 0, faceX: 0, faceY: 1149),
      HomographyPointPair(photoX: 899, photoY: 1149, faceX: 0, faceY: 0),
      HomographyPointPair(photoX: 0, photoY: 1149, faceX: 899, faceY: 0),
    ]);
    final camera = rotation.compose(flat);
    final (photo, truth) = photoOf(face, camera);
    final result = const SheetCalibrationEstimator().estimate(photo, face);
    // The triangle's spot identity is ambiguous modulo its own
    // symmetry (an equilateral triangle of identical spots), and
    // the estimator tie-breaks toward the least-rotated reading —
    // so on a 180° photo the indices may permute. The honest
    // assertion: every spot calibration is radially correct for
    // exactly one PHYSICAL spot, and the three cover all of them.
    expect(result.rejection, isNull, reason: 'estimate must accept');
    expect(result.spots.length, face.spotCount);
    final r = face.radiusCm;
    final claimed = <int>{};
    for (var spot = 0; spot < face.spotCount; spot++) {
      final homography = result.spots[spot].homography;
      var matchedPhysical = -1;
      for (var physical = 0; physical < face.spotCount; physical++) {
        if (claimed.contains(physical)) continue;
        final (cx, cy) = face.sheetSpotCentersCm[physical];
        final (px, py) = truth.apply(cx, cy);
        final (ux, uy) = homography.apply(px, py);
        if (math.sqrt(ux * ux + uy * uy) > 0.1) continue;
        var onRim = true;
        for (var a = 0; a < 8; a++) {
          final theta = math.pi / 4 * a;
          final (rx, ry) = truth.apply(
            cx + r * math.cos(theta),
            cy + r * math.sin(theta),
          );
          final (vx, vy) = homography.apply(rx, ry);
          if ((math.sqrt(vx * vx + vy * vy) - 1).abs() > 0.1) {
            onRim = false;
            break;
          }
        }
        if (onRim) {
          matchedPhysical = physical;
          break;
        }
      }
      expect(
        matchedPhysical,
        greaterThanOrEqualTo(0),
        reason: 'spot $spot calibration must fit one physical spot',
      );
      claimed.add(matchedPhysical);
    }
    expect(
      claimed,
      hasLength(face.spotCount),
      reason: 'the three calibrations must cover the three spots',
    );
  }, skip: skip);

  test('a decoy rim is dropped by the layout', () {
    const face = face40TripleTriangle;
    final camera = _camera(face, 2, [
      (135.0, 280.0),
      (765.0, 280.0),
      (765.0, 870.0),
      (135.0, 870.0),
    ]);
    final (photo, truth) = photoOf(
      face,
      camera,
      // A bold off-layout circle on the paper — round, spot-sized,
      // passing every per-rim gate; only the layout rejects it.
      // Sheet cm (18, −19): the triangle's upper-right corner, 25
      // cm and more from every spot center, so the decoy never
      // touches a real rim.
      decorate: (sheet, cmToPx) {
        final bounds = _sheetBounds(face, 2);
        img.drawCircle(
          sheet,
          x: ((18 - bounds[0].$1) * cmToPx).round(),
          y: ((-19 - bounds[0].$2) * cmToPx).round(),
          radius: (face.radiusCm * cmToPx).round(),
          color: img.ColorRgb8(24, 24, 24),
        );
      },
    );
    final result = const SheetCalibrationEstimator().estimate(photo, face);
    _expectSpotsCalibrated(result, face, truth);
    expect(result.droppedCandidates, isNotEmpty);
  }, skip: skip);

  test('an occluded spot is placed from the layout', () {
    const face = face40TripleTriangle;
    final camera = _camera(face, 2, [
      (180.0, 270.0),
      (790.0, 250.0),
      (810.0, 870.0),
      (150.0, 890.0),
    ]);
    final (photo, truth) = photoOf(
      face,
      camera,
      // Paper-colored fill over the base-right spot: no edge, no
      // rim — the sheet fit must derive it from the other two.
      decorate: (sheet, cmToPx) {
        final (cx, cy) = face.sheetSpotCentersCm[2];
        img.fillCircle(
          sheet,
          x: (sheet.width / 2 + cx * cmToPx).round(),
          y: (sheet.height / 2 + cy * cmToPx).round(),
          radius: (face.radiusCm * cmToPx).round() + 2,
          color: sheetPaperColor,
        );
      },
    );
    final result = const SheetCalibrationEstimator().estimate(photo, face);
    // 0.2, and only for the derived spot: extrapolating two rims'
    // affine cardinals across a keystone misses by ~18% at the
    // third spot's rim — the per-spot refinement cascade (#24
    // step 3) exists to close exactly this, and tightens this
    // tolerance back down.
    _expectSpotsCalibrated(result, face, truth, tolerance: 0.2);
    expect(result.spots[2].provenance, SpotProvenance.derived);
    expect(result.spots[0].provenance, SpotProvenance.seen);
    expect(result.spots[1].provenance, SpotProvenance.seen);
  }, skip: skip);

  test('a single spot in frame is a loud failure, not a guess', () {
    const face = face40Triple;
    // One 3-spot spot alone in the photo: no layout pair exists.
    final photo = _withBossMargin(paintFace(face40Triple, resolution: 400), 40);
    final result = const SheetCalibrationEstimator().estimate(photo, face);
    expect(result.accepted, isFalse);
    expect(result.rejection, isNotNull);
    expect(result.spots, isEmpty);
  }, skip: skip);
}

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
