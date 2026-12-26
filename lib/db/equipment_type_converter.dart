import 'package:drift/drift.dart';

import '../domain/equipment.dart';

/// Stores [EquipmentType] by name, tolerating names this build does not
/// know: a backup or synced row written by a newer version reads as
/// [EquipmentType.other] instead of throwing. Drift's stock
/// `EnumNameConverter` (what `textEnum` generates) uses
/// `values.byName`, which throws on an unknown name.
///
/// [JsonTypeConverter] keeps the row's `fromJson`/`toJson` mapping the
/// name through this converter, as the stock enum converter did.
class EquipmentTypeConverter extends TypeConverter<EquipmentType, String>
    with JsonTypeConverter<EquipmentType, String> {
  const EquipmentTypeConverter();

  static final _byName = {
    for (final type in EquipmentType.values) type.name: type,
  };

  @override
  EquipmentType fromSql(String fromDb) =>
      _byName[fromDb] ?? EquipmentType.other;

  @override
  String toSql(EquipmentType value) => value.name;
}
