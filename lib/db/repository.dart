import 'package:drift/drift.dart';

import '../domain/equipment.dart';
import '../domain/equipment_specs.dart';
import '../domain/rounds.dart';
import '../domain/scoring_session.dart';
import '../domain/session.dart';
import '../domain/session_reflection.dart';
import 'database.dart';

/// Persists sessions and equipment.
///
/// Sessions sync by *reconciliation*: [syncSession] makes the stored
/// rows match the given domain object — upserts what is missing,
/// deletes what disappeared (undo, restart). With one session's worth
/// of rows (≤ ~100 arrows) a full reconcile per mutation is cheap,
/// idempotent and crash-safe, and every mutation funnels through one
/// code path instead of bespoke insert/delete primitives.
///
/// An interface (docs/DESIGN.md's "local-first, sync later" seam):
/// the drift implementation lives below, and widget tests use a
/// timer-free fake — drift's real-async internals do not run under
/// flutter_test's fake-async clock.
/// A photo attached to an end: the bytes live in the PhotoStore,
/// content-addressed by [contentHash].
class EndPhoto {
  const EndPhoto({
    required this.endId,
    required this.contentHash,
    required this.capturedAt,
  });

  final String endId;
  final String contentHash;
  final DateTime capturedAt;
}

/// Read-model for the session history list: one line per stored
/// session with its scoring aggregates (practice arrows excluded).
class SessionSummary {
  const SessionSummary({
    required this.id,
    required this.date,
    required this.roundName,
    required this.freeDistanceM,
    required this.freeFaceName,
    required this.total,
    required this.xCount,
    required this.hasXRing,
    required this.arrowCount,
    required this.roundArrowCount,
    required this.scoringStarted,
    this.ended = false,
    this.completedEndCount = 0,
    this.totalEnds,
    this.blankBale = false,
  });

  final String id;
  final DateTime date;

  /// The round's name; null for free practice. Free sessions carry
  /// [freeDistanceM]/[freeFaceName] instead — the label's pieces,
  /// not prose, because the words between them belong to the
  /// locale (#114).
  final String? roundName;

  /// The free-practice session's shooting distance; null for
  /// rounds.
  final double? freeDistanceM;

  /// The free-practice session's face name; null for rounds.
  final String? freeFaceName;

  final int total;
  final int xCount;

  /// Whether the session's face has an X ring (122/80 cm) — the
  /// history tile shows the X count only when it does (#17).
  final bool hasXRing;

  final int arrowCount;

  /// Total arrows of the round; null for free practice.
  final int? roundArrowCount;

  /// False while the session never left its practice phase.
  final bool scoringStarted;

  /// Whether the shooter explicitly ended the session (#164). Ended
  /// sessions are final: history and statistics stay readable, but
  /// there is no resume path.
  final bool ended;

  /// Completed scoring ends, for the ended-history progress label.
  final int completedEndCount;

  /// Total scoring ends of the round; null for free practice.
  final int? totalEnds;

  /// A blank-bale tuning session (#193): position-only arrows, no
  /// scoring surfaces. History labels swap points for arrow count.
  final bool blankBale;

  /// A session that can still be shot: not ended, and either free
  /// practice, a round with arrows left, or one still in practice.
  bool get canResume =>
      !ended &&
      (roundArrowCount == null ||
          arrowCount < roundArrowCount! ||
          !scoringStarted);

  bool get isComplete =>
      roundArrowCount != null && arrowCount >= roundArrowCount!;

  /// A declared round that was not finished — including one that
  /// never left its practice phase. Ended sessions are final, not
  /// incomplete; free practice declares no arrow count and is never
  /// incomplete.
  bool get isIncompleteRound =>
      !ended && roundArrowCount != null && !isComplete;
}

abstract class SessionRepository {
  /// Active (unarchived) profiles for the session-creation
  /// dropdown, by name.
  Stream<List<EquipmentProfile>> watchEquipment();

  /// Every profile, archived included — the manager's list.
  Stream<List<EquipmentProfile>> watchAllEquipment();

  /// Upserts a profile. `createdAt` survives edits (only the first
  /// save stamps it); `modifiedAt` bumps on every save. The
  /// archived flag is deliberately not written here — editing a
  /// profile must not resurrect it.
  Future<void> upsertEquipment(EquipmentProfile profile);

