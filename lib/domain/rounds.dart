/// Seeded configuration: standard target faces and round definitions.
///
/// These are *config data*, not user data (docs/DESIGN.md): they are
/// versioned with the app and later become rows in the DB seeded on
/// first run.
///
/// NOTE: round structures below follow the World Archery rulebook as
/// understood at implementation time. Before relying on competition
/// mode, verify distances, end counts and face variants against the
/// current official rules — each definition carries its assumptions in
/// the doc comment so discrepancies are easy to audit.
library;

import 'target_face.dart';

/// One stretch of a round shot at a fixed distance on a fixed face,
/// e.g. "12 ends of 6 arrows at 70 m".
class RoundSegment {
  const RoundSegment({
    required this.distanceM,
    required this.face,
    required this.ends,
    required this.arrowsPerEnd,
  });

  final double distanceM;
  final TargetFace face;
  final int ends;
  final int arrowsPerEnd;

  int get arrowCount => ends * arrowsPerEnd;
}

/// A named round: a sequence of [RoundSegment]s. Free practice is the
/// absence of a round definition (a `null` round on the session).
class RoundDefinition {
  const RoundDefinition({
    required this.id,
    required this.name,
    required this.segments,
  });

  /// Stable identifier (DB key for sessions that shoot this round).
  final String id;
  final String name;
  final List<RoundSegment> segments;

  int get arrowCount =>
      segments.fold(0, (sum, segment) => sum + segment.arrowCount);

  /// Total scoring ends across all segments.
  int get totalEnds => segments.fold(0, (sum, segment) => sum + segment.ends);

  /// Completed scoring ends represented by [arrowCount] scoring
  /// arrows. Mirrors the session's segment-aware chunking: a full
  /// segment contributes all its ends, and a partial segment
  /// contributes only its full ends. Used by history to show an
  /// ended round's progress without loading every arrow.
  int completedEndsForArrowCount(int arrowCount) {
    var remaining = arrowCount;
    var completed = 0;
    for (final segment in segments) {
      if (remaining >= segment.arrowCount) {
        completed += segment.ends;
        remaining -= segment.arrowCount;
        continue;
      }
      if (remaining <= 0) return completed;
      return completed + remaining ~/ segment.arrowsPerEnd;
    }
    return completed;
  }

  /// Highest achievable total (10 per arrow on all metric faces;
  /// derived per segment so future field faces with maxValue 6 are
  /// correct too).
  int get maxScore => segments.fold(
    0,
    (sum, segment) => sum + segment.face.maxValue * segment.arrowCount,
  );
}

// ---------------------------------------------------------------------------
// Standard faces
// ---------------------------------------------------------------------------

/// Outdoor metric face, 10 zones (10..1), X ring, equal ring widths.
const TargetFace metricFace122 = TargetFace(
  id: 'wa-122',
  name: 'WA 122 cm (10-zone)',
  diameterCm: 122,
  zoneCount: 10,
);

const TargetFace metricFace80 = TargetFace(
  id: 'wa-80',
  name: 'WA 80 cm (10-zone)',
  diameterCm: 80,
  zoneCount: 10,
);

/// No X ring: the inner 10 exists only on 122/80 cm faces (Book 2
/// §7.2.2.1); short-distance countback is 10s then 9s (#17, #19).
const TargetFace metricFace60 = TargetFace(
  id: 'wa-60',
  name: 'WA 60 cm (10-zone)',
  diameterCm: 60,
  zoneCount: 10,
  hasXRing: false,
);

/// Indoor single 40 cm face, 10 zones.
const TargetFace face40Single = TargetFace(
  id: 'wa-40',
  name: 'WA 40 cm (10-zone)',
  diameterCm: 40,
  zoneCount: 10,
  hasXRing: false,
);

/// Indoor vertical 3-spot: three 5-ring spots on one 40 cm-class
/// sheet (Book 3 §12.2.2.2, Book 2 §7.2.2.1). Each spot scores
/// 10..6 with 2 cm ring widths — "any arrow missing the outermost
/// blue 6-zone will be scored as a miss" — so [diameterCm] is the
/// *printed spot* diameter (20 cm) and normalized 1.0 is the spot
/// radius of 10 cm (#16).
const TargetFace face40Triple = TargetFace(
  id: 'wa-40-3spot',
  name: 'WA 40 cm vertical 3-spot',
  diameterCm: 20,
  zoneCount: 5,
  spotCount: 3,
  hasXRing: false,
);

