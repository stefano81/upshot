/// The live, in-progress session.
library;

import 'dart:math' as math;

import 'equipment.dart';
import 'rounds.dart';
import 'session.dart';
import 'target_face.dart';

/// Where a session currently is.
enum SessionPhase {
  /// Practice ends before the scoring round; arrows are recorded but
  /// never scored.
  practice,

  /// The scoring round (or free practice).
  scoring,

  /// The session is closed: every arrow of the round was scored, or
  /// the shooter explicitly ended it (#164). The summary view
  /// distinguishes the two.
  complete,
}

/// One end of a session, annotated with its phase and face-change
/// marker — the shared shape behind hole tracking and persistence.
class EndRecord {
  const EndRecord({
    required this.end,
    required this.isPractice,
    required this.isNewFace,
  });

  final ShootingEnd end;
  final bool isPractice;
  final bool isNewFace;
}

/// What a free-practice session declares at setup: the face, the
/// distance, and the end discipline (#106) — a count ([arrowsPerEnd]
/// 1–12, the end filling and auto-advancing as in a round) or
/// unlimited (null: however many arrows the end really had,
/// closed by a Next press).
class FreePracticeSpec {
  const FreePracticeSpec({
    required this.distanceM,
    required this.face,
    this.arrowsPerEnd,
  });

  final double distanceM;
  final TargetFace face;

  /// Arrows per end when the shooter picked a count; null for
  /// unlimited — ends as user-declared boundaries.
  final int? arrowsPerEnd;
}

/// An in-progress scoring session.
///
/// Arrows are kept in flat lists per phase; ends are derived by
/// chunking them. Rounds, their practice phase, and free practice
/// under a chosen count chunk by that count — auto-advance falls
/// out of the arithmetic (when the current chunk is full, the next
/// arrow naturally starts a new end) — while free practice in the
/// **unlimited** setting (#106) chunks by user-declared ends:
/// however many arrows the end really had, closed by an explicit
/// [declareEnd] call, their lengths carried in [freeEndLengths].
/// Undo naturally crosses end boundaries *within a phase* in both
/// regimes. The practice→scoring boundary, though, is only ever
/// crossed by an explicit [beginScoring] call: practice ends never
/// flow into the round score, not even when the configured
/// practice end count is exhausted.
///
/// Practice arrows are recorded (they leave holes — they matter for
/// hole subtraction once photo scoring exists) but excluded from
/// [stats] and round completion.
///
/// The scorecard order (#39): completed ends present and persist
/// their arrows high-to-low (see [scorecardOrder]) — everything
/// derived from them reads like the paper scorecard — while the
/// raw flat lists keep entry order, because that is what undo
/// pops (the last-*entered* arrow) and what the in-progress end's
/// slot-filling rhythm follows.
///
/// Multi-segment rounds (distance/face changes mid-round) are
/// supported: the scoring arrow count derives the current segment,
/// and end indices stay global across the whole round.
class ScoringSession {
  const ScoringSession._({
    required this.id,
    required this.startedAt,
    required this.round,
    this.freeSpec,
    this.equipment,
    this.practiceEndsTotal = 0,
    this.practiceArrowsPerEnd = 3,
    this.practiceArrows = const [],
    this.scoringStarted = false,
    this.faceChangedAfterPractice = true,
    this.lineBreaker = true,
    this.xRing,
    this.autoBeginScoring = false,
    this.newFaceFromEnd,
    this.arrows = const [],
    this.freeEndLengths = const [],
    this.ended = false,
  }) : assert(
         (round == null) != (freeSpec == null),
         'exactly one of round or freeSpec must be set',
       );

  factory ScoringSession.forRound(
    RoundDefinition round, {
    required String id,
    EquipmentProfile? equipment,
    int practiceEnds = 0,
    int practiceArrowsPerEnd = 3,
    bool lineBreaker = true,
    bool? xRing,
    bool autoBeginScoring = false,
    DateTime? startedAt,
  }) => ScoringSession._(
    id: id,
    startedAt: startedAt ?? DateTime.now(),
    round: round,
    equipment: equipment,
    practiceEndsTotal: practiceEnds,
    practiceArrowsPerEnd: practiceArrowsPerEnd,
    // A round with no practice ends is scoring from the first
    // arrow — there is no practice→scoring boundary to cross, so
    // the flag starts true (history labels such rounds
    // "incomplete", not "practice only"; #105 tripped over the
    // mislabel).
    scoringStarted: practiceEnds == 0,
    lineBreaker: lineBreaker,
    xRing: xRing,
    autoBeginScoring: autoBeginScoring,
  );