  /// Archives or restores a profile. Archived profiles disappear
  /// from [watchEquipment] but keep resolving on sessions.
  Future<void> setEquipmentArchived(String id, bool archived);

  /// How many stored sessions carry [id] as their equipment tag —
  /// the delete flow's warning count (#94).
  Future<int> sessionCountForEquipment(String id);

  /// Deletes a profile for good (#94). Sessions that referenced it
  /// are unlinked, not deleted: their scores and dates stay, the
  /// equipment tag resolves to none. One transaction, so the list
  /// and the referencing sessions never disagree. A session open in
  /// memory while its equipment is deleted re-writes the stale id
  /// on its next sync — harmless, the soft reference resolves to
  /// none.
  Future<void> deleteEquipment(String id);

  /// Reconciles the stored rows to match [session].
  Future<void> syncSession(ScoringSession session);

  /// Rebuilds a session from its rows; null when the id is unknown.
  Future<ScoringSession?> loadSession(String id);

  /// Deletes the session's rows (arrows, ends, photos, session) in
  /// one transaction. Returns the content hashes whose photo rows
  /// went with it and are referenced by no remaining row — the
  /// caller, who owns the PhotoStore, deletes those files. A hash
  /// shared with another end's photo survives.
  Future<List<String>> deleteSession(String id);

  /// All stored sessions, newest first (stats input).
  Future<List<ScoringSession>> loadAllSessions();

  /// All stored sessions, newest first, with scoring aggregates.
  Stream<List<SessionSummary>> watchSessionSummaries();

  /// Loads the reflection for a session, if any.
  Future<SessionReflection?> loadSessionReflection(String sessionId);

  /// Watches the reflection for a session, emitting null when none exists.
  Stream<SessionReflection?> watchSessionReflection(String sessionId);

  /// Saves or updates the reflection for a session.
  Future<void> saveSessionReflection(SessionReflection reflection);

  /// Attaches a stored photo (by content hash) to an end. One photo
  /// per end: a retake replaces the previous one.
  Future<void> attachPhotoToEnd({
    required String endId,
    required String contentHash,
    required DateTime capturedAt,
  });

  /// Deletes every photo row referencing [contentHash] — except
  /// [exceptEndId]'s when given: the live end's row holds an entry
  /// the user may still be scoring (the same gallery photo re-picked
  /// is one content-addressed entry). Returns how many rows
  /// referencing the hash remain: zero means the store's files may
  /// go too — rows before files, the [deleteSession] invariant.
  Future<int> deletePhotosByHash(String contentHash, {String? exceptEndId});

  /// The photo attached to [endId], if any.
  Future<EndPhoto?> photoForEnd(String endId);

  /// Live photo attachment state for [endId] (the capture button
  /// reflects it).
  Stream<EndPhoto?> watchPhotoForEnd(String endId);
}

class DriftSessionRepository implements SessionRepository {
  DriftSessionRepository(
    this._db, {
    RoundDefinition? Function(String? id)? roundResolver,
  }) : _roundResolver = roundResolver ?? roundById;

  final AppDatabase _db;
  final RoundDefinition? Function(String? id) _roundResolver;

  // -- Equipment ---------------------------------------------------------

  @override
  Stream<List<EquipmentProfile>> watchEquipment() {
    final query = _db.select(_db.equipmentProfiles)
      ..where((t) => t.archived.equals(false))
      ..orderBy([(t) => OrderingTerm.asc(t.name)]);
    return query.watch().map(_profilesFromRows);
  }

  @override
  Stream<List<EquipmentProfile>> watchAllEquipment() {
    final query = _db.select(_db.equipmentProfiles)
      ..orderBy([
        (t) => OrderingTerm.asc(t.archived),
        (t) => OrderingTerm.asc(t.name),
      ]);
    return query.watch().map(_profilesFromRows);
  }

  List<EquipmentProfile> _profilesFromRows(List<EquipmentProfileRow> rows) => [
    for (final row in rows)
      EquipmentProfile(
        id: row.id,
        name: row.name,
        type: row.type,
        specs: decodeEquipmentSpecs(row.specs),
        archived: row.archived,
      ),
  ];

