/// In-memory session value types.
///
/// These are the domain shapes the UI operates on; drift tables (added
/// later) map onto them. Pure Dart, no Flutter imports.
library;

/// How an arrow's score was determined (docs/DESIGN.md, "Arrow
/// provenance") — doubles later as a measure of recognizer accuracy.
enum ArrowSource { manual, recognized, corrected }

/// One scored arrow.
///
/// [x], [y] are face-normalized, spot-local coordinates (see [TargetFace]
/// docs) and are null when only a value was recorded (value-picker input,
/// or a recognized arrow the user did not position).
class ScoredArrow {
  const ScoredArrow({
    required this.value,
    this.isX = false,
    this.spot = 0,
    this.x,
    this.y,
    this.source = ArrowSource.manual,
    this.engine,
  });

  /// Points scored; 0 = miss.
  final int value;

  /// Landed in the inner-10 ring — recorded only on faces that have
  /// one (122/80 cm; `TargetFace.hasXRing`), and only meaningful
  /// when value is 10. On compound 60/40 cm faces the small ring is
  /// the 10 itself, so `value == 10` is the marker there.
  final bool isX;

  /// Index of the spot hit on multi-spot faces (0 on single-spot
  /// faces). Coordinates are relative to this spot.
  final int spot;

  final double? x;
  final double? y;
  final ArrowSource source;

  /// Which recognition engine was involved (a `RecognitionEngineId`
  /// name) when [source] is `recognized` or `corrected`; null for
  /// manual arrows. Records the provider behind each arrow so
  /// recognizer accuracy can be compared across engines.
  final String? engine;

  /// Scorecard notation: `X`, `M` or the plain number.
  String get notation => isX ? 'X' : (value == 0 ? 'M' : '$value');

  /// Whether positional (grouping) statistics can use this arrow.
  bool get hasPosition => x != null && y != null;
}

/// World Archery duplicate-spot rule for multi-spot faces: within
/// one end, positioned arrows that share a spot keep only the
/// lowest score — the higher-scoring ones score M. An X ranks
/// above a plain 10, so an X paired with a 10 on one spot is the
/// X that turns M; among equal scores the earliest arrow keeps
/// its value. Unpositioned arrows (value-pad entry, no `x`/`y`)
/// never trigger the rule and pass through unchanged, as does
/// every arrow on a spot no other positioned arrow shares; a
/// single-spot face (`spotCount` <= 1) returns [arrows] as is.
/// So does a **training end** — one carrying more arrows than the
/// face has spots: the rule presumes the competition discipline
/// of one arrow per spot, and only free practice can produce such
/// an end (a chosen count above the spot count, or unlimited
/// stacking), so there every arrow keeps its score, however the
/// arrows share spots. [sameFace] switches to the Book 4 20 cm
/// rule: all scoring arrows share one face, so only the lowest
/// scores. Misses are not in the face and pass through untouched.
///
/// The input is never mutated and penalized copies keep position,
/// spot and provenance — hole tracking and the recognition
/// flywheel see what was actually shot; only the score drops.
/// That is also why undo needs no restore logic: the rule is a
/// pure function of the arrows currently in the end.
List<ScoredArrow> applyDuplicateSpotRule(
  List<ScoredArrow> arrows, {
  required int spotCount,
  bool sameFace = false,
}) {
  // The spot-based rule needs a multi-spot face *and* an end that
  // could still be one arrow per spot: an end past the spot count
  // is a training end (rounds cap multi-spot segments at the spot
  // count, so only free practice produces one) and passes through
  // whole. The 20 cm same-face lane is a ruleset of its own and
  // always applies.
  if (!sameFace && (spotCount <= 1 || arrows.length > spotCount)) {
    return arrows;
  }
  // Index of the arrow that keeps its score, per spot (or for the
  // whole face when [sameFace] is set): the lowest rank wins, ties
  // keep the earliest arrow.
  final keeperPerSpot = <int, int>{};
  for (var i = 0; i < arrows.length; i++) {
    final arrow = arrows[i];
    if (sameFace) {
      // A miss is not "in the face" and must not drag a hit down
      // with it; only scoring arrows compete.
      if (arrow.value == 0) continue;
    } else if (!arrow.hasPosition) {
      continue;
    }
    final key = sameFace ? 0 : arrow.spot;
    final keeper = keeperPerSpot[key];
    if (keeper == null || _scoreRank(arrow) < _scoreRank(arrows[keeper])) {
      keeperPerSpot[key] = i;
    }
  }
  return [
    for (var i = 0; i < arrows.length; i++)
      if ((sameFace && arrows[i].value == 0) ||
          (!sameFace && !arrows[i].hasPosition) ||
          keeperPerSpot[sameFace ? 0 : arrows[i].spot] == i)
        arrows[i]
      else
        ScoredArrow(
          value: 0,
          spot: arrows[i].spot,
          x: arrows[i].x,
          y: arrows[i].y,
          source: arrows[i].source,
          engine: arrows[i].engine,
        ),
  ];
}

