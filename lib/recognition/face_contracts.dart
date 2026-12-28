/// The face contracts (#185): what a calibration path needs to
/// know about a target face, split by what changes and why —
/// geometry (ring radii, spot layout), appearance (the zone
/// palette and ink-run evidence the profile-based producers
/// classify against), scoring (the rule facts verification
/// cross-checks), and policy (which producers are eligible). The
/// domain's [TargetFace] stays the single source of truth; these
/// are calibration-side views over it, so adding a face type is
/// domain data plus, where its appearance differs, profile data —
/// never calibration-path code.
///
/// The split is docs/CALIBRATION_GEOMETRY.md §3.1–3.4: appearance
/// is separate from geometry because color-based observation
/// evolves independently of fitting (a face can share geometry
/// with another and differ in appearance); policy is execution
/// configuration, not knowledge, and lives nowhere a training
/// pipeline would import it.
library;

import '../domain/target_face.dart';

import 'wa_ink.dart';

/// The WA ink-anchor's accepted window, as a fraction of the rim
/// ([low], [high] around the measured anchor/rim ratio) — measured
/// rim/anchor 1.69–1.76 across the debug photos. The appearance
/// profile carries it per face type; the gradient-voting
/// estimator's constructor defaults reference this same constant,
/// so the tuned value has exactly one home (#186's threading).
const double waAnchorLow = 0.625;
const double waAnchorHigh = 0.53;
const ({double low, double high}) waAnchorWindow = (
  low: waAnchorLow,
  high: waAnchorHigh,
);

/// Pure geometric data: what fits and verifies consume. No
/// appearance, no scoring, no execution.
class FaceGeometry {
  const FaceGeometry({
    required this.ringRadii,
    required this.spotCount,
    required this.spotCentersCm,
  });

  factory FaceGeometry.of(TargetFace face) => FaceGeometry(
    ringRadii: _ringRadii(face),
    spotCount: face.spotCount,
    spotCentersCm: [for (final (x, y) in face.sheetSpotCentersCm) (x, y)],
  );

  /// The printed boundary radii in face units (rim = 1), ascending.
  /// Equal-width faces derive them from the zone count; explicit
  /// radii faces (field) read their pinned list.
  final List<double> ringRadii;

  final int spotCount;

  /// Spot centers in sheet space, centimeters, reading order.
  final List<(double, double)> spotCentersCm;

  static List<double> _ringRadii(TargetFace face) {
    final radiusCm = face.radiusCm;
    if (face.zoneOuterRadiiCm != null) {
      return [for (final r in face.zoneOuterRadiiCm!) r / radiusCm];
    }
    return [for (var k = 1; k < face.zoneCount; k++) k / face.zoneCount];
  }
}

/// Appearance/classification data: what the profile-based
/// producers expect to find. The zone palette is the single home
/// of what layout_check classified against privately and wa_ink
/// carried for the saturated subset — one source, two consumers.
class FaceAppearanceProfile {
  const FaceAppearanceProfile({
    required this.zonePalette,
    required this.paletteOrder,
    required this.inkTolerance,
    required this.inkRunEndRadius,
    required this.anchorWindow,
    required this.innerRingCandidates,
    required this.metricColorFamily,
  });

  factory FaceAppearanceProfile.of(TargetFace face) => FaceAppearanceProfile(
    zonePalette: waZonePalette,
    paletteOrder: waPaletteOrder,
    inkTolerance: 80.0,
    inkRunEndRadius: face.inkRunEndRadius,
    anchorWindow: const (low: 0.625, high: 0.53),
    innerRingCandidates: _innerRingCandidates(face),
    metricColorFamily: face.maxValue == 10,
  );

  /// The zone palette, zone letter → RGB — wa_ink's data, keyed
  /// to the face type through this profile. New appearance
  /// families (KOA, IFAA) add beside it, they do not replace it.
  final Map<String, (int, int, int)> zonePalette;

  /// The palette in ring order, gold outward.
  final List<String> paletteOrder;

  /// Ink-classification tolerance — the value the photo-stats tool
  /// has proven on real photos: shading and JPEG must not break
  /// it, backgrounds must not pass it.
  final double inkTolerance;