  /// Free practice is scoring from the first arrow; it has no practice
  /// phase of its own.
  factory ScoringSession.forFreePractice(
    FreePracticeSpec spec, {
    required String id,
    EquipmentProfile? equipment,
    bool lineBreaker = true,
    bool? xRing,
    DateTime? startedAt,
  }) => ScoringSession._(
    id: id,
    startedAt: startedAt ?? DateTime.now(),
    round: null,
    freeSpec: spec,
    equipment: equipment,
    lineBreaker: lineBreaker,
    xRing: xRing,
    scoringStarted: true,
  );

  /// Rebuilds a session from persisted state (repository load path).
  factory ScoringSession.restore({
    required String id,
    required DateTime startedAt,
    RoundDefinition? round,
    FreePracticeSpec? freeSpec,
    EquipmentProfile? equipment,
    int practiceEndsTotal = 0,
    int practiceArrowsPerEnd = 3,
    List<ScoredArrow> practiceArrows = const [],
    bool scoringStarted = false,
    bool faceChangedAfterPractice = true,
    bool lineBreaker = true,
    bool? xRing,
    bool autoBeginScoring = false,
    int? newFaceFromEnd,
    List<ScoredArrow> arrows = const [],
    List<int> freeEndLengths = const [],
    bool ended = false,
  }) => ScoringSession._(
    id: id,
    startedAt: startedAt,
    round: round,
    freeSpec: freeSpec,
    equipment: equipment,
    practiceEndsTotal: practiceEndsTotal,
    practiceArrowsPerEnd: practiceArrowsPerEnd,
    practiceArrows: practiceArrows,
    scoringStarted: scoringStarted,
    faceChangedAfterPractice: faceChangedAfterPractice,
    lineBreaker: lineBreaker,
    xRing: xRing,
    autoBeginScoring: autoBeginScoring,
    newFaceFromEnd: newFaceFromEnd,
    arrows: arrows,
    freeEndLengths: freeEndLengths,
    ended: ended,
  );

  /// Stable identity (UUID), sync-friendly per docs/DESIGN.md.
  final String id;

  /// When the session was started (trends and history ordering).
  final DateTime startedAt;

  final RoundDefinition? round;
  final FreePracticeSpec? freeSpec;

  /// Equipment this session is tagged with (optional).
  final EquipmentProfile? equipment;

  /// Configured number of practice ends before the round (0 = none).
  /// Guidance, not a cap: an extra practice end is allowed.
  final int practiceEndsTotal;

  /// Arrows per practice end (commonly 3, sometimes more).
  final int practiceArrowsPerEnd;

  /// Arrows shot during practice — recorded, never scored.
  final List<ScoredArrow> practiceArrows;

  /// Whether the transition into scoring has happened.
  final bool scoringStarted;

  /// Whether the shooter explicitly ended the session before its
  /// natural completion (#164). An ended session is final: it stays
  /// readable in history and statistics, but cannot be resumed or
  /// modified. Distinct from [isComplete], which means every arrow
  /// of the round was shot.
  final bool ended;

  /// Whether the faces were changed after practice; decides whether
  /// practice holes stay known holes (see [endsForHoleTracking]).
  final bool faceChangedAfterPractice;

  /// Whether line-breaker scoring applies (WA rules: a shaft
  /// touching a line scores the higher value; see
  /// [TargetFace.lineBreaker]). Chosen when the session is created
  /// and immutable after — a scoring rule is session state, not a
  /// UI preference, so resuming preserves it and one round never
  /// mixes rules across ends.
  final bool lineBreaker;

