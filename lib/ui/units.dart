/// Unit conversion for display. Equipment specs store canonically
/// in imperial (lb, inch, grains — how gear is marked); the
/// unit-system preference converts for showing and editing only,
/// so switching never rewrites stored values.
library;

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