/// Indoor 3-spot with compound scoring: the inner 10 (2 cm ring)
/// scores 10, the rest of the gold scores 9, rings 8..6 beyond.
/// The compound small ring is the 10-ring itself (Book 2
/// §7.2.2.3), not an X: the inner 10 scores 10, the rest of the
/// gold 9, and `value` alone separates them — the countback's
/// "number of 10s" is countValue(10) (#17, #19).
const TargetFace face40TripleCompound = TargetFace(
  id: 'wa-40-3spot-compound',
  name: 'WA 40 cm vertical 3-spot (compound)',
  diameterCm: 20,
  zoneCount: 5,
  spotCount: 3,
  innerTenOnly: true,
  hasXRing: false,
);

/// Indoor triangular 3-spot: the same spot model as [face40Triple],
/// the spots at the vertices of an equilateral triangle — one at
/// the apex above two at the base — equally legal per the
/// 2026-12-17 rulebook pass.
const TargetFace face40TripleTriangle = TargetFace(
  id: 'wa-40-3spot-triangular',
  name: 'WA 40 cm triangular 3-spot',
  diameterCm: 20,
  zoneCount: 5,
  spotCount: 3,
  spotArrangement: SpotArrangement.triangular,
  hasXRing: false,
);

/// Outdoor compound face: the WA 80 cm 6-ring (Book 2 §7.2.2.1 —
/// the 80 cm face with zones 1–4 removed), rings 10..5 of equal
/// 4 cm width, X ring 4 cm in diameter, printed diameter 48 cm
/// (§7.2.2.3 tolerance table). Replaces the retired 122 cm 6-zone
/// face (#15): normalized zone fractions are identical, so scores
/// are unchanged — only the physical scale (cm stats, calibration,
/// line-breaker fraction) is corrected.
const TargetFace compoundFace80 = TargetFace(
  id: 'wa-80-6ring',
  name: 'WA 80 cm 6-ring (compound)',
  diameterCm: 48,
  zoneCount: 6,
);

/// Id of the retired 122 cm 6-zone compound face (pre-#15 seeded
/// definition). Kept as a [faceById] alias: sessions and run
/// records persisted before 2026-12-17 carry it, and their
/// normalized geometry is identical to the 80 cm 6-ring face.
const String retiredCompoundFace122Id = 'wa-122-6zone';

// ---------------------------------------------------------------------------
// Kings of Archery faces
//
// The JVD Open / Kings of Archery series (rulebook v1.6) shoots an
// IFAA-Vegas-style 3-spot at 18 m — the same printed geometry as
// the WA vertical 3-spot — under its own scoring rules, which vary
// by division and stage. The qualification rulesets are below;
// the finals/Joker formats are match play and stay unmodeled (the
// triangular finals face for free practice is [face40TripleTriangle]).
// ---------------------------------------------------------------------------

/// KOA compound qualification: X and the 10-ring both score 10,
/// the outer gold 9 ("X10-10-9") — the Vegas-round scoring. Recurve
/// finals scoring is the same face. WA geometry, so photo scoring
/// and calibration carry over unchanged.
const TargetFace koaFace3SpotCompound = TargetFace(
  id: 'koa-3spot-compound',
  name: 'KOA 3-spot (compound qualification)',
  diameterCm: 20,
  zoneCount: 5,
  hasXRing: true,
);

/// KOA recurve/barebow qualification: the *complete* yellow scores
/// 10 ("X10-X10-10") — a per-zone value table, because no linear
/// walk expresses two adjacent zones scoring the same. The two
/// innermost rings both count as X (their tiebreak criterion), so
/// the X region spans the whole 10-ring, not just the small
/// printed ring. Barebow shoots the same ruleset.
const TargetFace koaFace3SpotRecurve = TargetFace(
  id: 'koa-3spot-recurve',
  name: 'KOA 3-spot (recurve/barebow qualification)',
  diameterCm: 20,
  zoneCount: 5,
  zoneValues: [10, 10, 8, 7, 6],
  hasXRing: true,
  xRingZoneFraction: 1.0,
);

/// KOA barebow option: a single 40 cm face "with scoring rings
/// from 1 to x" for qualification — WA geometry plus the X ring,
/// linear values. Not a round of its own; free practice picks it.
const TargetFace koaFace40Single = TargetFace(
  id: 'koa-40-single',
  name: 'KOA 40 cm single (barebow option)',
  diameterCm: 40,
  zoneCount: 10,
  hasXRing: true,
);

/// WA field face, 80 cm (Book 4 §9.6): six scoring zones, 6..1, no
/// X ring. Unlike the metric family the zones are not equal-width —
/// the two yellow zones are half as wide as the four black bands —
/// so the geometry is pinned by explicit outer radii. The first
/// 20% of the radius is yellow ink (zones 6 and 5).
const TargetFace fieldFace80 = TargetFace(
  id: 'wa-field-80',
  name: 'WA field 80 cm',
  diameterCm: 80,
  zoneCount: 6,
  maxValue: 6,
  hasXRing: false,
  zoneOuterRadiiCm: [4, 8, 16, 24, 32, 40],
  inkRunEndRadiusOverride: 0.2,
);