  /// Whether the X (inner-10) ring scores on this session's face.
  ///
  /// WA prints the ring only on the 122/80 cm faces (#17), but other
  /// rulesets count inner tens on the short faces too — Vegas-style
  /// events (Kings of Archery et al.) score X at 18 m. The toggle is
  /// chosen when the session is created and immutable after, like
  /// [lineBreaker]: null follows the face's own ring (the pre-override
  /// rows and any caller that does not care), a concrete value is the
  /// shooter's ruleset. Read it through [hasXRing], never directly.
  final bool? xRing;

  /// Whether the faces-changed confirm fires by itself when the last
  /// configured practice end completes (#77) — the same explicit
  /// [beginScoring] boundary as the button, minus the navigation.
  /// Fixed at creation, like [lineBreaker]: a flow preference, not a
  /// scoring rule — it changes nothing scored, so it never rides the
  /// run record. Dismissing the auto-fired dialog keeps practicing;
  /// the manual button stays for every later crossing.
  final bool autoBeginScoring;

  /// The X rule this session scores under: the override when set,
  /// otherwise the face's own ring.
  bool get hasXRing => xRing ?? face.hasXRing;

  /// Scoring arrows of the round (or all arrows, for free practice).
  final List<ScoredArrow> arrows;

  /// The unlimited setting's declared end boundaries (#106): one
  /// length per completed end, in shooting order — the ends the
  /// archer closed with a Next press, however many arrows each
  /// really had. Populated only when [arrowsPerEnd] is null; an
  /// empty list with arrows present is an unlimited session
  /// mid-end.
  final List<int> freeEndLengths;

  /// How many arrows sit in free practice's completed ends — the
  /// offset [currentEndArrows] starts from.
  int get _declaredArrows =>
      freeEndLengths.fold(0, (sum, length) => sum + length);

  // -- Phase ---------------------------------------------------------------

  bool get hasPractice => practiceEndsTotal > 0 && round != null;

  bool get inPractice => hasPractice && !scoringStarted;

  SessionPhase get phase {
    // Ended is a closed, read-only state even when the round is
    // incomplete; the summary view handles both closed states.
    if (ended || isComplete) return SessionPhase.complete;
    if (inPractice) return SessionPhase.practice;
    return SessionPhase.scoring;
  }

  // -- Round geometry -------------------------------------------------------

  RoundSegment get _segment {
    if (round == null) {
      throw StateError('free practice has no segments');
    }
    return round!.segments[currentSegmentIndex];
  }

  /// The segment containing the next scoring arrow. Derived from
  /// the scoring arrow count, so undo across a segment boundary
  /// naturally moves back to the previous segment.
  int get currentSegmentIndex {
    if (round == null) return 0;
    var remaining = arrows.length;
    for (var i = 0; i < round!.segments.length; i++) {
      final count = round!.segments[i].arrowCount;
      if (remaining < count) return i;
      remaining -= count;
    }
    return round!.segments.length - 1;
  }

  /// Number of segments in the round; free practice is one.
  int get segmentCount => round?.segments.length ?? 1;

  /// The first scoring end of [segmentIndex] in global end indices.
  int segmentStartEnd(int segmentIndex) {
    if (round == null) return 0;
    var ends = 0;
    for (var i = 0; i < segmentIndex; i++) {
      ends += round!.segments[i].ends;
    }
    return ends;
  }

  /// The face a global scoring-end index was shot on.
  TargetFace faceForEnd(int endIndex) => round == null
      ? freeSpec!.face
      : roundSegmentForEnd(round!, endIndex).face;

  /// Whether [endIndex] was shot on a 20 cm field face applying the
  /// Book 4 same-face lowest-arrow rule.
  bool sameFaceLowestOnlyForEnd(int endIndex) =>
      faceForEnd(endIndex).sameFaceLowestOnly;

  /// The distance a global scoring-end index was shot at.
  double distanceForEnd(int endIndex) => round == null
      ? freeSpec!.distanceM
      : roundSegmentForEnd(round!, endIndex).distanceM;

  /// Arrows per end for a global scoring-end index.
  int? arrowsPerEndForEnd(int endIndex) => round == null
      ? arrowsPerEnd
      : roundSegmentForEnd(round!, endIndex).arrowsPerEnd;