  @override
  Future<void> upsertEquipment(EquipmentProfile profile) async {
    final existing = await (_db.select(
      _db.equipmentProfiles,
    )..where((t) => t.id.equals(profile.id))).getSingleOrNull();
    final now = DateTime.now();
    // `archived` is deliberately absent from the companion: not
    // written on conflict (an edit must not resurrect an archived
    // profile), defaults to false on insert.
    await _db
        .into(_db.equipmentProfiles)
        .insertOnConflictUpdate(
          EquipmentProfilesCompanion.insert(
            id: profile.id,
            name: profile.name,
            type: profile.type,
            specs: Value(encodeEquipmentSpecs(profile.specs)),
            createdAt: existing?.createdAt ?? now,
            modifiedAt: now,
          ),
        );
  }

  @override
  Future<void> setEquipmentArchived(String id, bool archived) async {
    // The write's future must be the awaited expression — a
    // `..write` cascade would leave the update racing its readers.
    await (_db.update(
      _db.equipmentProfiles,
    )..where((t) => t.id.equals(id))).write(
      EquipmentProfilesCompanion(
        archived: Value(archived),
        modifiedAt: Value(DateTime.now()),
      ),
    );
  }

  @override
  Future<int> sessionCountForEquipment(String id) async {
    final count = _db.sessions.id.count();
    final query = _db.selectOnly(_db.sessions)
      ..addColumns([count])
      ..where(_db.sessions.equipmentId.equals(id));
    return (await query.getSingle()).read(count) ?? 0;
  }

  @override
  Future<void> deleteEquipment(String id) async {
    await _db.transaction(() async {
      // Unlink first, delete after — inside one transaction no
      // reader can catch sessions pointing at a deleted profile.
      await (_db.update(_db.sessions)..where((t) => t.equipmentId.equals(id)))
          .write(const SessionsCompanion(equipmentId: Value(null)));
      await (_db.delete(
        _db.equipmentProfiles,
      )..where((t) => t.id.equals(id))).go();
    });
  }

  Future<EquipmentProfile?> _equipmentById(String? id) async {
    if (id == null) return null;
    final row = await (_db.select(
      _db.equipmentProfiles,
    )..where((t) => t.id.equals(id))).getSingleOrNull();
    return row == null
        ? null
        : EquipmentProfile(
            id: row.id,
            name: row.name,
            type: row.type,
            specs: decodeEquipmentSpecs(row.specs),
            archived: row.archived,
          );
  }

  // -- Sessions ----------------------------------------------------------

  @override
  Future<void> syncSession(ScoringSession session) async {
    final now = DateTime.now();
    await _db.transaction(() async {
      final existing = await (_db.select(
        _db.sessions,
      )..where((t) => t.id.equals(session.id))).getSingleOrNull();

      final createdAt = existing?.createdAt ?? now;
      await _db
          .into(_db.sessions)
          .insertOnConflictUpdate(
            SessionsCompanion(
              id: Value(session.id),
              roundId: Value(session.round?.id),
              distanceM: Value(session.freeSpec?.distanceM),
              faceId: Value(session.freeSpec?.face.id),
              // Null in the unlimited setting (#106); a chosen
              // count persists as before.
              freeArrowsPerEnd: Value(session.freeSpec?.arrowsPerEnd),
              practiceEndsTotal: Value(session.practiceEndsTotal),
              practiceArrowsPerEnd: Value(session.practiceArrowsPerEnd),
              scoringStarted: Value(session.scoringStarted),
              faceChangedAfterPractice: Value(session.faceChangedAfterPractice),
              lineBreaker: Value(session.lineBreaker),
              xRing: Value(session.xRing),
              autoBeginScoring: Value(session.autoBeginScoring),
              newFaceFromEnd: Value(session.newFaceFromEnd),
              ended: Value(session.ended),
              equipmentId: Value(session.equipment?.id),
              date: Value(existing?.date ?? session.startedAt),
              createdAt: Value(createdAt),
              modifiedAt: Value(now),
            ),
          );

      final existingEndIds =
          (await (_db.select(_db.ends)
                    ..where((t) => t.sessionId.equals(session.id)))
                  .map((row) => row.id)
                  .get())
              .toSet();

      for (final record in session.endRecords) {
        final endId = session.endIdFor(
          isPractice: record.isPractice,
          index: record.end.index,
        );
        await _db
            .into(_db.ends)
            .insertOnConflictUpdate(
              EndsCompanion(
                id: Value(endId),
                sessionId: Value(session.id),
                index: Value(record.end.index),
                isPractice: Value(record.isPractice),
                isNewFace: Value(record.isNewFace),
                createdAt: Value(createdAt),
              ),
            );
        existingEndIds.remove(endId);

        for (final (position, arrow) in record.end.arrows.indexed) {
          await _db
              .into(_db.arrows)
              .insertOnConflictUpdate(
                ArrowsCompanion(
                  id: Value('$endId:a$position'),
                  endId: Value(endId),
                  position: Value(position),
                  value: Value(arrow.value),
                  isX: Value(arrow.isX),
                  spot: Value(arrow.spot),
                  x: Value(arrow.x),
                  y: Value(arrow.y),
                  source: Value(arrow.source),
                  engine: Value(arrow.engine),
                  createdAt: Value(createdAt),
                ),
              );
        }
        // Arrows beyond the current count disappeared (undo).
        await (_db.delete(_db.arrows)..where(
              (t) =>
                  t.endId.equals(endId) &
                  t.position.isBiggerOrEqualValue(record.end.arrows.length),
            ))
            .go();
      }

      // Ends that disappeared (fresh face resets, restarts).
      for (final staleEndId in existingEndIds) {
        await (_db.delete(
          _db.arrows,
        )..where((t) => t.endId.equals(staleEndId))).go();
        await (_db.delete(
          _db.ends,
        )..where((t) => t.id.equals(staleEndId))).go();
      }
    });
  }