/// WA field face, 60 cm — the 80 cm geometry scaled by 0.75.
const TargetFace fieldFace60 = TargetFace(
  id: 'wa-field-60',
  name: 'WA field 60 cm',
  diameterCm: 60,
  zoneCount: 6,
  maxValue: 6,
  hasXRing: false,
  zoneOuterRadiiCm: [3, 6, 12, 18, 24, 30],
  inkRunEndRadiusOverride: 0.2,
);

/// WA field face, 40 cm — the 80 cm geometry scaled by 0.5.
const TargetFace fieldFace40 = TargetFace(
  id: 'wa-field-40',
  name: 'WA field 40 cm',
  diameterCm: 40,
  zoneCount: 6,
  maxValue: 6,
  hasXRing: false,
  zoneOuterRadiiCm: [2, 4, 8, 12, 16, 20],
  inkRunEndRadiusOverride: 0.2,
);

/// WA field face, 20 cm — one face may take several arrows and
/// Book 4 §9.6.2.2 scores only the lowest of them (the others are
/// misses). Single-spot, so the duplicate-spot machinery runs in
/// its same-face mode.
const TargetFace fieldFace20 = TargetFace(
  id: 'wa-field-20',
  name: 'WA field 20 cm',
  diameterCm: 20,
  zoneCount: 6,
  maxValue: 6,
  hasXRing: false,
  zoneOuterRadiiCm: [1, 2, 4, 6, 8, 10],
  sameFaceLowestOnly: true,
  inkRunEndRadiusOverride: 0.2,
);

// 3D faces are out of scope for now.

// ---------------------------------------------------------------------------
// Blank bale faces
//
// Tuning and form work (#193): a bale with no rings, one aiming
// point at the center. Arrows record position only — scoreArrow
// scores them 0 — and the grouping statistics become the readout
// (bare-shaft tuning, plunger/rest adjustment, form drills). The
// diameters mirror the metric face family so the same distances
// have comparable reference circles.
// ---------------------------------------------------------------------------

/// Blank bale, 122 cm reference circle.
const TargetFace blankBale122 = TargetFace(
  id: 'blank-bale-122',
  name: 'Blank bale 122 cm',
  diameterCm: 122,
  zoneCount: 1,
  maxValue: 1,
  hasXRing: false,
  blankBale: true,
);

/// Blank bale, 80 cm reference circle.
const TargetFace blankBale80 = TargetFace(
  id: 'blank-bale-80',
  name: 'Blank bale 80 cm',
  diameterCm: 80,
  zoneCount: 1,
  maxValue: 1,
  hasXRing: false,
  blankBale: true,
);

/// Blank bale, 60 cm reference circle.
const TargetFace blankBale60 = TargetFace(
  id: 'blank-bale-60',
  name: 'Blank bale 60 cm',
  diameterCm: 60,
  zoneCount: 1,
  maxValue: 1,
  hasXRing: false,
  blankBale: true,
);

/// Blank bale, 40 cm reference circle.
const TargetFace blankBale40 = TargetFace(
  id: 'blank-bale-40',
  name: 'Blank bale 40 cm',
  diameterCm: 40,
  zoneCount: 1,
  maxValue: 1,
  hasXRing: false,
  blankBale: true,
);

/// The blank bale faces, for the tuning-session picker. They also
/// ride [standardFaces] so persisted sessions restore by id, but
/// the scoring-face pickers list ringed faces explicitly and never
/// offer them.
const List<TargetFace> blankBaleFaces = [
  blankBale122,
  blankBale80,
  blankBale60,
  blankBale40,
];

// ---------------------------------------------------------------------------
// Standard rounds
// ---------------------------------------------------------------------------

/// WA 720 outdoor round, recurve: 72 arrows (12 ends of 6) at 70 m.
const RoundDefinition wa720Recurve = RoundDefinition(
  id: 'wa-720-recurve',
  name: 'WA 720 — Recurve 70 m',
  segments: [
    RoundSegment(distanceM: 70, face: metricFace122, ends: 12, arrowsPerEnd: 6),
  ],
);

/// WA 720 outdoor round, compound: 72 arrows at 50 m on the 80 cm
/// 6-ring face — 24 ends of 3, the international structure (#18:
/// each archer on their own face, 3–4 per butt, Book 2 §7.2.3, so
/// all archers shoot simultaneously). The rulebook fixes only
/// "ends of three or six" (Book 3 §10.1); clubs running 6-arrow
/// ends use free practice, whose arrows-per-end is configurable.
const RoundDefinition wa720Compound = RoundDefinition(
  id: 'wa-720-compound',
  name: 'WA 720 — Compound 50 m',
  segments: [
    RoundSegment(
      distanceM: 50,
      face: compoundFace80,
      ends: 24,
      arrowsPerEnd: 3,
    ),
  ],
);

