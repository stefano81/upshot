import 'package:flutter_test/flutter_test.dart';

import 'package:upshot/domain/rounds.dart';
import 'package:upshot/domain/target_face.dart';

void main() {
  group('face geometry', () {
    test('122 cm 10-zone ring sizes', () {
      expect(metricFace122.zoneWidthCm, closeTo(6.1, 1e-9));
      expect(metricFace122.xRingRadiusCm, closeTo(3.05, 1e-9));
      expect(metricFace122.radiusCm, closeTo(61, 1e-9));
      expect(metricFace122.minHitValue, 1);
    });

    test('compound 6-zone ring sizes', () {
      expect(compoundFace122.zoneWidthCm, closeTo(122 / 12, 1e-9));
      expect(compoundFace122.minHitValue, 5);
    });

    test('3-spot faces', () {
      expect(face40Triple.spotCount, 3);
      expect(face40TripleCompound.spotCount, 3);
      expect(face40TripleCompound.innerTenOnly, isTrue);
      expect(face40Triple.innerTenOnly, isFalse);
      expect(face40Triple.spotArrangement, SpotArrangement.vertical);
      expect(face40TripleTriangle.spotCount, 3);
      expect(face40TripleTriangle.spotArrangement, SpotArrangement.triangular);
      expect(faceById('wa-40-3spot-triangular'), same(face40TripleTriangle));
      expect(standardFaces.contains(face40TripleTriangle), isTrue);
    });

    test('line breaker is on by default (WA rules)', () {
      expect(metricFace122.lineBreaker, isTrue);
    });
  });

  group('round definitions', () {
    test('WA 720 rounds are 72 arrows with a 720 maximum', () {
      for (final round in [wa720Recurve, wa720Compound, wa720Barebow]) {
        expect(round.arrowCount, 72, reason: round.id);
        expect(round.maxScore, 720, reason: round.id);
      }
    });

    test('WA 18 m rounds are 60 arrows with a 600 maximum', () {
      expect(wa18mRecurve.arrowCount, 60);
      expect(wa18mRecurve.maxScore, 600);
      expect(wa18mCompound.arrowCount, 60);
      expect(wa18mCompound.maxScore, 600);
    });

    test('seeded rounds have stable unique ids', () {
      final ids = standardRounds.map((round) => round.id).toSet();
      expect(ids.length, standardRounds.length);
      expect(
        ids,
        containsAll([
          'wa-720-recurve',
          'wa-720-compound',
          'wa-720-barebow',
          'wa-18m-recurve',
          'wa-18m-compound',
        ]),
      );
    });

    test('compound 18 m uses the inner-10-only face', () {
      final face = wa18mCompound.segments.single.face;
      expect(face.innerTenOnly, isTrue);
      expect(face.spotCount, 3);
    });
  });
}