  /// Rebuilds a session from its rows; null when the id is unknown.
  @override
  Future<ScoringSession?> loadSession(String id) async {
    final row = await (_db.select(
      _db.sessions,
    )..where((t) => t.id.equals(id))).getSingleOrNull();
    if (row == null) return null;

    final endRows =
        await (_db.select(_db.ends)
              ..where((t) => t.sessionId.equals(id))
              ..orderBy([
                (t) => OrderingTerm(expression: t.isPractice),
                (t) => OrderingTerm.asc(t.index),
              ]))
            .get();

    Future<List<ScoredArrow>> arrowsOf(String endId) async {
      final arrowRows =
          await (_db.select(_db.arrows)
                ..where((t) => t.endId.equals(endId))
                ..orderBy([(t) => OrderingTerm.asc(t.position)]))
              .get();
      return [
        for (final a in arrowRows)
          ScoredArrow(
            value: a.value,
            isX: a.isX,
            spot: a.spot,
            x: a.x,
            y: a.y,
            source: a.source,
            engine: a.engine,
          ),
      ];
    }

    final practiceArrows = <ScoredArrow>[];
    final scoringArrows = <ScoredArrow>[];
    // The unlimited setting's declared end boundaries (#106): one
    // length per persisted scoring-end row, in order — the rows
    // ARE the boundaries. Read only for unlimited sessions
    // (freeArrowsPerEnd null); a count session keeps its count
    // discipline on reload. One honest wrinkle: an unlimited
    // session killed mid-end restores with its partial row
    // hardened into a declared end — one undo press reopens it.
    final freeEndLengths = <int>[];
    for (final endRow in endRows) {
      final arrows = await arrowsOf(endRow.id);
      (endRow.isPractice ? practiceArrows : scoringArrows).addAll(arrows);
      if (!endRow.isPractice) freeEndLengths.add(arrows.length);
    }

    final round = _roundResolver(row.roundId);
    final unlimited =
        round == null && row.faceId != null && row.freeArrowsPerEnd == null;
    final freeSpec = row.faceId == null
        ? null
        : FreePracticeSpec(
            distanceM: row.distanceM!,
            face: faceById(row.faceId)!,
            arrowsPerEnd: unlimited ? null : row.freeArrowsPerEnd,
          );

    return ScoringSession.restore(
      id: row.id,
      startedAt: row.date,
      round: round,
      freeSpec: freeSpec,
      equipment: await _equipmentById(row.equipmentId),
      practiceEndsTotal: row.practiceEndsTotal,
      practiceArrowsPerEnd: row.practiceArrowsPerEnd,
      practiceArrows: practiceArrows,
      scoringStarted: row.scoringStarted,
      faceChangedAfterPractice: row.faceChangedAfterPractice,
      lineBreaker: row.lineBreaker,
      xRing: row.xRing,
      autoBeginScoring: row.autoBeginScoring,
      newFaceFromEnd: row.newFaceFromEnd,
      arrows: scoringArrows,
      freeEndLengths: unlimited ? freeEndLengths : const [],
      ended: row.ended,
    );
  }

