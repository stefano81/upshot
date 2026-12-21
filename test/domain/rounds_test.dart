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

    test('compound 80 cm 6-ring sizes (Book 2 §7.2.2.3)', () {
      // Zone diameters 8..48 cm → 4 cm widths, radius 24 cm, X ring
      // 4 cm in diameter (2 cm radius).
      expect(compoundFace80.zoneWidthCm, closeTo(4, 1e-9));
      expect(compoundFace80.xRingRadiusCm, closeTo(2, 1e-9));
      expect(compoundFace80.radiusCm, closeTo(24, 1e-9));
      expect(compoundFace80.minHitValue, 5);
      expect(compoundFace80.spotCount, 1);
    });

    test('retired 122 cm 6-zone id restores onto the 6-ring face', () {
      expect(faceById(retiredCompoundFace122Id), same(compoundFace80));
      expect(faceById('wa-80-6ring'), same(compoundFace80));
    });

    test('3-spot faces are 5-ring spots (Book 3 §12.2.2.2)', () {
      // Each spot scores 10..6: 2 cm ring widths, printed spot
      // diameter 20 cm, miss outside the 6-ring (#16).
      for (final face in [
        face40Triple,
        face40TripleCompound,
        face40TripleTriangle,
      ]) {
        expect(face.spotCount, 3, reason: face.id);
        expect(face.diameterCm, 20, reason: face.id);
        expect(face.zoneCount, 5, reason: face.id);
        expect(face.zoneWidthCm, closeTo(2, 1e-9), reason: face.id);
        expect(face.radiusCm, closeTo(10, 1e-9), reason: face.id);
        expect(face.minHitValue, 6, reason: face.id);
      }
      expect(face40TripleCompound.innerTenOnly, isTrue);
      expect(face40Triple.innerTenOnly, isFalse);
      expect(face40Triple.spotArrangement, SpotArrangement.vertical);
      expect(face40TripleTriangle.spotArrangement, SpotArrangement.triangular);
      expect(faceById('wa-40-3spot-triangular'), same(face40TripleTriangle));
      expect(standardFaces.contains(face40TripleTriangle), isTrue);
    });

    test('line breaker is on by default (WA rules)', () {
      expect(metricFace122.lineBreaker, isTrue);
    });

    test('X rings exist on 122/80 cm faces only (#17)', () {
      for (final face in [metricFace122, metricFace80, compoundFace80]) {
        expect(face.hasXRing, isTrue, reason: face.id);
      }
      for (final face in [
        metricFace60,
        face40Single,
        face40Triple,
        face40TripleCompound,
        face40TripleTriangle,
      ]) {
        expect(face.hasXRing, isFalse, reason: face.id);
      }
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

    test('KOA rounds are 30 arrows with a 300 maximum', () {
      for (final round in [koa30Recurve, koa30Barebow, koa30Compound]) {
        expect(round.arrowCount, 30, reason: round.id);
        expect(round.maxScore, 300, reason: round.id);
        expect(round.segments.single.distanceM, 18, reason: round.id);
      }
    });

    test('KOA faces resolve by id', () {
      expect(faceById('koa-3spot-recurve'), koaFace3SpotRecurve);
      expect(faceById('koa-3spot-compound'), koaFace3SpotCompound);
      expect(faceById('koa-40-single'), koaFace40Single);
    });

    test('explicit zone tables carry one value per zone', () {
      // The const constructor cannot assert this (no `.length` in
      // constant evaluation), so the seeded definitions are
      // checked here.
      for (final face in standardFaces) {
        final values = face.zoneValues;
        if (values == null) continue;
        expect(values.length, face.zoneCount, reason: face.id);
        expect(values.first, face.maxValue, reason: face.id);
      }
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

    test('end structures follow international practice (#18)', () {
      // Compound 50 m: one face per archer → 24 ends of 3. Recurve
      // and barebow share 122 cm faces → 12 ends of 6.
      final compound = wa720Compound.segments.single;
      expect(compound.ends, 24);
      expect(compound.arrowsPerEnd, 3);
      for (final round in [wa720Recurve, wa720Barebow]) {
        final segment = round.segments.single;
        expect(segment.ends, 12, reason: round.id);
        expect(segment.arrowsPerEnd, 6, reason: round.id);
      }
    });
  });
}
