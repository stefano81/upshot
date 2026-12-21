/// Target face geometry and scoring configuration.
///
/// This library is pure Dart: no Flutter imports, so it stays unit
/// testable on the host VM (see docs/DESIGN.md, "Architecture").
library;

import 'dart:math' as math;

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
    this.zoneValues,
    this.hasXRing = true,
    this.xRingZoneFraction = 0.5,
    this.innerTenOnly = false,
    this.spotCount = 1,
    this.spotArrangement = SpotArrangement.vertical,
    this.lineBreaker = true,
    this.shaftRadiusMm = 4.65,
  }) : assert(zoneCount >= 1, 'a face needs at least one scoring zone'),
       assert(maxValue >= 1, 'maxValue must be positive'),
       assert(
         xRingZoneFraction > 0 && xRingZoneFraction <= 1,
         'the X region is a fraction of the innermost zone width',
       );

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

  /// Explicit per-zone score table, innermost zone first — the
  /// exception lane for rulesets whose rings do not step by one:
  /// the Kings of Archery recurve qualification scores the whole
  /// gold as 10 ([10, 10, 8, 7, 6] on a 5-zone spot). Null (every
  /// WA face) keeps the linear `maxValue − zoneIndex` walk.
  ///
  /// Must carry exactly [zoneCount] entries — a const constructor
  /// cannot assert that (no `.length` in constant evaluation), so
  /// the invariant is enforced on the seeded definitions by
  /// `test/domain/rounds_test.dart`.
  final List<int>? zoneValues;

  /// Whether the face has an inner-10 (X) ring — only the 122/80 cm
  /// faces do (Book 2 §7.2.2.1). The 60/40 cm faces and WA field
  /// faces have none; on compound 60/40 cm faces the small ring is
  /// the 10-ring itself, carried by [innerTenOnly] + [maxValue],
  /// not by an X bit (#17).
  final bool hasXRing;

  /// How far the X region extends across the innermost zone, as a
  /// fraction of that zone's width. 0.5 (the default) is the
  /// printed WA ring — the small circle at half the innermost
  /// zone. 1.0 marks the *whole* innermost zone as X: the KOA
  /// recurve ruleset counts both gold rings inside the 10-ring
  /// boundary as X ("X10-X10-10", rulebook v1.6).
  final double xRingZoneFraction;

  /// Compound scoring variant: only the inner 10 (X ring) scores
  /// [maxValue]; the rest of the innermost zone scores one less.
  final bool innerTenOnly;

  /// Number of faces printed on one sheet (1, or 3 for 3-spot indoor
  /// faces — see [spotArrangement]).
  final int spotCount;

  /// How the [spotCount] spots are arranged on the sheet. Arrow
  /// positions are spot-local either way, so scoring is
  /// presentation-agnostic; the printed centimeter layout the
  /// sheet-level calibration fits lives in [sheetSpotCentersCm].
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

  /// The score of zone [zoneIndex] (0 = innermost): the explicit
  /// [zoneValues] entry when the face carries one, otherwise the
  /// linear `maxValue − zoneIndex` walk.
  int zoneValue(int zoneIndex) =>
      zoneValues?[zoneIndex] ?? maxValue - zoneIndex;

  /// The distinct scores a hit can carry, highest first — the value
  /// pad's key set. A face with an explicit [zoneValues] table may
  /// skip numbers (the KOA recurve qualification has no 9), so the
  /// keys come from the table, not from counting down.
  List<int> get scoreValues => zoneValues == null
      ? [for (var v = maxValue; v >= minHitValue; v--) v]
      : (zoneValues!.toSet().toList()..sort((a, b) => b.compareTo(a)));

  /// Radius of the inner-10 (X) region in centimeters —
  /// [xRingZoneFraction] of the innermost zone's width (half of it,
  /// the printed WA ring, by default).
  double get xRingRadiusCm => zoneWidthCm * xRingZoneFraction;

  /// Face radius in centimeters.
  double get radiusCm => diameterCm / 2;

  /// Lowest score a hit can receive (innermost zone minus zoneCount
  /// plus one): 1 on a 10-zone face, 6 on a 5-ring 3-spot, 5 on the
  /// compound 6-ring face. An explicit [zoneValues] table's last
  /// entry wins.
  int get minHitValue => zoneValues?.last ?? maxValue - zoneCount + 1;

  // -- Sheet geometry (#24) ---------------------------------------------

  /// Spot-center spacing on printed multi-spot sheets, in face
  /// radii: the centers sit 2.1 radii apart (≈21 cm between centers
  /// for the 20 cm spots — the spots nearly touch). Pinned from the
  /// 2026-12-18 debug-photo round (triangular-2: centers 450 px
  /// apart at rims 208–212 px, ratio 2.12), not from the rulebook;
  /// adjustable when a photo disagrees.
  static const double sheetSpotSpacingRadii = 2.1;

  /// The printed spot centers in *sheet space*: centimeters, origin
  /// at the spots' centroid, y screen-down (the face-space
  /// convention). Reading order matches the UI's spot indexing —
  /// top→middle→bottom for the vertical column, apex→base left→base
  /// right for the triangle. A single-spot face centers its one
  /// spot at the origin.
  List<(double, double)> get sheetSpotCentersCm {
    final spacing = sheetSpotSpacingRadii * radiusCm;
    if (spotArrangement == SpotArrangement.triangular) {
      final height = spacing * math.sqrt(3) / 2;
      return [
        (0.0, -2 * height / 3), // apex
        (-spacing / 2, height / 3), // base left
        (spacing / 2, height / 3), // base right
      ];
    }
    return [
      for (var i = 0; i < spotCount; i++)
        (0.0, spacing * (i - (spotCount - 1) / 2)),
    ];
  }

  /// The four rim extremes spanning the sheet for manual
  /// calibration: the topmost spot's top, the rightmost spot's
  /// right, the bottommost spot's bottom, the leftmost spot's left
  /// — in the single-spot flow's tap order (top, right, bottom,
  /// left). Spanning the whole sheet instead of one spot is what
  /// conditions the homography (DESIGN.md "Decided"). Each entry
  /// carries the spot it belongs to so the UI can name it; ties
  /// (the triangle's base spots share a row) resolve to the spot
  /// nearest the sheet center, then reading order.
  List<({int spot, double x, double y})> get sheetCalibrationPointsCm {
    final centers = sheetSpotCentersCm;
    final r = radiusCm;
    if (centers.length == 1) {
      return const [
        (spot: 0, x: 0.0, y: -1.0),
        (spot: 0, x: 1.0, y: 0.0),
        (spot: 0, x: 0.0, y: 1.0),
        (spot: 0, x: -1.0, y: 0.0),
      ];
    }
    // The spot owning each extreme: strictly further out on that
    // axis wins; a level tie goes to the spot nearer the sheet
    // center, and an exact tie keeps reading order (strict <).
    final xs = [for (final c in centers) c.$1];
    final ys = [for (final c in centers) c.$2];
    double centerDistance(int i) => math.sqrt(xs[i] * xs[i] + ys[i] * ys[i]);

    var top = 0;
    var right = 0;
    var bottom = 0;
    var left = 0;
    for (var i = 1; i < centers.length; i++) {
      final d = centerDistance(i);
      if (ys[i] < ys[top] || (ys[i] == ys[top] && d < centerDistance(top))) {
        top = i;
      }
      if (xs[i] > xs[right] ||
          (xs[i] == xs[right] && d < centerDistance(right))) {
        right = i;
      }
      if (ys[i] > ys[bottom] ||
          (ys[i] == ys[bottom] && d < centerDistance(bottom))) {
        bottom = i;
      }
      if (xs[i] < xs[left] || (xs[i] == xs[left] && d < centerDistance(left))) {
        left = i;
      }
    }
    return [
      (spot: top, x: xs[top], y: ys[top] - r),
      (spot: right, x: xs[right] + r, y: ys[right]),
      (spot: bottom, x: xs[bottom], y: ys[bottom] + r),
      (spot: left, x: xs[left] - r, y: ys[left]),
    ];
  }

  /// The fraction of the face radius at which colored ink (gold,
  /// red, blue) ends — the zone-color calibration's ink-run
  /// geometry. The WA metric family paints two zones per color with
  /// gold+red+blue innermost: 0.6 on 10-zone faces, 1.0 on the
  /// 5-ring 3-spot and 6-ring compound faces whose ink tiles the
  /// full radius. Field faces (#26) pin their own value when they
  /// land.
  double get inkRunEndRadius =>
      maxValue == 10 ? math.min(zoneCount, 6) / zoneCount : 1.0;

  /// Copy with overridden fields — used for input-time tweaks such as
  /// toggling the line-breaker rule.
  TargetFace copyWith({
    String? id,
    String? name,
    double? diameterCm,
    int? zoneCount,
    int? maxValue,
    List<int>? zoneValues,
    bool? hasXRing,
    double? xRingZoneFraction,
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
    zoneValues: zoneValues ?? this.zoneValues,
    hasXRing: hasXRing ?? this.hasXRing,
    xRingZoneFraction: xRingZoneFraction ?? this.xRingZoneFraction,
    innerTenOnly: innerTenOnly ?? this.innerTenOnly,
    spotCount: spotCount ?? this.spotCount,
    spotArrangement: spotArrangement ?? this.spotArrangement,
    lineBreaker: lineBreaker ?? this.lineBreaker,
    shaftRadiusMm: shaftRadiusMm ?? this.shaftRadiusMm,
  );
}