  /// Arrows shot in [segmentIndex], in entry order. Free practice
  /// has one segment.
  List<ScoredArrow> arrowsForSegment(int segmentIndex) {
    if (round == null) return segmentIndex == 0 ? arrows : const [];
    final start = round!.segments
        .take(segmentIndex)
        .fold(0, (sum, segment) => sum + segment.arrowCount);
    final end = start + round!.segments[segmentIndex].arrowCount;
    if (start >= arrows.length) return const [];
    return arrows.sublist(start, math.min(end, arrows.length));
  }

  /// Stats for one segment's scoring ends, including its partial
  /// current end. Free practice has one segment.
  SessionStats statsForSegment(int segmentIndex) {
    if (round == null) {
      return segmentIndex == 0 ? stats : const SessionStats([]);
    }
    final startEnd = segmentStartEnd(segmentIndex);
    final segment = round!.segments[segmentIndex];
    final ends = <ShootingEnd>[];
    for (var local = 0; local < segment.ends; local++) {
      final global = startEnd + local;
      if (global >= completedEndCount) break;
      ends.add(
        _scoringEnd(index: global, arrows: scorecardOrder(_endSlice(global))),
      );
    }
    if (currentSegmentIndex == segmentIndex) {
      final partial = currentEndArrows;
      if (partial.isNotEmpty) {
        ends.add(_scoringEnd(index: startEnd + ends.length, arrows: partial));
      }
    }
    return SessionStats(ends);
  }

  /// The X rule for [segmentIndex]'s face (the session override
  /// still wins).
  bool hasXRingForSegment(int segmentIndex) =>
      xRing ??
      (round == null
          ? freeSpec!.face.hasXRing
          : round!.segments[segmentIndex].face.hasXRing);

  /// Largest spot count across the round's faces — grouping stats
  /// that pool arrows from several segments need the union.
  int get maxSpotCount => round == null
      ? freeSpec!.face.spotCount
      : round!.segments.fold(
          1,
          (largest, segment) => math.max(largest, segment.face.spotCount),
        );

  /// Whether this session's scoring ends carry the competition
  /// spot discipline (#207): the duplicate-spot rule, and its
  /// Book 4 same-face lane, shape round scoring ends only. Free
  /// practice is not a competition — every arrow keeps its score,
  /// however the arrows share spots, at any end size. The end
  /// panel reads this alongside the face's spot count.
  bool get appliesDuplicateSpotRule => round != null;

  /// The face practice ends were shot on (the first segment for a
  /// multi-segment round).
  TargetFace get practiceFace =>
      round == null ? freeSpec!.face : round!.segments.first.face;

  /// Arrows per end as the current segment defines it, or as the
  /// shooter chose for free practice; null only for free practice
  /// in the unlimited setting — its ends are user-declared
  /// ([freeEndLengths]), not count-derived (#106).
  int? get arrowsPerEnd =>
      round != null ? _segment.arrowsPerEnd : freeSpec!.arrowsPerEnd;

  /// The face being shot — the current segment's face for rounds,
  /// the spec's face for free practice.
  TargetFace get face => round != null ? _segment.face : freeSpec!.face;

  /// The distance being shot, in meters (trend grouping key).
  double get distanceM =>
      round != null ? _segment.distanceM : freeSpec!.distanceM;

  /// Composite end id used by persistence and photo references:
  /// `<sessionId>:p|s<index>` (practice/scoring phase, index within
  /// the phase). The single source of truth for the format.
  String endIdFor({required bool isPractice, required int index}) =>
      '$id:${isPractice ? 'p' : 's'}$index';

  /// Persistence id of the end currently being shot.
  String get currentEndId => endIdFor(
    isPractice: inPractice,
    index: inPractice ? currentPracticeEndIndex : currentEndIndex,
  );

  /// The round's name — "WA Indoor 18 m — Recurve" — for app bars
  /// and history labels; null for free practice, whose label the
  /// UI composes from [freeSpec] with l10n (#114): the distance
  /// and the face name are data, the connecting words belong to
  /// the locale.
  String? get roundName => round?.name;

  /// Total scoring ends across all segments; null for free practice.
  int? get totalEnds => round?.totalEnds;

  /// True once every arrow of the round has been scored.
  bool get isComplete => round != null && arrows.length >= round!.arrowCount;

  // -- Practice chunking ----------------------------------------------------

  int get completedPracticeEndCount =>
      practiceArrows.length ~/ practiceArrowsPerEnd;

