import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;

import 'package:upshot/domain/rounds.dart';
import 'package:upshot/photos/rectify.dart';
import 'package:upshot/recognition/gradient_voting.dart';
import 'package:upshot/recognition/zone_profile.dart';

import 'synthetic_face.dart';

/// Pads a painted face with boss margin, as a real photo has (same
/// helper shape as gradient_voting_test.dart, kept local because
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

/// The blended-rim failure mode, built honestly: a painted face
/// with everything beyond the rim whitened, then soft focus — the
/// white rim zone against a white wall leaves only a sub-luminance
/// step, and the blur washes even that out, so every
/// rim-measuring path goes blind while the ink zones stay
/// classifiable. (Simply padding with white is not enough on two
/// counts: paintFace's boss-tan square corners would hand the rim
/// an edge it does not have in the real failure mode, and a clean
/// digital white-to-white step still rings through JPEG into a
/// detectable peak — the real blend is a gradual ramp.)
img.Image _whiteBeyondRim(img.Image face, int margin) {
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
    color: img.ColorRgb8(250, 250, 250),
  );
  img.compositeImage(padded, face, dstX: margin, dstY: margin);
  final center = margin + (face.width - 1) / 2;
  final rim = (face.width - 1) / 2;
  for (final p in padded) {
    final dx = p.x - center;
    final dy = p.y - center;
    if (math.sqrt(dx * dx + dy * dy) > rim) {
      padded.setPixelRgba(p.x, p.y, 250, 250, 250, 255);
    }
  }
  return img.gaussianBlur(padded, radius: 2);
}

/// Pure-Dart affine warp (the inverse mapping out = src(M⁻¹·(x, y))),
/// so the tilt test needs no OpenCV native library — same helper
/// shape as gradient_voting_test.dart, kept local because that
/// copy is private.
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
        out.setPixelRgba(x, y, p.r.round(), p.g.round(), p.b.round(), 255);
      }
    }
  }
  return out;
}

