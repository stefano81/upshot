import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';

import 'package:archery_scorer/domain/equipment_specs.dart';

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
        arrow: ArrowSpecs(shaft: 'X10', spine: 500, pointWeightGr: 100),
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
  });
}
