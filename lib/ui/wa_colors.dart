/// World Archery target-face ring colors — one palette shared by
/// the painted face (`TargetFaceView`) and the manual score keypad
/// (`_ValuePad`), so a glance maps keys to rings. The face colors
/// are fixed by the federated target spec, not the theme; the
/// matching text colors are therefore fixed too.
library;

import 'package:material_ui/material_ui.dart';

/// The face color of the ring [value] scores on (X and 10 are both
/// gold; 0 — miss — has no ring).
Color waRingColor(int value) {
  if (value >= 9) return const Color(0xFFFFD54F); // gold
  if (value >= 7) return const Color(0xFFF44336); // red
  if (value >= 5) return const Color(0xFF42A5F5); // blue
  if (value >= 3) return const Color(0xFF212121); // black
  return const Color(0xFFFAFAFA); // white
}

/// Legible text on [waRingColor].
Color waOnRingColor(int value) {
  if (value >= 9) return const Color(0xFF212121); // on gold
  if (value >= 7) return const Color(0xFFFFFFFF); // on red
  if (value >= 5) return const Color(0xFF212121); // on blue
  if (value >= 3) return const Color(0xFFFFFFFF); // on black
  return const Color(0xFF212121); // on white
}
