import 'package:flutter_test/flutter_test.dart';

import 'package:upshot/domain/equipment.dart';

void main() {
  group('equipment profile equality', () {
    test('repository copies of the same row are equal', () {
      const stored = EquipmentProfile(
        id: 'p1',
        name: 'My recurve',
        type: EquipmentType.recurve,
      );
      // What watchEquipment() hands the UI: a fresh instance per
      // emission, mapped from the same row.
      final reloaded = EquipmentProfile(
        id: stored.id,
        name: stored.name,
        type: stored.type,
      );
      expect(reloaded, stored);
      expect(reloaded.hashCode, stored.hashCode);
    });

    test('equality is id-based so renames keep the selection valid', () {
      const selected = EquipmentProfile(
        id: 'p1',
        name: 'My recurve',
        type: EquipmentType.recurve,
      );
      final renamed = EquipmentProfile(
        id: selected.id,
        name: 'Renamed',
        type: EquipmentType.barebow,
      );
      expect(renamed, selected);
    });

    test('different profiles are not equal', () {
      const recurve = EquipmentProfile(
        id: 'p1',
        name: 'My recurve',
        type: EquipmentType.recurve,
      );
      final compound = EquipmentProfile(
        id: 'p2',
        name: 'My recurve',
        type: EquipmentType.recurve,
      );
      expect(compound, isNot(recurve));
    });
  });

  test('every type maps to its spec family and sightedness', () {
    const expected = {
      EquipmentType.recurve: (EquipmentFamily.recurve, true),
      EquipmentType.compound: (EquipmentFamily.compound, true),
      EquipmentType.barebow: (EquipmentFamily.recurve, false),
      EquipmentType.traditional: (EquipmentFamily.traditional, false),
      EquipmentType.longbow: (EquipmentFamily.traditional, false),
      EquipmentType.historical: (EquipmentFamily.traditional, false),
      EquipmentType.horsebow: (EquipmentFamily.traditional, false),
      EquipmentType.other: (null, false),
    };
    // A new enum value must be mapped here.
    expect(EquipmentType.values.toSet(), expected.keys.toSet());
    for (final type in EquipmentType.values) {
      final (family, sighted) = expected[type]!;
      expect(type.family, family, reason: '${type.name} family');
      expect(type.isSighted, sighted, reason: '${type.name} sighted');
    }
  });
}