  /// Where the colored-ink run ends, in face units — the
  /// gradient-voting scale anchor (0.6 on a standard 10-zone
  /// face; field faces pin their own).
  final double inkRunEndRadius;

  /// The anchor's accepted window as a fraction of the rim
  /// ([high], [low] around the measured anchor/rim ratio) — the
  /// gradient-voting estimator's tuned defaults, carried here so
  /// a non-WA face can differ.
  final ({double low, double high}) anchorWindow;

  /// The ranked inner-ring candidates for two-ring calibration
  /// (#182/#183), radius descending — lever arm first. For the
  /// metric family these are the color-transition boundaries (the
  /// pairing paints two zones per color, so transitions sit at
  /// 2k/zoneCount): a 10-zone face reads [0.8, 0.6, 0.4, 0.2], a
  /// 5-ring 3-spot [0.8, 0.4] — 0.6 is not printed there.
  /// Explicit-radii faces list their boundaries descending; field
  /// faces' only color transition (0.2) ranks last by lever arm,
  /// the measurement decides.
  final List<double> innerRingCandidates;

  /// Whether the face uses the metric color family the layout
  /// check can measure (maxValue 10). Non-metric families step
  /// aside as can't-verify.
  final bool metricColorFamily;

  static List<double> _innerRingCandidates(TargetFace face) {
    if (face.zoneOuterRadiiCm != null) {
      final radiusCm = face.radiusCm;
      return [
        for (final r in face.zoneOuterRadiiCm!)
          if (r < radiusCm) r / radiusCm,
      ]..sort((a, b) => b.compareTo(a));
    }
    return [
      for (var k = face.zoneCount ~/ 2; k >= 1; k--)
        if (2 * k < face.zoneCount) 2 * k / face.zoneCount,
    ];
  }
}

/// The scoring facts verification cross-checks — a read-only view
/// of the domain's own definitions; the calibration path never
/// owns scoring.
class ScoringProfile {
  const ScoringProfile({
    required this.maxValue,
    required this.hasXRing,
    required this.lineBreaker,
    required this.shaftRadiusMm,
  });

  factory ScoringProfile.of(TargetFace face) => ScoringProfile(
    maxValue: face.maxValue,
    hasXRing: face.hasXRing,
    lineBreaker: face.lineBreaker,
    shaftRadiusMm: face.shaftRadiusMm,
  );

  final int maxValue;
  final bool hasXRing;
  final bool lineBreaker;
  final double shaftRadiusMm;
}

/// Execution policy: which producers a face type is eligible for.
/// The data behind the routing the characterization tests pin —
/// multi-spot faces take the sheet-level joint fit and never the
/// single-face proposers; single-spot faces run the arbitrated
/// classical+learned pair in Auto. App-side configuration; no
/// training pipeline imports this.
class CalibrationPolicy {
  const CalibrationPolicy({
    required this.usesSheetFit,
    required this.usesLearnedProposer,
  });

  factory CalibrationPolicy.of(TargetFace face) => CalibrationPolicy(
    usesSheetFit: face.spotCount > 1,
    usesLearnedProposer: face.spotCount == 1,
  );

  /// The sheet-level joint fit owns multi-spot geometry.
  final bool usesSheetFit;

  /// The learned single-face proposer (asset-gated at runtime; a
  /// decline falls through to the classical chain).
  final bool usesLearnedProposer;
}

/// One lookup, all four contracts for a face — the registry v1:
/// contracts derive from the domain face, so every existing face
/// is covered without registration. Faces whose appearance leaves
/// the WA family will key profile overrides here.
class FaceContracts {
  const FaceContracts({
    required this.geometry,
    required this.appearance,
    required this.scoring,
    required this.policy,
  });

  factory FaceContracts.of(TargetFace face) => FaceContracts(
    geometry: FaceGeometry.of(face),
    appearance: FaceAppearanceProfile.of(face),
    scoring: ScoringProfile.of(face),
    policy: CalibrationPolicy.of(face),
  );

  final FaceGeometry geometry;
  final FaceAppearanceProfile appearance;
  final ScoringProfile scoring;
  final CalibrationPolicy policy;
}
