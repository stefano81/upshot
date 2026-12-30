import 'dart:async';

import 'package:upshot/db/repository.dart';
import 'package:upshot/domain/equipment.dart';
import 'package:upshot/domain/scoring_session.dart';
import 'package:upshot/domain/session_reflection.dart';

/// Timer-free repository for widget tests: drift's real-async
/// internals do not run under flutter_test's fake-async clock, so the
/// UI tests fake persistence (the drift implementation is covered by
/// test/db/repository_test.dart).
class FakeSessionRepository implements SessionRepository {
  final _equipment = <EquipmentProfile>[];
  final _equipmentController =
      StreamController<List<EquipmentProfile>>.broadcast();
  final _summariesController =
      StreamController<List<SessionSummary>>.broadcast();
  final sessions = <String, ScoringSession>{};

  @override
  Stream<List<EquipmentProfile>> watchEquipment() async* {
    // Emit current state first so pre-pump seeding is visible to
    // subscribers (a bare broadcast stream drops earlier emissions).
    yield _snapshot(where: (profile) => !profile.archived);
    yield* _equipmentController.stream.map(
      (_) => _snapshot(where: (profile) => !profile.archived),
    );
  }

  @override
  Stream<List<EquipmentProfile>> watchAllEquipment() async* {
    yield _snapshot();
    yield* _equipmentController.stream.map((_) => _snapshot());
  }

  /// Fresh instances on every emission, like drift re-mapping rows —
  //  the UI must not rely on instance identity.
  List<EquipmentProfile> _snapshot({bool Function(EquipmentProfile)? where}) {
    var profiles = _equipment.toList();
    if (where != null) {
      profiles = profiles.where(where).toList();
    }
    profiles.sort(
      (a, b) => a.archived == b.archived
          ? a.name.compareTo(b.name)
          : (a.archived ? 1 : -1),
    );
    return [
      for (final profile in profiles)
        EquipmentProfile(
          id: profile.id,
          name: profile.name,
          type: profile.type,
          specs: profile.specs,
          archived: profile.archived,
        ),
    ];
  }

  /// Mirrors drift: an edit replaces by id and never touches the
  /// archived flag.
  @override
  Future<void> upsertEquipment(EquipmentProfile profile) async {
    final index = _equipment.indexWhere(
      (existing) => existing.id == profile.id,
    );
    if (index == -1) {
      _equipment.add(profile);
    } else {
      _equipment[index] = profile;
    }
    _equipmentController.add(_snapshot());
  }

  @override
  Future<void> setEquipmentArchived(String id, bool archived) async {
    final index = _equipment.indexWhere((profile) => profile.id == id);
    if (index == -1) return;
    final profile = _equipment[index];
    _equipment[index] = EquipmentProfile(
      id: profile.id,
      name: profile.name,
      type: profile.type,
      specs: profile.specs,
      archived: archived,
    );
    _equipmentController.add(_snapshot());
  }

  @override
  Future<int> sessionCountForEquipment(String id) async =>
      sessions.values.where((session) => session.equipment?.id == id).length;

  @override
  Future<void> deleteEquipment(String id) async {
    _equipment.removeWhere((profile) => profile.id == id);
    // Mirrors drift: referencing sessions are unlinked, not deleted.
    sessions.updateAll(
      (_, session) =>
          session.equipment?.id == id ? _withoutEquipment(session) : session,
    );
    _equipmentController.add(_snapshot());
  }

  /// The in-memory unlink: a session equal in every field but the
  /// equipment tag.
  static ScoringSession _withoutEquipment(ScoringSession session) =>
      ScoringSession.restore(
        id: session.id,
        startedAt: session.startedAt,
        round: session.round,
        freeSpec: session.freeSpec,
        equipment: null,
        practiceEndsTotal: session.practiceEndsTotal,
        practiceArrowsPerEnd: session.practiceArrowsPerEnd,
        practiceArrows: session.practiceArrows,
        scoringStarted: session.scoringStarted,
        faceChangedAfterPractice: session.faceChangedAfterPractice,
        lineBreaker: session.lineBreaker,
        xRing: session.xRing,
        autoBeginScoring: session.autoBeginScoring,
        newFaceFromEnd: session.newFaceFromEnd,
        arrows: session.arrows,
        ended: session.ended,
      );

