/// Target face geometry and scoring configuration.
///
/// This library is pure Dart: no Flutter imports, so it stays unit
/// testable on the host VM (see docs/DESIGN.md, "Architecture").
library;

/// How multiple spots are arranged on one printed sheet.
enum SpotArrangement {
  /// Spots stacked in a vertical column (WA vertical 3-spot).
  vertical,

  /// Spots at the vertices of an equilateral triangle: one at the
  /// apex above two at the base, the apex above the base midpoint
  /// (WA triangular 3-spot).
  triangular,
}

/// A concentric-ring target face (WA metric style).
///
/// All geometry is derived from two numbers — [diameterCm] and
/// [zoneCount] — because WA metric faces are rings of *equal* radial
/// width tiling the full face radius:
///
/// - 10-zone faces score 10..1 (122/80/60/40 cm metric faces),
/// - the compound outdoor face has 6 zones scoring 10..5,
/// - 3-spot faces have 5 zones per spot scoring 10..6 (Book 3
///   §12.2.2.2 — an arrow outside the 6-ring is a miss),
/// - WA field faces (6..1, no X ring) will use [maxValue] 6.
///
/// ## Coordinates
///
/// Arrow positions are *face-normalized*: `(0, 0)` is the center of the
/// individual spot and `1.0` is that spot's radius, i.e. one unit equals
/// the face radius. This makes arrow data directly comparable across
/// face sizes and distances (a tap at 0.5 means "halfway to the edge"
/// everywhere). For multi-spot faces ([spotCount] > 1) coordinates are
/// always relative to the spot that was hit, never the whole sheet.
class TargetFace {
  const TargetFace({
    required this.id,
    required this.name,
    required this.diameterCm,
    required this.zoneCount,
    this.maxValue = 10,
    this.hasXRing = true,
    this.innerTenOnly = false,
    this.spotCount = 1,
    this.spotArrangement = SpotArrangement.vertical,
    this.lineBreaker = true,
    this.shaftRadiusMm = 4.65,
  }) : assert(zoneCount >= 1, 'a face needs at least one scoring zone'),
       assert(maxValue >= 1, 'maxValue must be positive');

  /// Stable identifier (used by round definitions and, later, the DB).
  final String id;

  /// Human-readable name.
  final String name;

  /// Face diameter in centimeters (122, 80, 60, 40, ...). On
  /// multi-spot faces this is the *printed spot* diameter (20 on
  /// the 40 cm triples) — all derived geometry is per spot.
  final double diameterCm;

  /// Number of equal-width scoring zones.
  final int zoneCount;

  /// Score of the innermost zone (10 for metric faces, 6 for field).
  final int maxValue;

  /// Whether the face has an inner-10 (X) ring — only the 122/80 cm
  /// faces do (Book 2 §7.2.2.1). The 60/40 cm faces and WA field
  /// faces have none; on compound 60/40 cm faces the small ring is
  /// the 10-ring itself, carried by [innerTenOnly] + [maxValue],
  /// not by an X bit (#17).
  final bool hasXRing;

  /// Compound scoring variant: only the inner 10 (X ring) scores
  /// [maxValue]; the rest of the innermost zone scores one less.
  final bool innerTenOnly;

  /// Number of faces printed on one sheet (1, or 3 for 3-spot indoor
  /// faces — see [spotArrangement]).
  final int spotCount;

  /// How the [spotCount] spots are arranged on the sheet. Arrow
  /// positions are spot-local either way, so this is presentation
  /// geometry (the painted face and its tap regions); the printed
  /// centimeter offsets between spot centers are #24's sheet-level
  /// calibration data, not modeled yet.
  final SpotArrangement spotArrangement;

  /// Whether *line breakers* score the higher value: per WA rules, an
  /// arrow shaft touching a scoring-zone line is awarded the higher
  /// score. Disable for strict center-of-point scoring (e.g. honest
  /// training mode). When enabled, [shaftRadiusMm] is subtracted from
  /// the radial distance before the zone lookup.
  final bool lineBreaker;

  /// Arrow shaft radius in millimeters, used by the [lineBreaker] rule.
  /// Default is the maximum legal shaft radius (9.3 mm diameter).
  final double shaftRadiusMm;

  /// Radial width of one scoring zone, in centimeters.
  double get zoneWidthCm => diameterCm / (2 * zoneCount);

  /// Radius of the inner-10 (X) ring in centimeters — half the
  /// innermost zone's width, matching printed WA faces.
  double get xRingRadiusCm => zoneWidthCm / 2;

  /// Face radius in centimeters.
  double get radiusCm => diameterCm / 2;

  /// Lowest score a hit can receive (innermost zone minus zoneCount
  /// plus one): 1 on a 10-zone face, 6 on a 5-ring 3-spot, 5 on the
  /// compound 6-ring face.
  int get minHitValue => maxValue - zoneCount + 1;

  /// Copy with overridden fields — used for input-time tweaks such as
  /// toggling the line-breaker rule.
  TargetFace copyWith({
    String? id,
    String? name,
    double? diameterCm,
    int? zoneCount,
    int? maxValue,
    bool? hasXRing,
    bool? innerTenOnly,
    int? spotCount,
    SpotArrangement? spotArrangement,
    bool? lineBreaker,
    double? shaftRadiusMm,
  }) => TargetFace(
    id: id ?? this.id,
    name: name ?? this.name,
    diameterCm: diameterCm ?? this.diameterCm,
    zoneCount: zoneCount ?? this.zoneCount,
    maxValue: maxValue ?? this.maxValue,
    hasXRing: hasXRing ?? this.hasXRing,
    innerTenOnly: innerTenOnly ?? this.innerTenOnly,
    spotCount: spotCount ?? this.spotCount,
    spotArrangement: spotArrangement ?? this.spotArrangement,
    lineBreaker: lineBreaker ?? this.lineBreaker,
    shaftRadiusMm: shaftRadiusMm ?? this.shaftRadiusMm,
  );
}