  @override
  Future<List<ScoringSession>> loadAllSessions() async {
    final rows = await (_db.select(
      _db.sessions,
    )..orderBy([(t) => OrderingTerm.desc(t.date)])).get();
    final sessions = <ScoringSession>[];
    for (final row in rows) {
      final session = await loadSession(row.id);
      if (session != null) sessions.add(session);
    }
    return sessions;
  }

  @override
  Future<List<String>> deleteSession(String id) async {
    final hashes = <String>{};
    await _db.transaction(() async {
      final endIds =
          (await (_db.select(_db.ends)..where((t) => t.sessionId.equals(id)))
                  .map((row) => row.id)
                  .get())
              .toSet();

      // The session's photo rows go with it; their hashes may or
      // may not become orphans (identical bytes can be attached to
      // another end).
      final photoRows = await (_db.select(
        _db.photos,
      )..where((t) => t.endId.isIn(endIds))).get();
      hashes.addAll(photoRows.map((row) => row.contentHash));

      await (_db.delete(_db.arrows)..where((t) => t.endId.isIn(endIds))).go();
      await (_db.delete(_db.photos)..where((t) => t.endId.isIn(endIds))).go();
      await (_db.delete(_db.ends)..where((t) => t.sessionId.equals(id))).go();
      await (_db.delete(
        _db.sessionReflections,
      )..where((t) => t.sessionId.equals(id))).go();
      await (_db.delete(_db.sessions)..where((t) => t.id.equals(id))).go();

      // Only hashes no remaining row references are orphans.
      if (hashes.isNotEmpty) {
        final stillReferenced = await (_db.select(
          _db.photos,
        )..where((t) => t.contentHash.isIn(hashes))).get();
        hashes.removeAll(stillReferenced.map((row) => row.contentHash));
      }
    });
    return hashes.toList();
  }

  // -- Photos ---------------------------------------------------------------

  @override
  Future<int> deletePhotosByHash(
    String contentHash, {
    String? exceptEndId,
  }) async {
    await (_db.delete(_db.photos)..where((t) {
          var condition = t.contentHash.equals(contentHash);
          if (exceptEndId != null) {
            condition = condition & t.endId.equals(exceptEndId).not();
          }
          return condition;
        }))
        .go();
    final remaining = await (_db.select(
      _db.photos,
    )..where((t) => t.contentHash.equals(contentHash))).get();
    return remaining.length;
  }

  @override
  Future<void> attachPhotoToEnd({
    required String endId,
    required String contentHash,
    required DateTime capturedAt,
  }) async {
    final now = DateTime.now();
    await _db.transaction(() async {
      // One photo per end: a retake replaces.
      await (_db.delete(_db.photos)..where((t) => t.endId.equals(endId))).go();
      await _db
          .into(_db.photos)
          .insert(
            PhotosCompanion.insert(
              id: '$endId:$contentHash',
              endId: endId,
              contentHash: contentHash,
              capturedAt: capturedAt,
              createdAt: now,
            ),
          );
    });
  }

  @override
  Future<EndPhoto?> photoForEnd(String endId) async {
    final row = await (_db.select(
      _db.photos,
    )..where((t) => t.endId.equals(endId))).getSingleOrNull();
    return row == null
        ? null
        : EndPhoto(
            endId: row.endId,
            contentHash: row.contentHash,
            capturedAt: row.capturedAt,
          );
  }

  @override
  Stream<EndPhoto?> watchPhotoForEnd(String endId) {
    final query = _db.select(_db.photos)..where((t) => t.endId.equals(endId));
    return query.watch().map((rows) {
      if (rows.isEmpty) return null;
      final row = rows.single;
      return EndPhoto(
        endId: row.endId,
        contentHash: row.contentHash,
        capturedAt: row.capturedAt,
      );
    });
  }

  // -- Session summaries ----------------------------------------------------