void main() {
  // Pure Dart on purpose: the zone-profile estimator has no native
  // dependency, so these run without the OpenCV native library (CI
  // included) — same contract as gradient_voting_test.dart.
  const estimator = ZoneProfileEstimator();

  test('a flat shot calibrates to the painted face', () {
    const resolution = 400;
    const margin = 40;
    final photo = _withBossMargin(
      paintFace(face40Single, resolution: resolution),
      margin,
    );
    final result = estimator.estimateDetailed(photo, face40Single);
    expect(result.rejection, isNull, reason: result.rejection);
    expect(result.homography, isNotNull);

    final center = margin + (resolution - 1) / 2;
    final rimRadius = (resolution - 1) / 2;
    final (x, y) = result.homography!.apply(center, center);
    expect(x, closeTo(0, 0.05));
    expect(y, closeTo(0, 0.05));
    final (edgeX, edgeY) = result.homography!.apply(center + rimRadius, center);
    expect(math.sqrt(edgeX * edgeX + edgeY * edgeY), closeTo(1, 0.05));
    // The trace speaks: a census found ink, rays measured its end,
    // the fit closed.
    expect(result.inkSampleCount, greaterThan(1000));
    expect(result.rayCount, greaterThanOrEqualTo(60));
    expect(result.inlierCount, greaterThanOrEqualTo(30));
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

    final result = estimator.estimateDetailed(tilted, face40Single);
    expect(result.rejection, isNull, reason: result.rejection);

    // The estimate must undo the tilt: a face point, tilted then
    // mapped back, stays at its radial distance.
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

  test('a blended rim (white wall, soft focus) calibrates where rim-measuring fails', () {
    // The #21 failure mode: the white rim zone against a white
    // wall leaves no rim edge, no rim plateau crossing — the
    // voting estimator's ray path cannot find a luminance fall and
    // its peak window expects a rim contrast that is not there.
    // The ink zones stay classifiable, so the radial profile reads
    // them.
    const resolution = 400;
    const margin = 40;
    final photo = _whiteBeyondRim(
      paintFace(face40Single, resolution: resolution),
      margin,
    );

    // The rim-measuring stage really does reject this photo.
    final voted = const GradientVotingEstimator().estimateDetailed(photo);
    expect(voted.homography, isNull, reason: 'voting was expected to fail');

    final result = estimator.estimateDetailed(photo, face40Single);
    expect(result.rejection, isNull, reason: result.rejection);
    final center = margin + (resolution - 1) / 2;
    final rimRadius = (resolution - 1) / 2;
    final (x, y) = result.homography!.apply(center, center);
    expect(x, closeTo(0, 0.05));
    expect(y, closeTo(0, 0.05));
    // The rim is derived, not measured: boundary ÷ 0.6 must land
    // the true rim at face radius 1 — an estimator that used the
    // boundary itself as the rim would land it at 0.6.
    final (edgeX, edgeY) = result.homography!.apply(center + rimRadius, center);
    expect(math.sqrt(edgeX * edgeX + edgeY * edgeY), closeTo(1, 0.05));
  });

  test('a close-up that clips the rim calibrates on the inner rings', () {
    // The other #21 failure mode: the rim is not in the frame at
    // all. A centered crop at 80% of the face diameter keeps every
    // zone through blue/black (0.6) and loses the rim (1.0).
    const resolution = 400;
    final face = _withBossMargin(
      paintFace(face40Single, resolution: resolution),
      200,
    );
    final center = 200 + (resolution - 1) / 2;
    final half = 0.4 * resolution; // 80% of the diameter
    final closeUp = img.copyCrop(
      face,
      x: (center - half).round(),
      y: (center - half).round(),
      width: (2 * half).round(),
      height: (2 * half).round(),
    );

    // Rim-measuring stages reject: the ink implies a rim the frame
    // cannot contain.
    final voted = const GradientVotingEstimator().estimateDetailed(closeUp);
    expect(voted.homography, isNull, reason: 'voting was expected to fail');

    final result = estimator.estimateDetailed(closeUp, face40Single);
    expect(result.rejection, isNull, reason: result.rejection);
    final cropCenter = half;
    final rimRadius = (resolution - 1) / 2;
    // The rim sits OUTSIDE the photo; the homography must still
    // know where: the crop center maps to the face center, and a
    // point on the (invisible) rim maps to face radius 1.
    final (x, y) = result.homography!.apply(cropCenter, cropCenter);
    expect(x, closeTo(0, 0.05));
    expect(y, closeTo(0, 0.05));
    final (edgeX, edgeY) = result.homography!.apply(
      cropCenter + rimRadius,
      cropCenter,
    );
    expect(math.sqrt(edgeX * edgeX + edgeY * edgeY), closeTo(1, 0.07));
  });

  test(
    'a 5-ring 3-spot spot calibrates with the ink run ending at the rim',
    () {
      // Face-derived ink-run geometry (#24): on the 3-spot's 5-ring
      // spots the gold→red→blue ink tiles the FULL radius, so the
      // boundary the profile measures is the rim itself (ink end
      // 1.0, not the 10-zone faces' 0.6). An estimator still
      // dividing by 0.6 would push the rim out to 1.67 face radii.
      const resolution = 400;
      const margin = 40;
      final photo = _withBossMargin(
        paintFace(face40Triple, resolution: resolution),
        margin,
      );
      final result = estimator.estimateDetailed(photo, face40Triple);
      expect(result.rejection, isNull, reason: result.rejection);
      expect(result.homography, isNotNull);
      final center = margin + (resolution - 1) / 2;
      final rimRadius = (resolution - 1) / 2;
      final (x, y) = result.homography!.apply(center, center);
      expect(x, closeTo(0, 0.05));
      expect(y, closeTo(0, 0.05));
      // The rim is the boundary ÷ 1.0: the painted rim must land at
      // face radius 1, not at 0.6 (boundary taken as rim) or 1.67
      // (the stale 10-zone division).
      final (edgeX, edgeY) = result.homography!.apply(
        center + rimRadius,
        center,
      );
      expect(math.sqrt(edgeX * edgeX + edgeY * edgeY), closeTo(1, 0.05));
    },
  );

  test(
    'a 6-ring compound face calibrates with the ink run ending at the rim',
    () {
      // The same face-derived geometry on the compound face: six
      // equal rings with gold+red+blue tiling the whole print, ink
      // end 1.0 — the boundary is the rim.
      const resolution = 400;
      const margin = 40;
      final photo = _withBossMargin(
        paintFace(compoundFace80, resolution: resolution),
        margin,
      );
      final result = estimator.estimateDetailed(photo, compoundFace80);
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
    },
  );

  test('arrow holes through the ink do not end the run early', () {
    // Holes punch through zones; the persist window must walk past
    // them or every ray crossing a hole measures a short boundary.
    const resolution = 400;
    const margin = 40;
    final photo = _withBossMargin(
      paintFace(
        face40Single,
        resolution: resolution,
        holes: const [
          PunchedHole(0.1, 0.05),
          PunchedHole(-0.08, 0.1),
          PunchedHole(0.2, -0.15),
          PunchedHole(-0.18, -0.2),
          PunchedHole(0.05, 0.25),
          PunchedHole(0.3, 0.1),
        ],
      ),
      margin,
    );
    final result = estimator.estimateDetailed(photo, face40Single);
    expect(result.rejection, isNull, reason: result.rejection);
    final center = margin + (resolution - 1) / 2;
    final rimRadius = (resolution - 1) / 2;
    final (edgeX, edgeY) = result.homography!.apply(center + rimRadius, center);
    expect(math.sqrt(edgeX * edgeX + edgeY * edgeY), closeTo(1, 0.05));
  });

  test('a floating colored ring is not a face', () {
    // The run-start gate: a red ring in the boss starts inking at
    // its own radius, not near the center, so its rays are dropped
    // and the census has no coherent face to find.
    final photo = img.Image(width: 300, height: 300, numChannels: 3);
    img.fillRect(
      photo,
      x1: 0,
      y1: 0,
      x2: 299,
      y2: 299,
      color: img.ColorRgb8(112, 102, 92),
    );
    // A thick red ring: fill, then hollow the middle back to boss.
    img.fillCircle(
      photo,
      x: 220,
      y: 80,
      radius: 44,
      color: img.ColorRgb8(227, 28, 35),
    );
    img.fillCircle(
      photo,
      x: 220,
      y: 80,
      radius: 36,
      color: img.ColorRgb8(112, 102, 92),
    );
    final result = estimator.estimateDetailed(photo, face40Single);
    expect(result.homography, isNull);
    expect(result.rejection, isNotNull);
    expect(result.rejection, contains('run'));
  });

  test('a photo without zone structure yields null, with the reason', () {
    // Uniform gray: no ink at all.
    final uniform = img.Image(width: 300, height: 300, numChannels: 3);
    img.fillRect(
      uniform,
      x1: 0,
      y1: 0,
      x2: 299,
      y2: 299,
      color: img.ColorRgb8(120, 120, 120),
    );
    final uniformResult = estimator.estimateDetailed(uniform, face40Single);
    expect(uniformResult.homography, isNull);
    expect(uniformResult.rejection, contains('census too thin'));

    // Random noise: ink-ish pixels scattered, no runs.
    final noise = img.Image(width: 300, height: 300, numChannels: 3);
    final random = math.Random(7);
    for (final p in noise) {
      noise.setPixelRgba(
        p.x,
        p.y,
        random.nextInt(256),
        random.nextInt(256),
        random.nextInt(256),
        255,
      );
    }
    final noiseResult = estimator.estimateDetailed(noise, face40Single);
    expect(noiseResult.homography, isNull);
    expect(noiseResult.rejection, isNotNull);
  });

  test('the estimate composes with rectification', () {
    // End-to-end geometry: rectifying a flat painted face through
    // the estimate must place the zones back where they belong —
    // the rectified center pixel is the face center: gold.
    const resolution = 400;
    final photo = _withBossMargin(
      paintFace(face40Single, resolution: resolution),
      40,
    );
    final homography = estimator.estimate(photo, face40Single);
    expect(homography, isNotNull);
    final rectified = rectifyToFace(photo, homography!, resolution: 200);
    final center = (rectified.width - 1) ~/ 2;
    final p = rectified.getPixel(center, center);
    expect(p.r, greaterThan(180));
    expect(p.b, lessThan(120));
  });
}
