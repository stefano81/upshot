import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';

import 'package:upshot/domain/equipment_specs.dart';

void main() {
  group('equipment specs codec', () {
    test('a recurve-family document round-trips', () {
      const specs = EquipmentSpecs(
        bow: BowSpecs(
          drawWeightLb: 40,
          drawLengthIn: 28.5,
          stringMaterial: '8125',
          stringStrands: 16,
          braceHeightIn: 8.9,
        ),
        recurve: RecurveSpecs(riser: 'Hoyt XR', limbs: 'WNS', tillerIn: 0.2),
        arrow: ArrowSpecs(
          shaft: 'X10',
          spine: 500,
          pointWeightGr: 100,
          diameterMm: 5.6,
        ),
        notes: 'tuned 2026-12',
      );
      final decoded = decodeEquipmentSpecs(encodeEquipmentSpecs(specs))!;
      expect(decoded.bow.drawWeightLb, 40);
      expect(decoded.bow.drawLengthIn, 28.5);
      expect(decoded.bow.stringMaterial, '8125');
      expect(decoded.bow.stringStrands, 16);
      expect(decoded.bow.braceHeightIn, 8.9);
      expect(decoded.recurve!.riser, 'Hoyt XR');
      expect(decoded.recurve!.limbs, 'WNS');
      expect(decoded.recurve!.tillerIn, 0.2);
      expect(decoded.compound, isNull);
      expect(decoded.traditional, isNull);
      expect(decoded.arrow.shaft, 'X10');
      expect(decoded.arrow.spine, 500);
      expect(decoded.arrow.pointWeightGr, 100);
      expect(decoded.arrow.diameterMm, 5.6);
      expect(decoded.notes, 'tuned 2026-12');
    });

    test('compound and traditional sections round-trip independently', () {
      const compound = EquipmentSpecs(
        compound: CompoundSpecs(
          make: 'Mathews',
          camType: 'hybrid',
          letOffPct: 80,
        ),
      );
      final c = decodeEquipmentSpecs(encodeEquipmentSpecs(compound))!;
      expect(c.compound!.make, 'Mathews');
      expect(c.compound!.camType, 'hybrid');
      expect(c.compound!.letOffPct, 80);
      expect(c.recurve, isNull);
      expect(c.traditional, isNull);

      const traditional = EquipmentSpecs(
        traditional: TraditionalSpecs(
          make: 'Bear',
          construction: 'one-piece',
          material: 'hickory',
        ),
      );
      final t = decodeEquipmentSpecs(encodeEquipmentSpecs(traditional))!;
      expect(t.traditional!.construction, 'one-piece');
      expect(t.traditional!.material, 'hickory');
      expect(t.compound, isNull);
    });

    test('empty specs encode to no document at all', () {
      expect(encodeEquipmentSpecs(null), isNull);
      expect(encodeEquipmentSpecs(const EquipmentSpecs()), isNull);
      expect(
        encodeEquipmentSpecs(
          const EquipmentSpecs(
            bow: BowSpecs(),
            recurve: RecurveSpecs(),
            arrow: ArrowSpecs(),
          ),
        ),
        isNull,
      );
    });

    test('unknown versions and unknown fields are tolerated, not fatal', () {
      // What an older build sees when a newer one wrote the
      // document: parse the known, skip the rest.
      final future = jsonEncode({
        'v': 99,
        'bow': {'drawWeightLb': 42, 'antiGravity': true},
        'recurve': {'riser': 'Hoyt', 'nanoRiser': 1},
        'warpDrive': {'field': 2},
      });
      final decoded = decodeEquipmentSpecs(future)!;
      expect(decoded.bow.drawWeightLb, 42);
      expect(decoded.recurve!.riser, 'Hoyt');
    });

    test('corrupt or non-document columns read as no specs', () {
      expect(decodeEquipmentSpecs('not json {'), isNull);
      expect(decodeEquipmentSpecs('[1, 2, 3]'), isNull);
      expect(decodeEquipmentSpecs(null), isNull);
    });

    test('json integers and doubles both parse as numbers', () {
      final document = jsonEncode({
        'v': 1,
        'bow': {'drawWeightLb': 40, 'stringStrands': 16},
      });
      final decoded = decodeEquipmentSpecs(document)!;
      expect(decoded.bow.drawWeightLb, 40.0);
      expect(decoded.bow.stringStrands, 16);
    });

    test('the #9 field set round-trips', () {
      const specs = EquipmentSpecs(
        bow: BowSpecs(nockingPoint: '4 mm high'),
        recurve: RecurveSpecs(
          sight: 'Shibuya RC',
          stabilizers: 'Long rod + V-bar',
          clicker: 'Beiter',
          plunger: 'Beiter',
          arrowRest: 'Magnetic',
        ),
        compound: CompoundSpecs(
          scope: 'Axcel 1.5x',
          peepSight: '1/4"',
          releaseAid: 'Thumb',
          arrowRest: 'Drop-away',
        ),
        arrow: ArrowSpecs(
          material: 'carbon',
          cutLengthIn: 29.125,
          pointType: 'target',
          fletching: '3× 2" parabolic, 3° helical',
          nocks: 'pin',
        ),
      );
      final decoded = decodeEquipmentSpecs(encodeEquipmentSpecs(specs))!;
      expect(decoded.bow.nockingPoint, '4 mm high');
      expect(decoded.recurve!.clicker, 'Beiter');
      expect(decoded.recurve!.stabilizers, 'Long rod + V-bar');
      expect(decoded.compound!.scope, 'Axcel 1.5x');
      expect(decoded.compound!.releaseAid, 'Thumb');
      expect(decoded.arrow.material, 'carbon');
      expect(decoded.arrow.cutLengthIn, 29.125);
      expect(decoded.arrow.fletching, contains('helical'));
      expect(decoded.arrow.nocks, 'pin');
    });

    test('sight marks round-trip, omitting unset values', () {
      const specs = EquipmentSpecs(
        recurve: RecurveSpecs(sight: 'Shibuya RC'),
        sightMarks: [
          SightMark(distanceM: 18, elevation: 2.35),
          SightMark(
            distanceM: 70,
            elevation: 5.1,
            windage: -1.5,
            note: 'arrow batch A',
          ),
        ],
      );
      final decoded = decodeEquipmentSpecs(encodeEquipmentSpecs(specs))!;
      expect(decoded.sightMarks, hasLength(2));
      expect(decoded.sightMarks.first.distanceM, 18);
      expect(decoded.sightMarks.first.elevation, 2.35);
      expect(decoded.sightMarks.first.windage, isNull);
      expect(decoded.sightMarks.first.note, isNull);
      expect(decoded.sightMarks.last.windage, -1.5);
      expect(decoded.sightMarks.last.note, 'arrow batch A');
      // The encoded document carries only the set values.
      final document = jsonDecode(encodeEquipmentSpecs(specs)!) as Map;
      final first = (document['sightMarks'] as List).first as Map;
      expect(first.containsKey('windage'), isFalse);
      expect(first.containsKey('note'), isFalse);
    });

    test('pre-elevation sight marks keep their numeric setting', () {
      final document = jsonEncode({
        'v': 1,
        'sightMarks': [
          {'distanceM': 50, 'setting': '3.2'},
          {'distanceM': 70, 'setting': 'top'}, // not numeric: dropped
        ],
      });
      final decoded = decodeEquipmentSpecs(document)!;
      expect(decoded.sightMarks, hasLength(1));
      expect(decoded.sightMarks.single.distanceM, 50);
      expect(decoded.sightMarks.single.elevation, 3.2);
    });

    test(
      'bow handedness round-trips; legacy and unknown values read unset',
      () {
        const specs = EquipmentSpecs(
          bow: BowSpecs(handedness: BowHandedness.left),
        );
        final decoded = decodeEquipmentSpecs(encodeEquipmentSpecs(specs))!;
        expect(decoded.bow.handedness, BowHandedness.left);

        // Handedness alone makes the specs worth storing.
        final document = jsonDecode(encodeEquipmentSpecs(specs)!) as Map;
        expect(document['bow'], {'handedness': 'left'});

        // Older documents have no handedness; a newer build's unknown
        // value is skipped rather than failing the document.
        final legacy = jsonEncode({
          'v': 1,
          'bow': {'drawWeightLb': 40},
        });
        expect(decodeEquipmentSpecs(legacy)!.bow.handedness, isNull);
        final future = jsonEncode({
          'v': 1,
          'bow': {'handedness': 'ambidextrous'},
        });
        expect(decodeEquipmentSpecs(future)!.bow.handedness, isNull);
      },
    );
  });
}