  @override
  Stream<List<SessionSummary>> watchSessionSummaries() {
    final sessions = _db.sessions;
    final ends = _db.ends;
    final arrows = _db.arrows;
    // One row per scoring arrow (practice ends are excluded by the join
    // condition), plus one null-arrow row per session without scoring
    // arrows. The join references all three tables, so the stream
    // re-emits whenever any of them changes.
    final query =
        _db.selectOnly(sessions).join([
          leftOuterJoin(
            ends,
            ends.sessionId.equalsExp(sessions.id) &
                ends.isPractice.equals(false),
          ),
          leftOuterJoin(arrows, arrows.endId.equalsExp(ends.id)),
        ])..addColumns([
          sessions.id,
          sessions.date,
          sessions.roundId,
          sessions.distanceM,
          sessions.faceId,
          sessions.freeArrowsPerEnd,
          sessions.scoringStarted,
          sessions.xRing,
          sessions.ended,
          ends.id,
          arrows.value,
          arrows.isX,
          arrows.spot,
          arrows.x,
          arrows.y,
        ]);

    return query.watch().map((rows) {
      // First pass: collect the scoring arrows per session,
      // grouped per end — the duplicate-spot rule applies per end,
      // and only the session header resolves the face's spot
      // count.
      final header = <String, _SessionHeader>{};
      final arrowsByEnd = <String, Map<String, List<ScoredArrow>>>{};
      for (final row in rows) {
        final id = row.read(sessions.id)!;
        header.putIfAbsent(id, () {
          final roundId = row.read(sessions.roundId);
          final round = _roundResolver(roundId);
          final distanceM = row.read(sessions.distanceM);
          // Round sessions carry no faceId (only free practice
          // writes one) — their face comes from the round. Either
          // way the spot count drives the duplicate-spot rule.
          final face =
              round?.segments.first.face ?? faceById(row.read(sessions.faceId));
          // Free practice: the label's pieces — distance and face —
          // not a pre-baked string; the UI composes the localized
          // label from them (#114). A row too broken to name either
          // (round id unknown, face id unknown) falls through with
          // no pieces and the UI shows its bare fallback.
          final isFree = round == null && distanceM != null && face != null;
          return _SessionHeader(
            date: row.read(sessions.date)!,
            round: round,
            roundName: round?.name,
            freeDistanceM: isFree ? distanceM : null,
            freeFaceName: isFree ? face.name : null,
            roundArrowCount: round?.arrowCount,
            scoringStarted: row.read(sessions.scoringStarted) ?? false,
            ended: row.read(sessions.ended) ?? false,
            freeArrowsPerEnd: row.read(sessions.freeArrowsPerEnd),
            spotCount: face?.spotCount ?? 1,
            // The session's X rule: the override when the shooter
            // chose one, otherwise the face's own ring.
            hasXRing: row.read(sessions.xRing) ?? face?.hasXRing ?? false,
            blankBale: face?.blankBale ?? false,
          );
        });
        final value = row.read(arrows.value);
        if (value == null) continue;
        arrowsByEnd
            .putIfAbsent(id, () => {})
            .putIfAbsent(row.read(ends.id)!, () => [])
            .add(
              ScoredArrow(
                value: value,
                isX: row.read(arrows.isX) ?? false,
                spot: row.read(arrows.spot) ?? 0,
                x: row.read(arrows.x),
                y: row.read(arrows.y),
              ),
            );
      }
      // Second pass: fold each session's ends into effective
      // totals — on multi-spot faces, positioned arrows sharing a
      // spot keep only the lowest score — then combine, newest
      // first.
      final aggregates = <String, _SummaryAggregates>{};
      for (final entry in header.entries) {
        final aggregate = aggregates.putIfAbsent(
          entry.key,
          _SummaryAggregates.new,
        );
        final ends = arrowsByEnd[entry.key];
        if (ends == null) continue;
        for (final end in ends.entries) {
          final spotCount = entry.value.round == null
              ? entry.value.spotCount
              : _spotCountForEnd(entry.value.round!, end.key);
          aggregate.arrowCount += end.value.length;
          for (final arrow in applyDuplicateSpotRule(
            end.value,
            spotCount: spotCount,
          )) {
            aggregate.total += arrow.value;
            if (arrow.isX) aggregate.xCount += 1;
          }
        }
      }
      final result = [
        for (final entry in header.entries)
          () {
            final arrowCount = aggregates[entry.key]!.arrowCount;
            final round = entry.value.round;
            final freeArrowsPerEnd = entry.value.freeArrowsPerEnd;
            return SessionSummary(
              id: entry.key,
              date: entry.value.date,
              roundName: entry.value.roundName,
              freeDistanceM: entry.value.freeDistanceM,
              freeFaceName: entry.value.freeFaceName,
              total: aggregates[entry.key]!.total,
              xCount: aggregates[entry.key]!.xCount,
              hasXRing: entry.value.hasXRing,
              arrowCount: arrowCount,
              roundArrowCount: entry.value.roundArrowCount,
              scoringStarted: entry.value.scoringStarted,
              ended: entry.value.ended,
              blankBale: entry.value.blankBale,
              completedEndCount: round != null
                  ? round.completedEndsForArrowCount(arrowCount)
                  : freeArrowsPerEnd != null
                  ? arrowCount ~/ freeArrowsPerEnd
                  : arrowsByEnd[entry.key]?.length ?? 0,
              totalEnds: round?.totalEnds,
            );
          }(),
      ]..sort((a, b) => b.date.compareTo(a.date));
      return result;
    });
  }

