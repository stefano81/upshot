import 'package:flutter_test/flutter_test.dart';

import 'package:upshot/domain/rounds.dart';
import 'package:upshot/domain/scoring.dart';
import 'package:upshot/domain/target_face.dart';

void main() {
  group('10-zone metric face (122 cm)', () {
    test('dead center is an X', () {
      final score = scoreArrow(metricFace122, 0, 0);
      expect(score.value, 10);
      expect(score.isX, isTrue);
    });

    test('inside the X ring', () {
      // 5% of 610 mm radius = 30.5 mm; minus shaft allowance = 25.85 mm,
      // inside the 30.5 mm X radius.
      expect(scoreArrow(metricFace122, 0.05, 0).isX, isTrue);
    });

    test('inside the 10 ring but outside the X ring', () {
      // 8% of radius = 48.8 mm physical, 44.15 mm effective.
      final score = scoreArrow(metricFace122, 0.08, 0);
      expect(score.value, 10);
      expect(score.isX, isFalse);
    });

    test('line breaker: shaft touching the 10-ring line scores 10', () {
      // Center at 107/1000 of radius = 65.27 mm, outside the 61 mm
      // 10-ring boundary — but the shaft reaches to 60.62 mm.
      expect(scoreArrow(metricFace122, 0.107, 0).value, 10);
      // One notch further out and even the shaft no longer reaches.
      expect(scoreArrow(metricFace122, 0.108, 0).value, 9);
    });

    test('line breaker disabled scores by point center', () {
      const strict = TargetFace(
        id: 'test-strict',
        name: 'test',
        diameterCm: 122,
        zoneCount: 10,
        lineBreaker: false,
      );
      // Same 65.27 mm tap: without the shaft allowance it is a 9.
      expect(scoreArrow(strict, 0.107, 0).value, 9);
    });

    test('last scoring zone near the face edge', () {
      expect(scoreArrow(metricFace122, 0.99, 0).value, 1);
    });

    test('just past the face edge is a miss', () {
      final score = scoreArrow(metricFace122, 1.01, 0);
      expect(score.value, 0);
      expect(score.isX, isFalse);
    });

    test('diagonal coordinates use true radial distance', () {
      // (0.6, 0.8) normalized has radius exactly 1.0.
      expect(scoreArrow(metricFace122, 0.6, 0.8).value, 1);
    });
  });

  group('3-spot 40 cm (5-ring spots, inner-10-only compound)', () {
    // Each spot: rings 10..6 at 2 cm widths, printed spot radius
    // 10 cm (Book 3 §12.2.2.2) — an arrow outside the 6-ring is a
    // miss. Strict copies pin the printed boundaries without the
    // shaft allowance; normalized 1.0 = 10 cm.
    final strictRecurve = face40Triple.copyWith(lineBreaker: false);
    final strictCompound = face40TripleCompound.copyWith(lineBreaker: false);
    ArrowScore recurveAtCm(double cm) => scoreArrow(strictRecurve, cm / 10, 0);
    ArrowScore compoundAtCm(double cm) =>
        scoreArrow(strictCompound, cm / 10, 0);

    test('center is the compound 10 — a plain 10, not an X (#17)', () {
      final score = scoreArrow(face40TripleCompound, 0, 0);
      expect(score.value, 10);
      expect(score.isX, isFalse);
      expect(score.notation, '10');
    });

    test('recurve rings 10..6 at 2 cm widths, miss outside the 6-ring', () {
      expect(recurveAtCm(1.9).value, 10);
      expect(recurveAtCm(2.1).value, 9);
      expect(recurveAtCm(3.9).value, 9);
      expect(recurveAtCm(4.1).value, 8);
      expect(recurveAtCm(5.9).value, 8);
      expect(recurveAtCm(6.1).value, 7);
      expect(recurveAtCm(7.9).value, 7);
      expect(recurveAtCm(8.1).value, 6);
      expect(recurveAtCm(9.9).value, 6);
      expect(recurveAtCm(10.1).value, 0);
    });

    test('compound split is unchanged: 10 to 1 cm, 9 to 4 cm, then 8/7/6', () {
      // The pre-#16 10-zone model already reproduced this split
      // exactly (Book 2 §7.2.2.3); these pins guard it through the
      // 5-ring re-tiling.
      expect(compoundAtCm(0.9).value, 10);
      expect(compoundAtCm(1.1).value, 9);
      expect(compoundAtCm(3.9).value, 9);
      expect(compoundAtCm(4.1).value, 8);
      expect(compoundAtCm(6.1).value, 7);
      expect(compoundAtCm(8.1).value, 6);
      expect(compoundAtCm(10.1).value, 0);
    });

    test('the 5..1 region of the pre-#16 20 cm model is now a miss', () {
      // A tap 12 cm from the spot center scored 5 when the spot
      // was modeled with a 20 cm radius; the printed spot ends at
      // 10 cm, and WA scores anything beyond the 6-ring as M.
      expect(scoreArrow(face40Triple, 1.2, 0).value, 0);
      expect(scoreArrow(face40Triple, 0.95, 0).value, 6);
    });

    test('outside the spot is a miss', () {
      expect(scoreArrow(face40TripleCompound, 1.05, 0).value, 0);
    });

    test('no X ring: 60/40 cm faces record plain 10s (#17)', () {
      for (final face in [
        metricFace60,
        face40Single,
        face40Triple,
        face40TripleCompound,
        face40TripleTriangle,
      ]) {
        final score = scoreArrow(face, 0, 0);
        expect(score.value, 10, reason: face.id);
        expect(score.isX, isFalse, reason: face.id);
        expect(score.notation, '10', reason: face.id);
      }
      // 122/80 cm faces keep their X ring (Book 2 §7.2.2.1).
      for (final face in [metricFace122, metricFace80, compoundFace80]) {
        expect(scoreArrow(face, 0, 0).isX, isTrue, reason: face.id);
      }
    });
  });

  group('compound outdoor 80 cm 6-ring face', () {
    // Zone diameters 8/16/24/32/40/48 cm (10..5), X 4 cm diameter.
    // Normalized zone fractions are unchanged from the retired
    // 122 cm model, so these value expectations double as pins of
    // that equivalence (#15).
    test('full 10 ring counts 10 (no inner-10-only outdoors)', () {
      final score = scoreArrow(compoundFace80, 0.15, 0);
      expect(score.value, 10);
      expect(score.isX, isFalse);
    });

    test('ring boundaries in centimeters', () {
      // Strict scoring (no shaft allowance) pins the printed
      // diameters: X to 2 cm, 10 to 4, 9 to 8, 8 to 12, 7 to 16,
      // 6 to 20, 5 to 24, miss beyond.
      final strict = compoundFace80.copyWith(lineBreaker: false);
      ArrowScore atCm(double cm) => scoreArrow(strict, cm / 24, 0);
      expect(atCm(1.9).isX, isTrue);
      expect(atCm(2.1).value, 10);
      expect(atCm(3.9).value, 10);
      expect(atCm(4.1).value, 9);
      expect(atCm(7.9).value, 9);
      expect(atCm(8.1).value, 8);
      expect(atCm(15.9).value, 7);
      expect(atCm(16.1).value, 6);
      expect(atCm(23.9).value, 5);
      expect(atCm(24.1).value, 0);
    });

    test('middle zones', () {
      expect(scoreArrow(compoundFace80, 0.5, 0).value, 8);
    });

    test('outermost zone scores 5', () {
      expect(scoreArrow(compoundFace80, 0.9, 0).value, 5);
      expect(scoreArrow(compoundFace80, 0.95, 0).value, 5);
    });

    test('past the face edge is a miss', () {
      expect(scoreArrow(compoundFace80, 1.02, 0).value, 0);
    });
  });

  group('Kings of Archery 3-spot (rulebook v1.6)', () {
    // Spot radius is 10 cm, zones 2 cm wide; the 4.65 mm shaft
    // allowance is 0.0465 of the radius.

    test('compound qualification: X and the 10-ring both score 10', () {
      // Inside the small ring: X.
      final inner = scoreArrow(koaFace3SpotCompound, 0.05, 0);
      expect(inner.value, 10);
      expect(inner.isX, isTrue);

      // The rest of the 10-ring: a plain 10 (the Vegas scoring).
      final outer = scoreArrow(koaFace3SpotCompound, 0.15, 0);
      expect(outer.value, 10);
      expect(outer.isX, isFalse);

      // The outer gold: 9.
      expect(scoreArrow(koaFace3SpotCompound, 0.25, 0).value, 9);
    });

    test('recurve qualification: the whole yellow scores 10', () {
      // Both inner rings count as X ("X10-X10-10"): the X region
      // spans the whole 10-ring, not just the small printed ring.
      final deep = scoreArrow(koaFace3SpotRecurve, 0.05, 0);
      expect(deep.value, 10);
      expect(deep.isX, isTrue);

      // Past the small ring but still inside the 10-ring: still X.
      final mid = scoreArrow(koaFace3SpotRecurve, 0.15, 0);
      expect(mid.value, 10);
      expect(mid.isX, isTrue);

      // The 9-ring: a plain 10 — no arrow on this face scores 9.
      final outer = scoreArrow(koaFace3SpotRecurve, 0.25, 0);
      expect(outer.value, 10);
      expect(outer.isX, isFalse);

      // Then the table steps straight from 10 to 8.
      expect(scoreArrow(koaFace3SpotRecurve, 0.45, 0).value, 8);
      expect(scoreArrow(koaFace3SpotRecurve, 0.9, 0).value, 6);
    });

    test('recurve line breaker: touching the 10-ring line stays X', () {
      // Center past the 10-ring boundary, shaft reaching back
      // across it — the higher score, an X, applies.
      expect(scoreArrow(koaFace3SpotRecurve, 0.21, 0).isX, isTrue);
      // One notch further out and even the shaft no longer reaches.
      expect(scoreArrow(koaFace3SpotRecurve, 0.25, 0).isX, isFalse);
    });

    test('score values follow the table, not a countdown', () {
      expect(koaFace3SpotRecurve.scoreValues, [10, 8, 7, 6]);
      expect(koaFace3SpotCompound.scoreValues, [10, 9, 8, 7, 6]);
      // Linear faces are unchanged.
      expect(metricFace122.scoreValues, [10, 9, 8, 7, 6, 5, 4, 3, 2, 1]);
    });

    test('past the spot edge is a miss', () {
      expect(scoreArrow(koaFace3SpotRecurve, 1.06, 0).value, 0);
    });
  });

  group('WA field faces (Book 4)', () {
    test('centre scores 6 and never X', () {
      final score = scoreArrow(fieldFace80, 0, 0);
      expect(score.value, 6);
      expect(score.isX, isFalse);
    });

    test('the explicit zone radii drive 6..1 scoring', () {
      // 80 cm face: radius 40 cm, so these fractions map to
      // 100/200/280/360 mm physical radius (shaft allowance keeps
      // them inside the intended band).
      expect(scoreArrow(fieldFace80, 0.25, 0).value, 4);
      expect(scoreArrow(fieldFace80, 0.50, 0).value, 3);
      expect(scoreArrow(fieldFace80, 0.70, 0).value, 2);
      expect(scoreArrow(fieldFace80, 0.90, 0).value, 1);
    });

    test('outside the 1-ring is a miss', () {
      expect(scoreArrow(fieldFace80, 1.02, 0).value, 0);
    });

    test('20 cm face scores by its own radii', () {
      // Radius 10 cm: the 6-zone ends at 1 cm.
      expect(scoreArrow(fieldFace20, 0.05, 0).value, 6);
      expect(scoreArrow(fieldFace20, 0.25, 0).value, 4);
      expect(scoreArrow(fieldFace20, 0.95, 0).value, 1);
    });

    test('a blank bale scores every arrow 0 (#193)', () {
      // Wherever the arrow lands — center, edge, or off the bale —
      // the position is the record; there is no score to derive.
      for (final face in blankBaleFaces) {
        expect(scoreArrow(face, 0, 0).value, 0, reason: face.id);
        expect(scoreArrow(face, 0.5, -0.5).value, 0, reason: face.id);
        expect(scoreArrow(face, 1.2, 0).value, 0, reason: face.id);
        expect(scoreArrow(face, 0, 0).isX, isFalse, reason: face.id);
      }
    });
  });

  group('notation', () {
    test('X, M and plain numbers', () {
      expect(const ArrowScore(value: 10, isX: true).notation, 'X');
      expect(const ArrowScore(value: 0, isX: false).notation, 'M');
      expect(const ArrowScore(value: 7, isX: false).notation, '7');
    });
  });
}