  @override
  Future<void> syncSession(ScoringSession session) async {
    sessions[session.id] = session;
    _summariesController.add(_summaries());
  }

  @override
  Future<ScoringSession?> loadSession(String id) async => sessions[id];

  @override
  Future<List<String>> deleteSession(String id) async {
    final session = sessions.remove(id);
    if (reflections.remove(id) != null) _reflectionController.add(id);
    if (session == null) return const [];
    final endIds = {
      for (final record in session.endRecords)
        session.endIdFor(
          isPractice: record.isPractice,
          index: record.end.index,
        ),
    };
    final removed = <String>[];
    endPhotos.removeWhere((endId, photo) {
      if (!endIds.contains(endId)) return false;
      removed.add(photo.contentHash);
      return true;
    });
    // Mirrors the drift implementation: only hashes no remaining
    // row references are orphans.
    removed.removeWhere(
      (hash) => endPhotos.values.any((photo) => photo.contentHash == hash),
    );
    _summariesController.add(_summaries());
    return removed;
  }

  @override
  Future<List<ScoringSession>> loadAllSessions() async =>
      sessions.values.toList();

  final endPhotos = <String, EndPhoto>{};
  final _endPhotoController = StreamController<String>.broadcast();

  @override
  Future<void> attachPhotoToEnd({
    required String endId,
    required String contentHash,
    required DateTime capturedAt,
  }) async {
    endPhotos[endId] = EndPhoto(
      endId: endId,
      contentHash: contentHash,
      capturedAt: capturedAt,
    );
    _endPhotoController.add(endId);
  }

  @override
  Future<EndPhoto?> photoForEnd(String endId) async => endPhotos[endId];

  @override
  Future<int> deletePhotosByHash(
    String contentHash, {
    String? exceptEndId,
  }) async {
    endPhotos.removeWhere(
      (endId, photo) =>
          photo.contentHash == contentHash && endId != exceptEndId,
    );
    return endPhotos.values
        .where((photo) => photo.contentHash == contentHash)
        .length;
  }

  @override
  Stream<EndPhoto?> watchPhotoForEnd(String endId) async* {
    yield endPhotos[endId];
    yield* _endPhotoController.stream
        .where((id) => id == endId)
        .map((id) => endPhotos[id]);
  }

  @override
  Stream<List<SessionSummary>> watchSessionSummaries() async* {
    yield _summaries();
    yield* _summariesController.stream;
  }

  final reflections = <String, SessionReflection>{};
  final _reflectionController = StreamController<String>.broadcast();
  bool failLoadReflection = false;
  bool failSaveReflection = false;

  @override
  Future<SessionReflection?> loadSessionReflection(String sessionId) async {
    if (failLoadReflection) throw StateError('load failed');
    return reflections[sessionId];
  }

  @override
  Stream<SessionReflection?> watchSessionReflection(String sessionId) async* {
    if (failLoadReflection) {
      yield* Stream.error(StateError('load failed'));
      return;
    }
    yield reflections[sessionId];
    yield* _reflectionController.stream
        .where((id) => id == sessionId)
        .map((id) => reflections[id]);
  }

  @override
  Future<void> saveSessionReflection(SessionReflection reflection) async {
    if (failSaveReflection) throw StateError('save failed');
    reflections[reflection.sessionId] = reflection;
    _reflectionController.add(reflection.sessionId);
  }

  List<SessionSummary> _summaries() => [
    for (final session in sessions.values)
      SessionSummary(
        id: session.id,
        date: session.startedAt,
        roundName: session.roundName,
        freeDistanceM: session.freeSpec?.distanceM,
        freeFaceName: session.freeSpec?.face.name,
        total: session.stats.total,
        xCount: session.stats.xCount,
        hasXRing: session.hasXRing,
        arrowCount: session.stats.arrowCount,
        roundArrowCount: session.round?.arrowCount,
        scoringStarted: session.scoringStarted,
        ended: session.ended,
        completedEndCount: session.completedEndCount,
        totalEnds: session.totalEnds,
        blankBale: session.freeSpec?.face.blankBale ?? false,
      ),
  ];
}
