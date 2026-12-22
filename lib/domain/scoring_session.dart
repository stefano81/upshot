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

  /// Every arrow of the round has been scored.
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

/// Free-practice configuration (no round structure).
class FreePracticeSpec {
  const FreePracticeSpec({
    required this.distanceM,
    required this.face,
    required this.arrowsPerEnd,
  });

  final double distanceM;
  final TargetFace face;
  final int arrowsPerEnd;
}

/// An in-progress scoring session.
///
/// Arrows are kept in flat lists per phase; ends are derived by
/// chunking them into fixed-size groups. Auto-advance falls out of the
/// arithmetic — when the current chunk is full, the next arrow
/// naturally starts a new end — and undo naturally crosses end
/// boundaries *within a phase*. The practice→scoring boundary, though,
/// is only ever crossed by an explicit [beginScoring] call: practice
/// ends never flow into the round score, not even when the configured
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
/// Multi-segment rounds (distance changes mid-round) are not supported
/// yet; single-segment rounds only.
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

  // -- Phase ---------------------------------------------------------------

  bool get hasPractice => practiceEndsTotal > 0 && round != null;

  bool get inPractice => hasPractice && !scoringStarted;

  SessionPhase get phase {
    if (inPractice) return SessionPhase.practice;
    return isComplete ? SessionPhase.complete : SessionPhase.scoring;
  }

  // -- Round geometry -------------------------------------------------------

  RoundSegment get _segment {
    if (round == null) {
      throw StateError('free practice has no segments');
    }
    if (round!.segments.length != 1) {
      throw UnsupportedError(
        'multi-segment rounds are not supported yet: ${round!.id}',
      );
    }
    return round!.segments.single;
  }

  int get arrowsPerEnd =>
      round != null ? _segment.arrowsPerEnd : freeSpec!.arrowsPerEnd;

  /// The face being shot — rounds take it from their single segment,
  /// free practice from its spec.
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

  /// Total ends in the round; null for free practice.
  int? get totalEnds => round != null ? _segment.ends : null;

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

  /// Number of ends whose arrows are all recorded.
  int get completedEndCount => arrows.length ~/ arrowsPerEnd;

  /// Zero-based index of the end currently being shot.
  int get currentEndIndex => completedEndCount;

  /// Arrows of the end in progress (empty right after an end fills).
  List<ScoredArrow> get currentEndArrows =>
      arrows.sublist(completedEndCount * arrowsPerEnd);

  /// Completed scoring ends, in shooting order. Each end's arrows
  /// read high-to-low (#39, [scorecardOrder]) — the paper-scorecard
  /// convention — from the moment the end completes, so the strip,
  /// the hold panel, the summary, the stats and the persisted rows
  /// all read like a scorecard.
  List<ShootingEnd> get completedEnds => List.generate(
    completedEndCount,
    (i) => ShootingEnd(
      index: i,
      arrows: scorecardOrder(
        arrows.sublist(i * arrowsPerEnd, (i + 1) * arrowsPerEnd),
      ),
      spotCount: face.spotCount,
    ),
  );

  /// Stats over the scoring arrows only — completed ends plus the
  /// partial current end. Practice arrows never appear here.
  SessionStats get stats {
    final ends = [...completedEnds];
    final partial = currentEndArrows;
    if (partial.isNotEmpty) {
      ends.add(
        ShootingEnd(
          index: ends.length,
          arrows: partial,
          spotCount: face.spotCount,
        ),
      );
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
          end: ShootingEnd(
            index: i,
            arrows: scorecardOrder(
              arrows.sublist(i * arrowsPerEnd, (i + 1) * arrowsPerEnd),
            ),
            isNewFace: isNewFace,
            spotCount: face.spotCount,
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
          end: ShootingEnd(
            index: completedEndCount,
            arrows: partialScoring,
            isNewFace: isNewFace,
            spotCount: face.spotCount,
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
  /// has no arrows yet.
  ScoringSession undo() {
    if (inPractice) {
      if (practiceArrows.isEmpty) return this;
      return _copy(
        practiceArrows: practiceArrows.sublist(0, practiceArrows.length - 1),
      );
    }
    if (arrows.isEmpty) return this;
    return _copy(arrows: arrows.sublist(0, arrows.length - 1));
  }

  /// The explicit practice→scoring transition. No-op once scoring has
  /// started (or when there is no practice phase).
  ScoringSession beginScoring({required bool faceChanged}) {
    if (!inPractice) return this;
    return _copy(scoringStarted: true, faceChangedAfterPractice: faceChanged);
  }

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
    if (inPractice) return this;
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
  );
}
