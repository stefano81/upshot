/// The #62 layout check: the rectified face's zone-color profile
/// against the selected face type's expected boundaries. The
/// verdict rules (displacement-driven mismatch, dim-proceeds) are
/// tuned on the user-verified debug regression set — these tests
/// pin the synthetic core: the boundary derivation per face family,
/// and the three verdicts on painted faces.
library;

import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;

import 'package:upshot/domain/rounds.dart';
import 'package:upshot/domain/target_face.dart';
import 'package:upshot/recognition/layout_check.dart';

import 'synthetic_face.dart';

void main() {
  group('expected boundaries', () {
    test('10-zone face: quarters', () {
      expect(expectedBoundaries(face40Single), const [
        (color: 'R', at: 0.2),
        (color: 'B', at: 0.4),
        (color: 'K', at: 0.6),
        (color: 'W', at: 0.8),
      ]);
    });

    test('5-zone 3-spot spot: gold to 0.4, red to 0.8, blue to rim', () {
      expect(expectedBoundaries(face40Triple), const [
        (color: 'R', at: 0.4),
        (color: 'B', at: 0.8),
      ]);
    });

    test('6-zone compound face: thirds', () {
      const compound = TargetFace(
        id: 'test-compound',
        name: 'compound 6-zone',
        diameterCm: 80,
        zoneCount: 6,
      );
      expect(expectedBoundaries(compound).map((b) => (b.color, b.at)), const [
        ('R', 1 / 3),
        ('B', 2 / 3),
      ]);
    });
  });

  group('painted faces', () {
    test('a painted 10-zone face passes against its own type', () {
      final face = paintFace(face40Single, resolution: 512);
      final result = checkLayout(face, face40Single);
      expect(result.verdict, LayoutVerdict.pass, reason: result.reason);
      expect(result.measured['R'], closeTo(0.2, 0.05));
    });

    test('a painted spot passes against the 3-spot face', () {
      final face = paintFace(face40Triple, resolution: 512);
      final result = checkLayout(face, face40Triple);
      expect(result.verdict, LayoutVerdict.pass, reason: result.reason);
      // First dominance lands one band late on boundary mixes (the
      // band-grid quantization the debug rounds showed) — one band
      // of slack, well inside the check's own 0.075 tolerance.
      expect(result.measured['R'], closeTo(0.4, 0.06));
      expect(result.measured['B'], closeTo(0.8, 0.06));
    });

    test('arrow holes in the gold do not fail the center rule', () {
      final face = paintFace(
        face40Triple,
        resolution: 512,
        holes: const [
          PunchedHole(0, 0),
          PunchedHole(0.05, 0.02),
          PunchedHole(-0.04, 0.03),
        ],
      );
      final result = checkLayout(face, face40Triple);
      expect(result.verdict, LayoutVerdict.pass, reason: result.reason);
    });

    test('a spot checked as a 10-zone face is a mismatch', () {
      final face = paintFace(face40Triple, resolution: 512);
      final result = checkLayout(face, face40Single);
      expect(result.verdict, LayoutVerdict.mismatch);
      expect(result.reason, contains('gold→red'));
    });

    test('a 10-zone face checked as a spot is a mismatch', () {
      final face = paintFace(face40Single, resolution: 512);
      final result = checkLayout(face, face40Triple);
      expect(result.verdict, LayoutVerdict.mismatch);
    });

    test('a shrunk face on the boss (rim locked big) is a mismatch', () {
      // A 70%-scale face centered on boss tan simulates a
      // calibration whose rim is ~30% too large: every boundary
      // reads late.
      final painted = paintFace(face40Single, resolution: 358);
      final canvas = img.Image(width: 512, height: 512, numChannels: 3);
      img.fillRect(
        canvas,
        x1: 0,
        y1: 0,
        x2: 511,
        y2: 511,
        color: img.ColorRgb8(112, 102, 92),
      );
      img.compositeImage(
        canvas,
        painted,
        dstX: (512 - 358) ~/ 2,
        dstY: (512 - 358) ~/ 2,
      );
      final result = checkLayout(canvas, face40Single);
      expect(result.verdict, LayoutVerdict.mismatch, reason: result.reason);
    });

    test('neighbor-target ink in one angular sector does not fail '
        'a correct calibration', () {
      // A foreign gold disk intruding from beyond the rim — what an
      // oversized rim circle does to a nearly-touching neighbor on
      // real crowded sheets. The pollution is local-angular; the
      // band reading must take the circular consensus, not the
      // whole-ring plurality (the field-review false-reject class).
      final face = paintFace(face40Single, resolution: 512);
      img.fillCircle(
        face,
        x: 600,
        y: 256,
        radius: 280,
        color: img.ColorRgb8(255, 214, 10),
      );
      final result = checkLayout(face, face40Single);
      expect(result.verdict, LayoutVerdict.pass, reason: result.reason);
    });

    test('a scale error hidden by an unreadable outer zone is '
        'can\'t-verify, not pass', () {
      // The thin-evidence admission the field review found: a ~12%
      // oversized rim whose disproving boundary (black→white, the
      // outermost) sits in an unclassifiable region. The readable
      // three all fit, so the old rules passed it — but a pass the
      // check could not fully verify is a lie the record repeats.
      // Pass must require every expected boundary readable.
      final painted = paintFace(face40Single, resolution: 456);
      final canvas = img.Image(width: 512, height: 512, numChannels: 3);
      img.compositeImage(
        canvas,
        painted,
        dstX: (512 - 456) ~/ 2,
        dstY: (512 - 456) ~/ 2,
      );
      // Gray the outer annulus: the white zone and the outer part
      // of black stop classifying (radius ≥ 0.68 of the canvas).
      for (final p in canvas) {
        final dx = p.x - 255.5;
        final dy = p.y - 255.5;
        if (math.sqrt(dx * dx + dy * dy) >= 0.68 * 255.5) {
          canvas.setPixelRgb(p.x, p.y, 128, 128, 128);
        }
      }
      final result = checkLayout(canvas, face40Single);
      expect(result.verdict, LayoutVerdict.cantVerify, reason: result.reason);
    });
  });

  group('dim and non-metric faces', () {
    test('a darkened face is too dim to judge, not a mismatch', () {
      final face = paintFace(face40Single, resolution: 512, soften: false);
      final dark = img.Image(width: 512, height: 512, numChannels: 3);
      for (final p in face) {
        dark.setPixelRgb(
          p.x,
          p.y,
          (p.r * 0.4).round(),
          (p.g * 0.4).round(),
          (p.b * 0.4).round(),
        );
      }
      final result = checkLayout(dark, face40Single);
      expect(result.verdict, LayoutVerdict.cantVerify, reason: result.reason);
      expect(result.unclassifiableShare, greaterThan(0.5));
    });

    test('a non-metric face (maxValue 6) is skipped', () {
      const field = TargetFace(
        id: 'test-field',
        name: 'field face',
        diameterCm: 60,
        zoneCount: 6,
        maxValue: 6,
      );
      final face = paintFace(face40Single, resolution: 512);
      final result = checkLayout(face, field);
      expect(result.verdict, LayoutVerdict.cantVerify);
      expect(result.reason, contains('metric'));
    });
  });

  test('the tolerance sits between good and wrong displacements', () {
    // The tuning's anchor, pinned so a threshold change is a
    // deliberate decision: verified-good calibrations displace
    // boundaries by ≤ 0.05, wrong locks by ≥ 0.12.
    const t = LayoutCheckThresholds();
    expect(t.boundaryTolerance, greaterThan(0.05));
    expect(t.boundaryTolerance, lessThan(0.12));
    expect(t.dimShare, greaterThanOrEqualTo(0.5));
  });
}
