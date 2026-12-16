/// Unit conversion for display. Equipment specs store canonically
/// in imperial (lb, inch, grains — how gear is marked); the
/// unit-system preference converts for showing and editing only,
/// so switching never rewrites stored values.
library;

import '../domain/equipment_specs.dart';
import 'settings_controller.dart';

const _lbPerKg = 0.45359237;
const _cmPerIn = 2.54;

/// A canonical length (inches) as the user reads it.
double displayLength(double inches, UnitSystem units) =>
    units == UnitSystem.metric ? inches * _cmPerIn : inches;

/// A displayed length back to canonical inches.
double storedLength(double display, UnitSystem units) =>
    units == UnitSystem.metric ? display / _cmPerIn : display;

/// A canonical weight (pounds) as the user reads it.
double displayWeight(double lb, UnitSystem units) =>
    units == UnitSystem.metric ? lb * _lbPerKg : lb;

/// A displayed weight back to canonical pounds.
double storedWeight(double display, UnitSystem units) =>
    units == UnitSystem.metric ? display / _lbPerKg : display;

String lengthUnit(UnitSystem units) => units == UnitSystem.metric ? 'cm' : 'in';

String weightUnit(UnitSystem units) => units == UnitSystem.metric ? 'kg' : 'lb';

/// Trims to at most two decimals and drops trailing zeros:
/// 40.0 → '40', 28.5 → '28.5', 2.35 → '2.35' (sight readings carry
/// hundredths).
String trimNum(double value) {
  var text = value.toStringAsFixed(2);
  if (text.contains('.')) {
    text = text
        .replaceFirst(RegExp(r'0+$'), '')
        .replaceFirst(RegExp(r'\.$'), '');
  }
  return text;
}

/// One line describing an equipment setup, in the reader's units —
/// "40 lb · 28.5 in · Hoyt XR · X10" — wherever a setup needs
/// identifying beyond its profile's name (#10). Null when nothing
/// is set.
String? equipmentSummary(EquipmentSpecs? specs, UnitSystem units) {
  if (specs == null) return null;
  final parts = <String>[
    if (specs.bow.drawWeightLb != null)
      '${trimNum(displayWeight(specs.bow.drawWeightLb!, units))}'
          ' ${weightUnit(units)}',
    if (specs.bow.drawLengthIn != null)
      '${trimNum(displayLength(specs.bow.drawLengthIn!, units))}'
          ' ${lengthUnit(units)}',
    if (specs.recurve?.riser != null) specs.recurve!.riser!,
    if (specs.compound?.make != null) specs.compound!.make!,
    if (specs.traditional?.make != null) specs.traditional!.make!,
    if (specs.arrow.shaft != null) specs.arrow.shaft!,
  ];
  return parts.isEmpty ? null : parts.join(' · ');
}