/// The paper-scorecard convention (#39): an end's arrows in
/// descending order — value high-to-low, an X above a plain 10,
/// equal values keeping entry order (stable). The whole record
/// moves with the sort — position, spot, provenance, engine id —
/// only the order changes. The duplicate-spot penalty is derived
/// at read time, so sorting by raw value is correct: a penalized
/// arrow keeps its recorded value in the order and renders as M
/// wherever it lands.
///
/// Completed ends are presented and persisted through this order
/// (see `ScoringSession.completedEnds`); ends still in progress
/// keep entry order — the slot-filling rhythm and undo follow the
/// archer's experience, and undo must remove the last-*entered*
/// arrow, which a reordered raw list could not identify.
List<ScoredArrow> scorecardOrder(List<ScoredArrow> arrows) {
  if (arrows.length < 2) return arrows;
  // Dart's List.sort is not stable — carry the entry index so
  // equal ranks keep their original order.
  final ranked = [for (var i = 0; i < arrows.length; i++) (i, arrows[i])]
    ..sort((a, b) {
      final byRank = _scoreRank(b.$2).compareTo(_scoreRank(a.$2));
      return byRank != 0 ? byRank : a.$1.compareTo(b.$1);
    });
  return [for (final entry in ranked) entry.$2];
}

/// Rank for ordering arrows by score: the value doubled with the X
/// bit on top, so an X outranks a plain 10 without ever colliding
/// with a value step.
int _scoreRank(ScoredArrow arrow) => arrow.value * 2 + (arrow.isX ? 1 : 0);

/// One end: a fixed number of arrows shot from the same spot.
class ShootingEnd {
  const ShootingEnd({
    required this.index,
    required this.arrows,
    this.isNewFace = false,
    this.spotCount = 1,
    this.sameFaceLowestOnly = false,
  });

  /// Zero-based position within the session.
  final int index;
  final List<ScoredArrow> arrows;

  /// The physical face was mounted fresh before this end (paper
  /// changed). Hole tracking (see `knownHoles`) resets here. The first
  /// end of a session implicitly starts on a fresh face.
  final bool isNewFace;

  /// Spot count of the face this end was shot on. Above 1, the
  /// duplicate-spot rule shapes this end's scores (see
  /// [effectiveArrows]); ends that are never scored (practice)
  /// are built with the default so the rule cannot touch them.
  final int spotCount;

  /// Whether this end was shot on a single 20 cm field face, where
  /// Book 4 §9.6.2.2 lets only the lowest-scoring arrow count; the
  /// other arrows score M.
  final bool sameFaceLowestOnly;

  /// The end's arrows with the duplicate-spot rule applied —
  /// same length and order as [arrows], so the UI can pair them
  /// slot by slot. Penalized arrows carry `value: 0` (notation M)
  /// with position, spot and provenance intact; [arrows] stays
  /// raw.
  List<ScoredArrow> get effectiveArrows => applyDuplicateSpotRule(
    arrows,
    spotCount: spotCount,
    sameFace: sameFaceLowestOnly,
  );

  int get total => effectiveArrows.fold(0, (sum, arrow) => sum + arrow.value);

  /// Number of inner tens. Xs also count as 10s in [countValue].
  int get xCount => effectiveArrows.where((arrow) => arrow.isX).length;

  /// Number of arrows scoring exactly [value] (an X counts as a 10).
  int countValue(int value) =>
      effectiveArrows.where((arrow) => arrow.value == value).length;

  bool get isComplete => arrows.isNotEmpty;
}

/// Aggregate statistics over a session's ends.
class SessionStats {
  const SessionStats(this.ends);

  final List<ShootingEnd> ends;

  int get endCount => ends.length;

  int get arrowCount => ends.fold(0, (sum, end) => sum + end.arrows.length);

  int get total => ends.fold(0, (sum, end) => sum + end.total);

  int get xCount => ends.fold(0, (sum, end) => sum + end.xCount);

  /// Points per arrow, 0 when nothing has been scored yet.
  double get average => arrowCount == 0 ? 0 : total / arrowCount;

  /// Number of arrows scoring exactly [value] (an X counts as a 10).
  int countValue(int value) =>
      ends.fold(0, (sum, end) => sum + end.countValue(value));

  /// Arrow value counts, value → number of arrows (an X counts as a
  /// 10). Useful for "where am I losing points" distributions.
  Map<int, int> get distribution => {
    for (var value = 0; value <= 10; value++)
      if (countValue(value) > 0) value: countValue(value),
  };
}
