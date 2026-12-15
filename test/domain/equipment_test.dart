import 'package:flutter_test/flutter_test.dart';

import 'package:archery_scorer/domain/equipment.dart';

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
}