  /// Zero-based index of the practice end currently being shot.
  int get currentPracticeEndIndex => completedPracticeEndCount;

  List<ScoredArrow> get currentPracticeEndArrows =>
      practiceArrows.sublist(completedPracticeEndCount * practiceArrowsPerEnd);

  /// Practice ends keep the default spot count (1) on purpose:
  /// the duplicate-spot miss rule is a scoring rule, and practice
  /// arrows are never scored (see `ShootingEnd.spotCount`).
  /// Completed ends read in scorecard order (#39) — uniform with
  /// scoring ends; the end still being shot keeps entry order.
  List<ShootingEnd> get practiceEnds => List.generate(
    completedPracticeEndCount,
    (i) => ShootingEnd(
      index: i,
      arrows: scorecardOrder(
        practiceArrows.sublist(
          i * practiceArrowsPerEnd,
          (i + 1) * practiceArrowsPerEnd,
        ),
      ),
    ),
  );

  // -- Scoring chunking -----------------------------------------------------

  /// A scoring end carrying this session's spot discipline: rounds
  /// keep the face's duplicate-spot/same-face rules, free practice
  /// carries neither (#207). The one place scoring ends are built
  /// — every view below reads the same decision.
  ShootingEnd _scoringEnd({
    required int index,
    required List<ScoredArrow> arrows,
    bool isNewFace = false,
  }) => ShootingEnd(
    index: index,
    arrows: arrows,
    isNewFace: isNewFace,
    spotCount: appliesDuplicateSpotRule ? faceForEnd(index).spotCount : 1,
    sameFaceLowestOnly:
        appliesDuplicateSpotRule && sameFaceLowestOnlyForEnd(index),
  );

  /// Number of ends whose arrows are all recorded. A count
  /// discipline derives it from the arithmetic, segment by segment;
  /// the unlimited setting counts its declared ends (#106).
  int get completedEndCount {
    if (round == null) {
      return arrowsPerEnd != null
          ? arrows.length ~/ arrowsPerEnd!
          : freeEndLengths.length;
    }
    return round!.completedEndsForArrowCount(arrows.length);
  }

  /// Zero-based index of the end currently being shot.
  int get currentEndIndex => completedEndCount;

  /// Arrows of the end in progress (empty right after an end fills,
  /// or right after an unlimited-mode Next press).
  List<ScoredArrow> get currentEndArrows {
    if (round == null) {
      return arrowsPerEnd != null
          ? arrows.sublist(completedEndCount * arrowsPerEnd!)
          : arrows.sublist(_declaredArrows);
    }
    return arrows.sublist(_arrowsBeforeEnd(completedEndCount));
  }

  /// Completed scoring ends, in shooting order. Each end's arrows
  /// read high-to-low (#39, [scorecardOrder]) — the paper-scorecard
  /// convention — from the moment the end completes, so the strip,
  /// the hold panel, the summary, the stats and the persisted rows
  /// all read like a scorecard.
  List<ShootingEnd> get completedEnds => List.generate(
    completedEndCount,
    (i) => _scoringEnd(index: i, arrows: scorecardOrder(_endSlice(i))),
  );

  /// The arrows of scoring end [i], entry order — segment-aware for
  /// rounds, count/declared-boundary arithmetic for free practice.
  List<ScoredArrow> _endSlice(int i) {
    if (round != null) {
      final start = _arrowsBeforeEnd(i);
      final count = arrowsPerEndForEnd(i)!;
      return arrows.sublist(start, start + count);
    }
    final count = arrowsPerEnd;
    if (count != null) {
      return arrows.sublist(i * count, (i + 1) * count);
    }
    var start = 0;
    for (var end = 0; end < i; end++) {
      start += freeEndLengths[end];
    }
    return arrows.sublist(start, start + freeEndLengths[i]);
  }

  /// Arrow offset of a global scoring-end index: all arrows from
  /// earlier segments plus the earlier ends of its own segment.
  int _arrowsBeforeEnd(int endIndex) {
    if (round == null) {
      final count = arrowsPerEnd;
      if (count != null) return endIndex * count;
      var start = 0;
      for (var end = 0; end < endIndex; end++) {
        start += freeEndLengths[end];
      }
      return start;
    }
    var ends = 0;
    var arrows = 0;
    for (final segment in round!.segments) {
      if (endIndex >= ends + segment.ends) {
        ends += segment.ends;
        arrows += segment.arrowCount;
        continue;
      }
      return arrows + (endIndex - ends) * segment.arrowsPerEnd;
    }
    return arrows;
  }

