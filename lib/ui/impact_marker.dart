/// Physical impact-marker geometry, shared by the painted target,
/// the photo overlay, the summary/replay faces, and the settings
/// preview.
///
/// A marker represents the arrow's hole, so its size is a physical
/// diameter (millimetres), not a fraction of the rendered face. The
/// same arrow therefore occupies a larger *relative* area on a
/// 40 cm face than on a 122 cm face; on multi-spot sheets the
/// individual spot's diameter is the reference.
library;

import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../domain/equipment_specs.dart';
import '../domain/target_face.dart';

/// Default equivalent arrow-shaft diameter. A middle-of-the-road
/// target/hunting size; the slider covers the common 4–6.5 mm carbon
/// classes and large aluminum/indoor shafts up to 27/64 in
/// (about 10.7 mm).
const double defaultImpactMarkerDiameterMm = 6.0;

/// Bounds for the equivalent-shaft slider.
const double minImpactMarkerDiameterMm = 4.0;
const double maxImpactMarkerDiameterMm = 10.7;

/// Legibility floor for the rendered marker radius. The physical
/// scale still dominates above it; the floor only keeps a small
/// marker visible on a large face or a small preview.
const double minImpactMarkerRadiusPx = 1.5;

/// The diameter to draw for [arrow]: its explicit measurement when
/// present and positive, otherwise [fallback] (the user's equivalent
/// shaft-size setting).
double impactMarkerDiameterFor(
  ArrowSpecs? arrow, {
  double fallback = defaultImpactMarkerDiameterMm,
}) {
  final measured = arrow?.diameterMm;
  if (measured != null && measured.isFinite && measured > 0) {
    return measured;
  }
  return fallback.isFinite && fallback > 0
      ? fallback
      : defaultImpactMarkerDiameterMm;
}

/// Marker radius as a fraction of the face/spot radius. This is the
/// physical diameter divided by the face/spot diameter.
double impactMarkerNormalizedRadius(
  TargetFace face, {
  required double diameterMm,
}) {
  final safeDiameter = diameterMm.isFinite && diameterMm > 0
      ? diameterMm
      : defaultImpactMarkerDiameterMm;
  return safeDiameter / (10 * face.diameterCm);
}

/// Marker radius in logical pixels for a face rendered with
/// [faceRadiusPx] as its radius.
double impactMarkerRadius(
  double faceRadiusPx,
  TargetFace face, {
  required double diameterMm,
}) {
  final radius =
      faceRadiusPx * impactMarkerNormalizedRadius(face, diameterMm: diameterMm);
  return math.max(radius, minImpactMarkerRadiusPx);
}

/// Paints one impact marker: a light/dark fill with a contrasting
/// rim, matching the existing target-marker vocabulary.
void paintImpactMarker(
  Canvas canvas,
  Offset center,
  double radius, {
  required bool dimmed,
}) {
  final strokeWidth = math.max(0.75, math.min(1.5, radius * 0.35));
  canvas.drawCircle(
    center,
    radius,
    Paint()..color = dimmed ? const Color(0x55212121) : const Color(0xEEFAFAFA),
  );
  canvas.drawCircle(
    center,
    radius,
    Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..color = dimmed ? const Color(0x55212121) : const Color(0xEE212121),
  );
}
