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

  group('compound 3-spot 40 cm (inner-10-only)', () {
    test('center is an X and scores 10', () {
      final score = scoreArrow(face40TripleCompound, 0, 0);
      expect(score.value, 10);
      expect(score.isX, isTrue);
    });

    test('outer half of the 10 ring scores 9 for compound, 10 for recurve', () {
      // 7.5% of 200 mm radius = 15 mm physical, 10.35 mm effective:
      // outside the 10 mm X radius, inside the 20 mm 10-ring.
      expect(scoreArrow(face40TripleCompound, 0.075, 0).value, 9);
      expect(scoreArrow(face40Triple, 0.075, 0).value, 10);
      expect(scoreArrow(face40TripleCompound, 0.075, 0).isX, isFalse);
    });

    test('outside the spot is a miss', () {
      expect(scoreArrow(face40TripleCompound, 1.05, 0).value, 0);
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

  group('notation', () {
    test('X, M and plain numbers', () {
      expect(const ArrowScore(value: 10, isX: true).notation, 'X');
      expect(const ArrowScore(value: 0, isX: false).notation, 'M');
      expect(const ArrowScore(value: 7, isX: false).notation, '7');
    });
  });
}