/// WA 720 outdoor round, barebow: 72 arrows at 50 m on the 10-zone face.
const RoundDefinition wa720Barebow = RoundDefinition(
  id: 'wa-720-barebow',
  name: 'WA 720 — Barebow 50 m',
  segments: [
    RoundSegment(distanceM: 50, face: metricFace122, ends: 12, arrowsPerEnd: 6),
  ],
);

/// WA indoor round, recurve/barebow: 60 arrows (20 ends of 3) at 18 m
/// on the vertical 3-spot. Club-level single-face 40 cm is a free
/// choice, not a separate round.
const RoundDefinition wa18mRecurve = RoundDefinition(
  id: 'wa-18m-recurve',
  name: 'WA Indoor 18 m — Recurve',
  segments: [
    RoundSegment(distanceM: 18, face: face40Triple, ends: 20, arrowsPerEnd: 3),
  ],
);

/// WA indoor round, compound: 60 arrows at 18 m, inner-10-only scoring.
const RoundDefinition wa18mCompound = RoundDefinition(
  id: 'wa-18m-compound',
  name: 'WA Indoor 18 m — Compound',
  segments: [
    RoundSegment(
      distanceM: 18,
      face: face40TripleCompound,
      ends: 20,
      arrowsPerEnd: 3,
    ),
  ],
);

/// KOA qualification, recurve: 30 arrows (10 ends of 3) — one
/// competition session; the event's 900 is three of these. Max 300
/// ("Vegas 300").
const RoundDefinition koa30Recurve = RoundDefinition(
  id: 'koa-30-recurve',
  name: 'Kings of Archery 30 — Recurve',
  segments: [
    RoundSegment(
      distanceM: 18,
      face: koaFace3SpotRecurve,
      ends: 10,
      arrowsPerEnd: 3,
    ),
  ],
);

/// KOA qualification, barebow: the same ruleset as recurve (the
/// division differs, the face and scoring do not).
const RoundDefinition koa30Barebow = RoundDefinition(
  id: 'koa-30-barebow',
  name: 'Kings of Archery 30 — Barebow',
  segments: [
    RoundSegment(
      distanceM: 18,
      face: koaFace3SpotRecurve,
      ends: 10,
      arrowsPerEnd: 3,
    ),
  ],
);

/// KOA qualification, compound: 30 arrows on the Vegas-scoring
/// 3-spot (X and 10-ring both 10, outer gold 9).
const RoundDefinition koa30Compound = RoundDefinition(
  id: 'koa-30-compound',
  name: 'Kings of Archery 30 — Compound',
  segments: [
    RoundSegment(
      distanceM: 18,
      face: koaFace3SpotCompound,
      ends: 10,
      arrowsPerEnd: 3,
    ),
  ],
);

/// All seeded rounds, for pickers and validation.
const List<RoundDefinition> standardRounds = [
  wa720Recurve,
  wa720Compound,
  wa720Barebow,
  wa18mRecurve,
  wa18mCompound,
  koa30Recurve,
  koa30Barebow,
  koa30Compound,
];

/// All standard faces, for id lookups (the scoring-face pickers
/// list their own subsets). Includes the blank bale faces — a
/// persisted tuning session restores by face id like any other.
const List<TargetFace> standardFaces = [
  metricFace122,
  metricFace80,
  metricFace60,
  face40Single,
  face40Triple,
  face40TripleCompound,
  face40TripleTriangle,
  compoundFace80,
  koaFace3SpotCompound,
  koaFace3SpotRecurve,
  koaFace40Single,
  fieldFace80,
  fieldFace60,
  fieldFace40,
  fieldFace20,
  blankBale122,
  blankBale80,
  blankBale60,
  blankBale40,
];

/// Round lookup by stable id (persistence restore path).
RoundDefinition? roundById(String? id) {
  if (id == null) return null;
  for (final round in standardRounds) {
    if (round.id == id) return round;
  }
  return null;
}

/// The segment containing a global scoring-end index. Used by
/// persistence and summaries, which must resolve an end's face
/// without knowing the session's current cursor.
RoundSegment roundSegmentForEnd(RoundDefinition round, int endIndex) {
  var remaining = endIndex;
  for (final segment in round.segments) {
    if (remaining < segment.ends) return segment;
    remaining -= segment.ends;
  }
  return round.segments.last;
}

/// Face lookup by stable id (persistence restore path).
TargetFace? faceById(String? id) {
  if (id == null) return null;
  // Pre-#15 persisted ids restore onto the replacement face.
  if (id == retiredCompoundFace122Id) return compoundFace80;
  for (final face in standardFaces) {
    if (face.id == id) return face;
  }
  return null;
}