  @override
  Future<SessionReflection?> loadSessionReflection(String sessionId) async {
    final row = await (_db.select(
      _db.sessionReflections,
    )..where((t) => t.sessionId.equals(sessionId))).getSingleOrNull();
    if (row == null) return null;
    return SessionReflection(
      sessionId: row.sessionId,
      feeling: row.feeling,
      fitness: row.fitness,
      mainFocus: row.mainFocus,
      focusDetails: row.focusDetails,
      progress: row.progress,
      whatWentWell: row.whatWentWell,
      whatCouldBeImproved: row.whatCouldBeImproved,
      notes: row.notes,
      createdAt: row.createdAt,
      modifiedAt: row.modifiedAt,
    );
  }

  @override
  Stream<SessionReflection?> watchSessionReflection(String sessionId) {
    final query = _db.select(_db.sessionReflections)
      ..where((t) => t.sessionId.equals(sessionId));
    return query.watch().map((rows) {
      if (rows.isEmpty) return null;
      final row = rows.single;
      return SessionReflection(
        sessionId: row.sessionId,
        feeling: row.feeling,
        fitness: row.fitness,
        mainFocus: row.mainFocus,
        focusDetails: row.focusDetails,
        progress: row.progress,
        whatWentWell: row.whatWentWell,
        whatCouldBeImproved: row.whatCouldBeImproved,
        notes: row.notes,
        createdAt: row.createdAt,
        modifiedAt: row.modifiedAt,
      );
    });
  }

  @override
  Future<void> saveSessionReflection(SessionReflection reflection) async {
    final now = DateTime.now();
    await _db
        .into(_db.sessionReflections)
        .insertOnConflictUpdate(
          SessionReflectionsCompanion(
            sessionId: Value(reflection.sessionId),
            feeling: Value(reflection.feeling),
            fitness: Value(reflection.fitness),
            mainFocus: Value(reflection.mainFocus),
            focusDetails: Value(reflection.focusDetails),
            progress: Value(reflection.progress),
            whatWentWell: Value(reflection.whatWentWell),
            whatCouldBeImproved: Value(reflection.whatCouldBeImproved),
            notes: Value(reflection.notes),
            createdAt: Value(reflection.createdAt),
            modifiedAt: Value(now),
          ),
        );
  }
}

class _SummaryAggregates {
  int total = 0;
  int xCount = 0;
  int arrowCount = 0;
}

int _spotCountForEnd(RoundDefinition round, String endId) {
  final marker = endId.lastIndexOf(':s');
  if (marker < 0) return round.segments.first.face.spotCount;
  final index = int.tryParse(endId.substring(marker + 2));
  if (index == null) return round.segments.first.face.spotCount;
  return roundSegmentForEnd(round, index).face.spotCount;
}

class _SessionHeader {
  _SessionHeader({
    required this.date,
    required this.round,
    required this.roundName,
    required this.freeDistanceM,
    required this.freeFaceName,
    required this.roundArrowCount,
    required this.scoringStarted,
    required this.ended,
    required this.freeArrowsPerEnd,
    required this.spotCount,
    required this.hasXRing,
    required this.blankBale,
  });

  final DateTime date;
  final RoundDefinition? round;
  final String? roundName;
  final double? freeDistanceM;
  final String? freeFaceName;
  final int? roundArrowCount;
  final bool scoringStarted;
  final bool ended;
  final int? freeArrowsPerEnd;

  /// The session's face is a blank bale (#193).
  final bool blankBale;

  /// Spot count of the session's face; drives the duplicate-spot
  /// rule when folding the summary totals (1 = never penalized).
  final int spotCount;

  /// Whether this session scores an X ring — the session's override
  /// when the shooter chose one, otherwise the face's own ring
  /// (122/80 cm, #17). The summary carries it so the history tile
  /// hides X counts the ruleset does not have.
  final bool hasXRing;
}