  /// Stats over the scoring arrows only — completed ends plus the
  /// partial current end. Practice arrows never appear here.
  SessionStats get stats {
    final ends = [...completedEnds];
    final partial = currentEndArrows;
    if (partial.isNotEmpty) {
      ends.add(_scoringEnd(index: ends.length, arrows: partial));
    }
    return SessionStats(ends);
  }

  /// All ends on the current physical face, in shooting order:
  /// practice ends (including one still in progress), then scoring
  /// ends (including the one in progress). The first scoring end
  /// carries the face-change marker, so
  /// `knownHoles(endsForHoleTracking)` keeps practice holes when faces
  /// were unchanged and drops them when faces were changed.
  ///
  /// A hole exists the moment the arrow lands, which is why
  /// in-progress ends are included: skipping the rest of a practice
  /// end still leaves real holes, and re-running recognition on the
  /// current end must subtract that end's already-confirmed arrows.
  List<ShootingEnd> get endsForHoleTracking => [
    for (final record in endRecords) record.end,
  ];

  /// The persistence view of the session: every end with its phase and
  /// face-change marker, in shooting order. One code path behind both
  /// [endsForHoleTracking] and the repository's row mapping.
  List<EndRecord> get endRecords {
    final records = <EndRecord>[
      for (final end in practiceEnds)
        EndRecord(end: end, isPractice: true, isNewFace: false),
    ];
    final partialPractice = currentPracticeEndArrows;
    if (partialPractice.isNotEmpty) {
      records.add(
        EndRecord(
          end: ShootingEnd(index: records.length, arrows: partialPractice),
          isPractice: true,
          isNewFace: false,
        ),
      );
    }
    for (var i = 0; i < completedEndCount; i++) {
      final isNewFace = _scoringEndIsNewFace(i);
      records.add(
        EndRecord(
          // The ShootingEnd carries the flag too: endsForHoleTracking
          // maps straight to the end, where knownHoles reads it.
          // Completed ends persist in scorecard order (#39); the
          // partial end below keeps entry order — it is still being
          // shot, and undo pops its last-entered arrow.
          end: _scoringEnd(
            index: i,
            arrows: scorecardOrder(_endSlice(i)),
            isNewFace: isNewFace,
          ),
          isPractice: false,
          isNewFace: isNewFace,
        ),
      );
    }
    final partialScoring = currentEndArrows;
    if (partialScoring.isNotEmpty) {
      final isNewFace = _scoringEndIsNewFace(completedEndCount);
      records.add(
        EndRecord(
          end: _scoringEnd(
            index: completedEndCount,
            arrows: partialScoring,
            isNewFace: isNewFace,
          ),
          isPractice: false,
          isNewFace: isNewFace,
        ),
      );
    }
    return records;
  }

  // -- Transitions ------------------------------------------------------------

  /// Appends an arrow to the current phase; a completed round ignores
  /// it. Extra arrows beyond the configured practice end count are
  /// allowed (the count is guidance from the organizer, not a cap).
  ScoringSession addArrow(ScoredArrow arrow) {
    if (ended) return this;
    if (inPractice) {
      return _copy(practiceArrows: [...practiceArrows, arrow]);
    }
    if (isComplete) {
      return this;
    }
    return _copy(arrows: [...arrows, arrow]);
  }

  /// Removes the last arrow *within the current phase* — undo never
  /// crosses the practice→scoring boundary. Unchanged when the phase
  /// has no arrows yet. In the unlimited setting, undoing with the
  /// current end empty reopens the last declared end first (#106):
  /// the boundary goes with the arrow it closed on.
  ScoringSession undo() {
    if (ended) return this;
    if (inPractice) {
      if (practiceArrows.isEmpty) return this;
      return _copy(
        practiceArrows: practiceArrows.sublist(0, practiceArrows.length - 1),
      );
    }
    if (arrows.isEmpty) return this;
    if (arrowsPerEnd == null &&
        currentEndArrows.isEmpty &&
        freeEndLengths.isNotEmpty) {
      return _copy(
        arrows: arrows.sublist(0, arrows.length - 1),
        freeEndLengths: freeEndLengths.sublist(0, freeEndLengths.length - 1),
      );
    }
    return _copy(arrows: arrows.sublist(0, arrows.length - 1));
  }

