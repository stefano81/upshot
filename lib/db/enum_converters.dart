import 'package:drift/drift.dart';

/// Stores an enum by name, mapping names this build does not know to
/// [fallback] instead of throwing. Drift's stock `EnumNameConverter`
/// uses `values.byName`, which throws on a value written by a newer
/// build (a restored backup, a future sync peer). Same policy as
/// [EquipmentTypeConverter]: an old build must stay readable.
class TolerantEnumConverter<T extends Enum> extends TypeConverter<T, String>
    with JsonTypeConverter<T, String> {
  const TolerantEnumConverter(this.values, this.fallback);

  final List<T> values;
  final T fallback;

  @override
  T fromSql(String fromDb) {
    for (final value in values) {
      if (value.name == fromDb) return value;
    }
    return fallback;
  }

  @override
  String toSql(T value) => value.name;
}

/// Nullable variant: an unknown name reads as null ("not answered")
/// rather than failing the row.
class NullableTolerantEnumConverter<T extends Enum>
    extends TypeConverter<T?, String?>
    with JsonTypeConverter<T?, String?> {
  const NullableTolerantEnumConverter(this.values);

  final List<T> values;

  @override
  T? fromSql(String? fromDb) {
    if (fromDb == null) return null;
    for (final value in values) {
      if (value.name == fromDb) return value;
    }
    return null;
  }

  @override
  String? toSql(T? value) => value?.name;
}
