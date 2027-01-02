import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:upshot/db/database.dart';
import 'package:upshot/db/repository.dart';
import 'package:upshot/domain/equipment.dart';
import 'package:upshot/domain/rounds.dart';
import 'package:upshot/domain/scoring_session.dart';
import 'package:upshot/domain/session.dart';
import 'package:upshot/domain/session_reflection.dart';

void main() {
  late Directory dir;
  late AppDatabase db;
  late DriftSessionRepository repo;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('upshot-enums');
    db = AppDatabase.file(File('${dir.path}/enums.sqlite'));
    repo = DriftSessionRepository(db);
    await db.customSelect('SELECT count(*) FROM sqlite_master').get();
  });

  tearDown(() async {
    await db.close();
    if (await dir.exists()) await dir.delete(recursive: true);
  });

  test('an unknown equipment type name reads as other', () async {
    await db.customStatement(
      'INSERT INTO equipment_profiles '
      '(id, name, type, created_at, modified_at, archived) '
      "VALUES ('future-bow', 'Future bow', 'futureBow', 0, 0, 0)",
    );

    final profile = (await repo.watchEquipment().first).single;
    expect(profile.name, 'Future bow');
    expect(profile.type, EquipmentType.other);
  });

  test('an unknown arrow source reads as manual, not recognized', () async {
    await repo.syncSession(
      ScoringSession.forRound(
        wa18mRecurve,
        id: 'enum-arrow',
      ).addArrow(const ScoredArrow(value: 9)),
    );
    await db.customStatement(
      'INSERT INTO arrows '
      '(id, end_id, position, value, is_x, spot, source, created_at) '
      "VALUES ('enum-arrow:s0:a1', 'enum-arrow:s0', 1, 8, 0, 0, "
      "'futureSource', 0)",
    );

    final session = await repo.loadSession('enum-arrow');
    expect(session, isNotNull);
    expect(session!.arrows, hasLength(2));
    expect(session.arrows[1].value, 8);
    expect(session.arrows[1].source, ArrowSource.manual);
  });

  test('unknown reflection enum names read as unanswered', () async {
    await repo.syncSession(
      ScoringSession.forRound(wa18mRecurve, id: 'enum-reflection'),
    );
    final now = DateTime.utc(2026, 1, 2, 3, 4, 5);
    await repo.saveSessionReflection(
      SessionReflection(
        sessionId: 'enum-reflection',
        feeling: ReflectionFeeling.good,
        fitness: ReflectionFitness.high,
        mainFocus: ReflectionFocus.technique,
        progress: ReflectionProgress.some,
        focusDetails: 'Release',
        notes: 'Keep me',
        createdAt: now,
        modifiedAt: now,
      ),
    );
    await db.customStatement(
      'UPDATE session_reflections SET '
      "feeling = 'futureFeeling', "
      "fitness = 'futureFitness', "
      "main_focus = 'futureFocus', "
      "progress = 'futureProgress' "
      "WHERE session_id = 'enum-reflection'",
    );

    final reflection = await repo.loadSessionReflection('enum-reflection');
    expect(reflection, isNotNull);
    expect(reflection!.feeling, isNull);
    expect(reflection.fitness, isNull);
    expect(reflection.mainFocus, isNull);
    expect(reflection.progress, isNull);
    expect(reflection.focusDetails, 'Release');
    expect(reflection.notes, 'Keep me');
  });
}