  /// Declares the unlimited-mode end over (#106): however many
  /// arrows the current end holds become one completed end. The
  /// Next button's domain half — a no-op under a count discipline
  /// (the count advances the end itself) and for an empty end
  /// (nothing to close).
  ScoringSession declareEnd() {
    if (ended || arrowsPerEnd != null || currentEndArrows.isEmpty) return this;
    return _copy(freeEndLengths: [...freeEndLengths, currentEndArrows.length]);
  }

  /// The explicit practice→scoring transition. No-op once scoring has
  /// started (or when there is no practice phase).
  ScoringSession beginScoring({required bool faceChanged}) {
    if (ended || !inPractice) return this;
    return _copy(scoringStarted: true, faceChangedAfterPractice: faceChanged);
  }

  /// Ends the session for good (#164): the score stays exactly as it
  /// is, but no further arrows or transitions are accepted. The
  /// session remains readable in history and statistics.
  ScoringSession end() => ended ? this : _copy(ended: true);

  /// Fresh paper was mounted from scoring end [newFaceFromEnd] on —
  /// hole tracking resets there. Set mid-session by the new-paper
  /// action; null when the only fresh-paper boundary is the
  /// practice→scoring transition ([faceChangedAfterPractice]).
  final int? newFaceFromEnd;

  /// Whether the end in progress starts a fresh face — the run
  /// record's corpus-quality flag.
  bool get currentEndIsNewFace =>
      !inPractice && _scoringEndIsNewFace(completedEndCount);

  /// The scoring end at a fresh-paper boundary — the first end
  /// after a face-changing practice, or the end [newFaceFromEnd]
  /// itself (ends after it accumulate on the new paper normally);
  /// practice ends never do (nothing scores there).
  bool _scoringEndIsNewFace(int index) =>
      (index == 0 && hasPractice && faceChangedAfterPractice) ||
      index == newFaceFromEnd;

  /// Marks fresh paper as mounted from the next end that has no
  /// arrows yet — the current end when it is empty, the next one
  /// otherwise (arrows already in the current end shot on the old
  /// paper). Hole tracking resets from that end on. No-op during
  /// practice (the practice→scoring transition carries its own
  /// face-changed flag), and an earlier marker is never pushed
  /// later: paper reality is the earliest boundary.
  ScoringSession markNewFace() {
    if (ended || inPractice) return this;
    final from = completedEndCount + (currentEndArrows.isEmpty ? 0 : 1);
    final existing = newFaceFromEnd;
    return _copy(
      newFaceFromEnd: existing == null ? from : math.min(existing, from),
    );
  }

  ScoringSession _copy({
    List<ScoredArrow>? practiceArrows,
    List<ScoredArrow>? arrows,
    bool? scoringStarted,
    bool? faceChangedAfterPractice,
    int? newFaceFromEnd,
    List<int>? freeEndLengths,
    bool? ended,
  }) => ScoringSession._(
    id: id,
    startedAt: startedAt,
    round: round,
    freeSpec: freeSpec,
    equipment: equipment,
    practiceEndsTotal: practiceEndsTotal,
    practiceArrowsPerEnd: practiceArrowsPerEnd,
    practiceArrows: practiceArrows ?? this.practiceArrows,
    scoringStarted: scoringStarted ?? this.scoringStarted,
    faceChangedAfterPractice:
        faceChangedAfterPractice ?? this.faceChangedAfterPractice,
    lineBreaker: lineBreaker,
    xRing: xRing,
    autoBeginScoring: autoBeginScoring,
    newFaceFromEnd: newFaceFromEnd ?? this.newFaceFromEnd,
    arrows: arrows ?? this.arrows,
    freeEndLengths: freeEndLengths ?? this.freeEndLengths,
    ended: ended ?? this.ended,
  );
}
