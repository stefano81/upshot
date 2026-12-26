import 'package:flutter_test/flutter_test.dart';
import 'package:upshot/db/equipment_type_converter.dart';
import 'package:upshot/domain/equipment.dart';

void main() {
  const converter = EquipmentTypeConverter();

  test('every type round-trips through its stored name', () {
    for (final type in EquipmentType.values) {
      expect(converter.toSql(type), type.name);
      expect(converter.fromSql(type.name), type);
    }
  });

  test('an unknown stored name reads as other', () {
    expect(converter.fromSql('mongolianHorsebow'), EquipmentType.other);
    expect(converter.fromSql(''), EquipmentType.other);
  });

  test('json mapping goes through the same name', () {
    expect(converter.toJson(EquipmentType.longbow), 'longbow');
    expect(converter.fromJson('longbow'), EquipmentType.longbow);
    expect(converter.fromJson('future-type'), EquipmentType.other);
  });
}
