import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:archery_scorer/db/database.dart';
import 'package:archery_scorer/db/repository.dart';
import 'package:archery_scorer/domain/equipment.dart';
import 'package:archery_scorer/domain/rounds.dart';
import 'package:archery_scorer/domain/scoring_session.dart';
import 'package:archery_scorer/domain/session.dart';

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
    session = session.addArrow(const ScoredArrow(value: 10, x: 0.2, y: -0.1));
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
    expect(loaded.scoringStarted, isTrue);
    expect(loaded.faceChangedAfterPractice, isFalse);
    // The undo must have removed the 8 from storage too.
    expect(loaded.arrows.length, 1);
    expect(loaded.arrows.single.value, 10);
    expect(loaded.arrows.single.x, 0.2);
    expect(loaded.arrows.single.source, ArrowSource.manual);
  });

  test('free practice session round-trips', () async {
    var session = ScoringSession.forFreePractice(
      const FreePracticeSpec(
        distanceM: 30,
        face: metricFace80,
        arrowsPerEnd: 6,
      ),
      id: 's2',
    );
    session = session.addArrow(const ScoredArrow(value: 7, spot: 2));
    await repo.syncSession(session);

    final loaded = await repo.loadSession('s2');
    expect(loaded!.round, isNull);
    expect(loaded.freeSpec?.distanceM, 30);
    expect(loaded.freeSpec?.face.id, 'wa-80');
    expect(loaded.freeSpec?.arrowsPerEnd, 6);
    expect(loaded.arrows.single.value, 7);
    expect(loaded.arrows.single.spot, 2);
  });

  test('unknown session id loads nothing', () async {
    expect(await repo.loadSession('nope'), isNull);
  });
}
