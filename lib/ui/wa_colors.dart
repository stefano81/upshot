/// World Archery target-face ring colors — one palette shared by
/// the painted face (`TargetFaceView`) and the manual score keypad
/// (`_ValuePad`), so a glance maps keys to rings. The face colors
/// are fixed by the federated target spec, not the theme; the
/// matching text colors are therefore fixed too.
library;

import 'package:material_ui/material_ui.dart';

import '../domain/target_face.dart';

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

/// [waRingColor] for the face being shot. Field faces (Book 4) paint
/// their two yellow zones (6, 5) and four black bands (4..1), not
/// the metric blue/red/white palette.
Color faceRingColor(TargetFace face, int value) {
  if (face.zoneOuterRadiiCm != null) {
    return value >= 5 ? const Color(0xFFFFD54F) : const Color(0xFF212121);
  }
  return waRingColor(value);
}

/// Legible text on [faceRingColor].
Color faceOnRingColor(TargetFace face, int value) {
  if (face.zoneOuterRadiiCm != null) {
    return value >= 5 ? const Color(0xFF212121) : const Color(0xFFFFFFFF);
  }
  return waOnRingColor(value);
}
