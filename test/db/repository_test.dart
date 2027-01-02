import 'package:drift/drift.dart' show Variable;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:upshot/db/database.dart';
import 'package:upshot/db/repository.dart';
import 'package:upshot/domain/equipment.dart';
import 'package:upshot/domain/equipment_specs.dart';
import 'package:upshot/domain/rounds.dart';
import 'package:upshot/domain/scoring_session.dart';
import 'package:upshot/domain/session.dart';
import 'package:upshot/domain/session_reflection.dart';

void main() {
  late AppDatabase db;
  late SessionRepository repo;

  setUp(() {
    db = AppDatabase.connect(NativeDatabase.memory());
    repo = DriftSessionRepository(db);
  });

  tearDown(() async {
    await db.close();
  });

  test('equipment round-trips', () async {
    await repo.upsertEquipment(
      const EquipmentProfile(
        id: 'e1',
        name: 'My bow',
        type: EquipmentType.recurve,
      ),
    );
    final profiles = await repo.watchEquipment().first;
    expect(profiles.single.id, 'e1');
    expect(profiles.single.name, 'My bow');
    expect(profiles.single.type, EquipmentType.recurve);
    expect(profiles.single.specs, isNull);
  });

  test('a multi-segment session persists and resumes mid-round', () async {
    const multi = RoundDefinition(
      id: 'multi',
      name: 'multi',
      segments: [
        RoundSegment(
          distanceM: 70,
          face: metricFace122,
          ends: 2,
          arrowsPerEnd: 3,
        ),
        RoundSegment(
          distanceM: 50,
          face: metricFace80,
          ends: 2,
          arrowsPerEnd: 2,
        ),
      ],
    );
    final multiRepo = DriftSessionRepository(
      db,
      roundResolver: (id) => id == multi.id ? multi : roundById(id),
    );
    var session = ScoringSession.forRound(multi, id: 'multi-session');
    for (var i = 0; i < 7; i++) {
      session = session.addArrow(const ScoredArrow(value: 9));
    }
    await multiRepo.syncSession(session);

    final restored = await multiRepo.loadSession('multi-session');
    expect(restored, isNotNull);
    expect(restored!.arrows, hasLength(7));
    expect(restored.currentSegmentIndex, 1);
    expect(restored.currentEndIndex, 2);
    expect(restored.currentEndArrows, hasLength(1));
    expect(restored.face, metricFace80);
    expect(restored.distanceM, 50);
    expect(restored.arrowsPerEnd, 2);
  });

  test('a type name this build does not know reads as other', () async {
    // A row written by a newer build (sync, backup restore) carries a
    // raw name the enum does not have; the read must not throw.
    await db.customInsert(
      'INSERT INTO equipment_profiles '
      '(id, name, type, specs, created_at, modified_at, archived) '
      'VALUES (?, ?, ?, NULL, ?, ?, 0)',
      variables: [
        Variable.withString('e-future'),
        Variable.withString('Future bow'),
        Variable.withString('futureBow'),
        Variable.withDateTime(DateTime(2026)),
        Variable.withDateTime(DateTime(2026)),
      ],
      updates: {db.equipmentProfiles},
    );
    final profile = (await repo.watchEquipment().first).single;
    expect(profile.name, 'Future bow');
    expect(profile.type, EquipmentType.other);
  });

  test('equipment specs round-trip through the specs column', () async {
    const recurve = EquipmentProfile(
      id: 'spec-1',
      name: 'My recurve',
      type: EquipmentType.recurve,
      specs: EquipmentSpecs(
        bow: BowSpecs(drawWeightLb: 40, drawLengthIn: 28.5),
        recurve: RecurveSpecs(riser: 'Hoyt XR', tillerIn: 0.2),
        arrow: ArrowSpecs(shaft: 'X10', spine: 500),
      ),
    );
    await repo.upsertEquipment(recurve);
    final profiles = await repo.watchEquipment().first;
    final loaded = profiles.singleWhere((p) => p.id == 'spec-1');
    expect(loaded.specs!.bow.drawWeightLb, 40);
    expect(loaded.specs!.recurve!.riser, 'Hoyt XR');
    expect(loaded.specs!.arrow.spine, 500);

    // The session tag path decodes too.
    await repo.syncSession(
      ScoringSession.forRound(wa18mRecurve, id: 'spec-s', equipment: recurve),
    );
    final restored = await repo.loadSession('spec-s');
    expect(restored!.equipment!.specs!.recurve!.tillerIn, 0.2);

    // Re-saving without specs clears the document.
    await repo.upsertEquipment(
      const EquipmentProfile(
        id: 'spec-1',
        name: 'My recurve',
        type: EquipmentType.recurve,
      ),
    );
    expect(
      (await repo.watchEquipment().first)
          .singleWhere((p) => p.id == 'spec-1')
          .specs,
      isNull,
    );
  });

  test('deleting equipment unlinks referencing sessions (#94)', () async {
    const bow = EquipmentProfile(
      id: 'e1',
      name: 'Doomed bow',
      type: EquipmentType.recurve,
    );
    const keeper = EquipmentProfile(
      id: 'e2',
      name: 'Keeper bow',
      type: EquipmentType.compound,
    );
    await repo.upsertEquipment(bow);
    await repo.upsertEquipment(keeper);
    await repo.syncSession(
      ScoringSession.forRound(wa18mRecurve, id: 's1', equipment: bow),
    );
    await repo.syncSession(
      ScoringSession.forRound(wa18mRecurve, id: 's2', equipment: keeper),
    );

    expect(await repo.sessionCountForEquipment('e1'), 1);

    await repo.deleteEquipment('e1');

    // The profile is gone; the referencing session survives,
    // untagged; the untouched one keeps its profile.
    expect((await repo.watchAllEquipment().first).map((p) => p.id), ['e2']);
    expect((await repo.loadSession('s1'))!.equipment, isNull);
    expect((await repo.loadSession('s2'))!.equipment!.id, 'e2');
    expect(await repo.sessionCountForEquipment('e1'), 0);
  });

  test('session round-trips through sync and load', () async {
    const bow = EquipmentProfile(
      id: 'e1',
      name: 'My bow',
      type: EquipmentType.recurve,
    );
    await repo.upsertEquipment(bow);

    var session = ScoringSession.forRound(
      wa18mRecurve,
      id: 's1',
      equipment: bow,
      practiceEnds: 1,
      practiceArrowsPerEnd: 3,
    );
    session = session.addArrow(
      const ScoredArrow(value: 10, isX: true, x: 0.1, y: 0),
    );
    session = session.addArrow(const ScoredArrow(value: 9));
    await repo.syncSession(session);

    session = session.beginScoring(faceChanged: false);
    session = session.addArrow(
      const ScoredArrow(
        value: 10,
        x: 0.2,
        y: -0.1,
        source: ArrowSource.recognized,
        engine: 'dartCv',
      ),
    );
    session = session.addArrow(const ScoredArrow(value: 8));
    session = session.undo();
    await repo.syncSession(session);

    final loaded = await repo.loadSession('s1');
    expect(loaded, isNotNull);
    expect(loaded!.round?.id, 'wa-18m-recurve');
    expect(loaded.equipment?.id, 'e1');
    expect(loaded.practiceEndsTotal, 1);
    expect(loaded.practiceArrows.length, 2);
    expect(loaded.practiceArrows.first.isX, isTrue);
    expect(loaded.practiceArrows.first.x, 0.1);
    expect(loaded.practiceArrows.first.engine, isNull);
    expect(loaded.scoringStarted, isTrue);
    expect(loaded.faceChangedAfterPractice, isFalse);
    // The undo must have removed the 8 from storage too.
    expect(loaded.arrows.length, 1);
    expect(loaded.arrows.single.value, 10);
    expect(loaded.arrows.single.x, 0.2);
    expect(loaded.arrows.single.source, ArrowSource.recognized);
    expect(loaded.arrows.single.engine, 'dartCv');
  });

  test('the new-paper marker round-trips', () async {
    var session = ScoringSession.forRound(wa18mRecurve, id: 'np1');
    for (var i = 0; i < 7; i++) {
      session = session.addArrow(const ScoredArrow(value: 9));
    }
    session = session.markNewFace();
    await repo.syncSession(session);

    final loaded = await repo.loadSession('np1');
    expect(loaded!.newFaceFromEnd, 3);
    // The current end (2) still shoots the old paper; fresh paper
    // starts at end 3.
    expect(loaded.currentEndIsNewFace, isFalse);
    session = loaded;
    for (var i = 0; i < 2; i++) {
      session = session.addArrow(const ScoredArrow(value: 9));
    }
    expect(session.currentEndIsNewFace, isTrue);
  });

  test(
    'completed ends persist in scorecard order and reload descending',
    () async {
      // Entered 9, 10, X, 7 (the issue's example): the stored rows and
      // the reloaded session must both read X, 10, 9, 7.
      var session = ScoringSession.forFreePractice(
        FreePracticeSpec(distanceM: 18, face: metricFace80),
        id: 'sc1',
      );
      session = session.addArrow(const ScoredArrow(value: 9));
      session = session.addArrow(const ScoredArrow(value: 10));
      session = session.addArrow(const ScoredArrow(value: 10, isX: true));
      session = session.addArrow(const ScoredArrow(value: 7));
      session = session.declareEnd();
      await repo.syncSession(session);

      // The rows themselves are the scorecard.
      final rows = await (db.select(
        db.arrows,
      )..where((t) => t.endId.equals('sc1:s0'))).get();
      expect([for (final row in rows) row.position], [0, 1, 2, 3]);
      expect([for (final row in rows) row.value], [10, 10, 9, 7]);
      expect([for (final row in rows) row.isX], [true, false, false, false]);

      final loaded = await repo.loadSession('sc1');
      expect(
        [for (final a in loaded!.completedEnds.single.arrows) a.notation],
        ['X', '10', '9', '7'],
      );
    },
  );

  test('free practice session round-trips', () async {
    var session = ScoringSession.forFreePractice(
      const FreePracticeSpec(distanceM: 30, face: metricFace80),
      id: 's2',
    );
    session = session.addArrow(const ScoredArrow(value: 7, spot: 2));
    session = session.addArrow(const ScoredArrow(value: 9, spot: 1));
    await repo.syncSession(session);

    final loaded = await repo.loadSession('s2');
    expect(loaded!.round, isNull);
    expect(loaded.freeSpec?.distanceM, 30);
    expect(loaded.freeSpec?.face.id, 'wa-80');
    expect([for (final a in loaded.arrows) a.value], [7, 9]);
    // Mid-end, the partial row restores hardened into a declared
    // end (#106 resume semantics) — one undo press reopens it,
    // dropping the boundary and the last arrow together.
    expect(loaded.freeEndLengths, [2]);
    final reopened = loaded.undo();
    expect(reopened.freeEndLengths, isEmpty);
    expect([for (final a in reopened.currentEndArrows) a.value], [7]);

    // Declared ends persist as end rows and restore in shape.
    session = session
        .declareEnd()
        .addArrow(const ScoredArrow(value: 9))
        .addArrow(const ScoredArrow(value: 8));
    await repo.syncSession(session);
    final reloaded = await repo.loadSession('s2');
    // The declared end, then the two-arrow partial hardened on
    // load — same one-undo reopen.
    expect(reloaded!.freeEndLengths, [2, 2]);
    expect(
      [for (final end in reloaded.completedEnds) end.arrows.length],
      [2, 2],
    );
    expect(reloaded.currentEndArrows, isEmpty);

    // A chosen count round-trips too (#106): the count persists,
    // the count discipline applies, no declared ends.
    final counted = ScoringSession.forFreePractice(
      FreePracticeSpec(distanceM: 30, face: metricFace80, arrowsPerEnd: 4),
      id: 's3',
    );
    await repo.syncSession(
      counted
          .addArrow(const ScoredArrow(value: 10))
          .addArrow(const ScoredArrow(value: 9))
          .addArrow(const ScoredArrow(value: 8))
          .addArrow(const ScoredArrow(value: 7))
          .addArrow(const ScoredArrow(value: 9)),
    );
    final reloadedCounted = await repo.loadSession('s3');
    expect(reloadedCounted!.arrowsPerEnd, 4);
    expect(reloadedCounted.freeEndLengths, isEmpty);
    expect(reloadedCounted.completedEndCount, 1);
    expect(reloadedCounted.currentEndArrows, hasLength(1));
  });

  test('unknown session id loads nothing', () async {
    expect(await repo.loadSession('nope'), isNull);
  });

  test('a blank bale session round-trips with positions (#193)', () async {
    var session = ScoringSession.forFreePractice(
      FreePracticeSpec(distanceM: 18, face: blankBale122, arrowsPerEnd: 3),
      id: 'blank-1',
    );
    session = session.addArrow(const ScoredArrow(value: 0, x: 0.1, y: -0.2));
    session = session.addArrow(const ScoredArrow(value: 0, x: -0.3, y: 0.05));
    await repo.syncSession(session);

    final restored = await repo.loadSession('blank-1');
    expect(restored!.round, isNull);
    expect(restored.freeSpec!.face.blankBale, isTrue);
    expect(restored.freeSpec!.face.id, 'blank-bale-122');
    expect(restored.arrows, hasLength(2));
    expect(restored.arrows.every((arrow) => arrow.hasPosition), isTrue);
    expect(restored.arrows.first.x, closeTo(0.1, 1e-9));
    expect(restored.arrows.first.y, closeTo(-0.2, 1e-9));
    expect(restored.arrows.map((arrow) => arrow.value), everyElement(0));

    final summary = (await repo.watchSessionSummaries().first).single;
    expect(summary.blankBale, isTrue);
    expect(summary.freeFaceName, 'Blank bale 122 cm');
    expect(summary.total, 0);
    expect(summary.arrowCount, 2);
  });

  test('session summaries apply the duplicate-spot rule per end', () async {
    var session = ScoringSession.forRound(wa18mRecurve, id: 'sum-2');
    // End 1 on the triple face: an X and a 9 share spot 0 — only
    // the 9 counts, the X scores M — and an 8 sits on spot 1.
    session = session.addArrow(
      const ScoredArrow(value: 10, isX: true, spot: 0, x: 0, y: 0),
    );
    session = session.addArrow(
      const ScoredArrow(value: 9, spot: 0, x: 0.1, y: 0),
    );
    session = session.addArrow(
      const ScoredArrow(value: 8, spot: 1, x: 0, y: 0),
    );
    // End 2: value-pad arrows carry no position — never penalized.
    session = session.addArrow(const ScoredArrow(value: 10));
    session = session.addArrow(const ScoredArrow(value: 10));
    session = session.addArrow(const ScoredArrow(value: 10));
    await repo.syncSession(session);

    final summary = (await repo.watchSessionSummaries().first).single;
    expect(summary.total, 47); // 9 + 8 + 30; the X was penalized
    expect(summary.xCount, 0);
    expect(summary.arrowCount, 6);
  });

  test('free-practice summaries never penalize (#207)', () async {
    var session = ScoringSession.forFreePractice(
      const FreePracticeSpec(distanceM: 18, face: face40Triple),
      id: 'sum-free',
    );
    // Two positioned arrows share spot 0 — a round would keep
    // only the 9; free practice keeps every score.
    session = session.addArrow(
      const ScoredArrow(value: 10, isX: true, spot: 0, x: 0, y: 0),
    );
    session = session.addArrow(
      const ScoredArrow(value: 9, spot: 0, x: 0.1, y: 0),
    );
    session = session.addArrow(
      const ScoredArrow(value: 8, spot: 1, x: 0, y: 0),
    );
    session = session.declareEnd();
    await repo.syncSession(session);

    final summary = (await repo.watchSessionSummaries().first).single;
    expect(summary.total, 27);
    expect(summary.xCount, 1);
    expect(summary.arrowCount, 3);
  });

  test('session summaries aggregate scoring arrows only', () async {
    var session = ScoringSession.forRound(
      wa18mRecurve,
      id: 'sum-1',
      practiceEnds: 1,
      practiceArrowsPerEnd: 3,
    );
    // Practice arrows must not show up in the summary.
    session = session.addArrow(
      const ScoredArrow(value: 10, isX: true, x: 0.1, y: 0),
    );
    session = session.addArrow(const ScoredArrow(value: 10));
    session = session.addArrow(const ScoredArrow(value: 9));
    session = session.beginScoring(faceChanged: false);
    session = session.addArrow(const ScoredArrow(value: 10, isX: true));
    session = session.addArrow(const ScoredArrow(value: 7));
    await repo.syncSession(session);

    final summaries = await repo.watchSessionSummaries().first;
    expect(summaries.length, 1);
    final summary = summaries.single;
    expect(summary.id, 'sum-1');
    expect(summary.roundName, 'WA Indoor 18 m — Recurve');
    expect(summary.total, 17);
    expect(summary.xCount, 1);
    expect(summary.arrowCount, 2);
    expect(summary.roundArrowCount, 60);
    expect(summary.isComplete, isFalse);
    expect(summary.canResume, isTrue);
  });

  test('sessions without arrows appear with zero aggregates', () async {
    await repo.syncSession(
      ScoringSession.forRound(wa18mRecurve, id: 'empty-1'),
    );
    final summaries = await repo.watchSessionSummaries().first;
    expect(summaries.single.id, 'empty-1');
    expect(summaries.single.total, 0);
    expect(summaries.single.arrowCount, 0);
    expect(summaries.single.canResume, isTrue);
  });

  test('completed sessions report as complete', () async {
    var session = ScoringSession.forFreePractice(
      const FreePracticeSpec(distanceM: 18, face: face40Triple),
      id: 'free-1',
    );
    session = session.addArrow(const ScoredArrow(value: 10));
    await repo.syncSession(session);

    final summaries = await repo.watchSessionSummaries().first;
    final free = summaries.single;
    // The label's pieces, not prose (#114): the UI composes the
    // localized "Free practice · 18 m · <face>" from these.
    expect(free.roundName, isNull);
    expect(free.freeDistanceM, 18);
    expect(free.freeFaceName, face40Triple.name);
    expect(free.roundArrowCount, isNull);
    expect(free.isComplete, isFalse);
    expect(free.canResume, isTrue);
  });

  test('ended sessions are final in history and restore', () async {
    var session = ScoringSession.forRound(wa18mRecurve, id: 'ended-1');
    for (var i = 0; i < 4; i++) {
      session = session.addArrow(const ScoredArrow(value: 9));
    }
    session = session.end();
    await repo.syncSession(session);

    final restored = await repo.loadSession('ended-1');
    expect(restored, isNotNull);
    expect(restored!.ended, isTrue);
    expect(restored.arrows, hasLength(4));
    expect(restored.completedEndCount, 1);
    expect(
      restored.addArrow(const ScoredArrow(value: 10)).arrows,
      hasLength(4),
    );
    expect(restored.undo().arrows, hasLength(4));

    final summary = (await repo.watchSessionSummaries().first).single;
    expect(summary.ended, isTrue);
    expect(summary.canResume, isFalse);
    expect(summary.isIncompleteRound, isFalse);
    expect(summary.completedEndCount, 1);
    expect(summary.totalEnds, 20);
  });

  test('photos attach per end and a retake replaces', () async {
    var session = ScoringSession.forRound(wa18mRecurve, id: 'photo-1');
    session = session.addArrow(const ScoredArrow(value: 10));
    await repo.syncSession(session);
    final endId = 'photo-1:s0';

    final captured = DateTime(2026, 3, 1, 10, 30);
    await repo.attachPhotoToEnd(
      endId: endId,
      contentHash: 'a' * 64,
      capturedAt: captured,
    );

    var photo = await repo.photoForEnd(endId);
    expect(photo, isNotNull);
    expect(photo!.contentHash, 'a' * 64);
    expect(photo.capturedAt, captured);

    // Retaking replaces instead of accumulating.
    await repo.attachPhotoToEnd(
      endId: endId,
      contentHash: 'b' * 64,
      capturedAt: captured.add(const Duration(minutes: 5)),
    );
    photo = await repo.photoForEnd(endId);
    expect(photo!.contentHash, 'b' * 64);
    expect(photo.capturedAt, captured.add(const Duration(minutes: 5)));
  });

  test('ends without photos return null', () async {
    expect(await repo.photoForEnd('no-such-end'), isNull);
  });

  test(
    'deleting a session removes its rows and reports photo orphans',
    () async {
      var first = ScoringSession.forRound(wa18mRecurve, id: 'del-1');
      first = first.addArrow(const ScoredArrow(value: 10));
      first = first.addArrow(const ScoredArrow(value: 9));
      first = first.addArrow(const ScoredArrow(value: 8));
      await repo.syncSession(first);
      final captured = DateTime(2026, 3, 1, 10, 30);

      var second = ScoringSession.forRound(wa18mRecurve, id: 'del-2');
      second = second.addArrow(const ScoredArrow(value: 7));
      await repo.syncSession(second);
      // Identical bytes attached to another session's end: the hash
      // must survive the first session's deletion.
      await repo.attachPhotoToEnd(
        endId: 'del-1:s0',
        contentHash: 'a' * 64,
        capturedAt: captured,
      );
      await repo.attachPhotoToEnd(
        endId: 'del-2:s0',
        contentHash: 'a' * 64,
        capturedAt: captured,
      );

      final sharedOrphans = await repo.deleteSession('del-1');
      expect(sharedOrphans, isEmpty);
      expect(await repo.loadSession('del-1'), isNull);
      expect(await repo.photoForEnd('del-1:s0'), isNull);
      expect(await repo.photoForEnd('del-2:s0'), isNotNull);
      final summaries = await repo.watchSessionSummaries().first;
      expect(summaries.map((s) => s.id), ['del-2']);

      // With the last reference gone the hash becomes an orphan.
      final orphans = await repo.deleteSession('del-2');
      expect(orphans, ['a' * 64]);
      expect(await repo.loadSession('del-2'), isNull);
      expect(await repo.photoForEnd('del-2:s0'), isNull);

      // Deleting an unknown id is a no-op.
      expect(await repo.deleteSession('nope'), isEmpty);
    },
  );

  test('a reflection round-trips and is deleted with its session', () async {
    await repo.syncSession(ScoringSession.forRound(wa18mRecurve, id: 'ref-1'));
    final createdAt = DateTime(2026, 3, 1, 10, 30);
    await repo.saveSessionReflection(
      SessionReflection(
        sessionId: 'ref-1',
        feeling: ReflectionFeeling.good,
        fitness: ReflectionFitness.high,
        mainFocus: ReflectionFocus.technique,
        focusDetails: 'Release',
        progress: ReflectionProgress.some,
        whatWentWell: 'Steady ends',
        whatCouldBeImproved: 'Follow-through',
        notes: 'Felt controlled',
        createdAt: createdAt,
        modifiedAt: createdAt,
      ),
    );

    final loaded = await repo.loadSessionReflection('ref-1');
    expect(loaded, isNotNull);
    expect(loaded!.feeling, ReflectionFeeling.good);
    expect(loaded.fitness, ReflectionFitness.high);
    expect(loaded.mainFocus, ReflectionFocus.technique);
    expect(loaded.focusDetails, 'Release');
    expect(loaded.progress, ReflectionProgress.some);
    expect(loaded.whatWentWell, 'Steady ends');
    expect(loaded.whatCouldBeImproved, 'Follow-through');
    expect(loaded.notes, 'Felt controlled');
    expect(loaded.createdAt, createdAt);

    await repo.deleteSession('ref-1');
    expect(await repo.loadSessionReflection('ref-1'), isNull);
  });

  test('the line-breaker rule round-trips', () async {
    await repo.syncSession(
      ScoringSession.forRound(wa18mRecurve, id: 'lb-1', lineBreaker: false),
    );
    expect((await repo.loadSession('lb-1'))!.lineBreaker, isFalse);

    // Default stays WA rules.
    await repo.syncSession(ScoringSession.forRound(wa18mRecurve, id: 'lb-2'));
    expect((await repo.loadSession('lb-2'))!.lineBreaker, isTrue);
  });

  test('the auto-begin flag round-trips (#77)', () async {
    await repo.syncSession(
      ScoringSession.forRound(
        wa18mRecurve,
        id: 'ab-1',
        practiceEnds: 2,
        autoBeginScoring: true,
      ),
    );
    expect((await repo.loadSession('ab-1'))!.autoBeginScoring, isTrue);

    // Default off — today's explicit button.
    await repo.syncSession(ScoringSession.forRound(wa18mRecurve, id: 'ab-2'));
    expect((await repo.loadSession('ab-2'))!.autoBeginScoring, isFalse);
  });

  test('the X-ring override round-trips', () async {
    // A Vegas-style 18 m session: X on where the face has none.
    await repo.syncSession(
      ScoringSession.forRound(wa18mRecurve, id: 'x-1', xRing: true),
    );
    final vegas = (await repo.loadSession('x-1'))!;
    expect(vegas.xRing, isTrue);
    expect(vegas.hasXRing, isTrue);

    // Null follows the face: no ring at 18 m, ring at 70 m.
    await repo.syncSession(ScoringSession.forRound(wa18mRecurve, id: 'x-2'));
    expect((await repo.loadSession('x-2'))!.hasXRing, isFalse);
    await repo.syncSession(ScoringSession.forRound(wa720Recurve, id: 'x-3'));
    expect((await repo.loadSession('x-3'))!.hasXRing, isTrue);

    // The history tile's X count appears only under the session's
    // own rule — the override decides, not the face alone.
    final summaries = await repo.watchSessionSummaries().first;
    expect(summaries.singleWhere((s) => s.id == 'x-1').hasXRing, isTrue);
    expect(summaries.singleWhere((s) => s.id == 'x-2').hasXRing, isFalse);
    expect(summaries.singleWhere((s) => s.id == 'x-3').hasXRing, isTrue);
  });

  test('upsert preserves createdAt and bumps modifiedAt', () async {
    await repo.upsertEquipment(
      const EquipmentProfile(
        id: 'ts-1',
        name: 'Bow',
        type: EquipmentType.recurve,
      ),
    );
    await Future<void>.delayed(const Duration(milliseconds: 10));
    await repo.upsertEquipment(
      const EquipmentProfile(
        id: 'ts-1',
        name: 'Renamed',
        type: EquipmentType.recurve,
      ),
    );
    final first = await (db.select(
      db.equipmentProfiles,
    )..where((t) => t.id.equals('ts-1'))).getSingle();
    await Future<void>.delayed(const Duration(milliseconds: 10));
    await repo.upsertEquipment(
      const EquipmentProfile(
        id: 'ts-1',
        name: 'Renamed',
        type: EquipmentType.recurve,
      ),
    );
    final row = await (db.select(
      db.equipmentProfiles,
    )..where((t) => t.id.equals('ts-1'))).getSingle();
    expect(row.name, 'Renamed');
    // Drift stores DateTimes at whole-second resolution, so equal
    // stamps are possible — what matters is that createdAt never
    // moves and modifiedAt never goes backwards.
    expect(row.createdAt, first.createdAt);
    expect(row.modifiedAt.isBefore(first.modifiedAt), isFalse);
  });

  test(
    'archiving hides from the dropdown but keeps sessions resolving',
    () async {
      const profile = EquipmentProfile(
        id: 'arc-1',
        name: 'Old bow',
        type: EquipmentType.longbow,
      );
      await repo.upsertEquipment(profile);
      await repo.syncSession(
        ScoringSession.forRound(wa18mRecurve, id: 'arc-s', equipment: profile),
      );

      await repo.setEquipmentArchived('arc-1', true);

      expect(await repo.watchEquipment().first, isEmpty);
      expect((await repo.watchAllEquipment().first).single.archived, isTrue);
      // Sessions keep resolving their equipment.
      expect((await repo.loadSession('arc-s'))!.equipment!.name, 'Old bow');

      // Editing an archived profile must not resurrect it.
      await repo.upsertEquipment(
        const EquipmentProfile(
          id: 'arc-1',
          name: 'Old bow renamed',
          type: EquipmentType.longbow,
        ),
      );
      expect(await repo.watchEquipment().first, isEmpty);
      expect((await repo.watchAllEquipment().first).single.archived, isTrue);

      // Restoring brings it back to the dropdown.
      await repo.setEquipmentArchived('arc-1', false);
      expect(
        (await repo.watchEquipment().first).single.name,
        'Old bow renamed',
      );
    },
  );
}
