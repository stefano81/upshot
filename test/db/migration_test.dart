import 'dart:io';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:upshot/db/database.dart';
import 'package:upshot/db/repository.dart';
import 'package:upshot/domain/session.dart';
import 'package:upshot/domain/session_reflection.dart';

const _fixtureVersions = [1, 2, 3, 4, 5, 6, 7, 8, 9, 10];
const _baseTime = 1767225600; // 2026-01-01T00:00:00Z
const _photoHash =
    'a32a3975bfd8a55e40a00bcdc622b32b7fb95b887fb4c1c4d1873190bceecb88';

/// Opens a writable copy of a frozen fixture through the production
/// connection path, so migrations run with the app's PRAGMAs.
Future<AppDatabase> _openFixture(int version) async {
  final dir = await Directory.systemTemp.createTemp(
    'upshot-migration-v$version',
  );
  final copy = File('${dir.path}/fixture.sqlite');
  await File('test/fixtures/db/v$version.sqlite').copy(copy.path);
  final db = AppDatabase.file(copy);
  addTearDown(() async {
    await db.close();
    if (await dir.exists()) await dir.delete(recursive: true);
  });
  return db;
}

Future<AppDatabase> _freshDatabase() async {
  final db = AppDatabase.connect(NativeDatabase.memory());
  addTearDown(db.close);
  await db.customSelect('SELECT count(*) FROM sqlite_master').get();
  return db;
}

/// The parts of the schema migrations are responsible for, in a form
/// that ignores column order (ALTER TABLE appends columns, while a
/// fresh create places them in declaration order).
Future<Map<String, Object?>> _schemaShape(AppDatabase db) async {
  final tables =
      (await db
              .customSelect(
                'SELECT name FROM sqlite_master '
                "WHERE type = 'table' AND name NOT LIKE 'sqlite_%' ORDER BY name",
              )
              .get())
          .map((row) => row.read<String>('name'))
          .toList();

  final shape = <String, Object?>{'tables': tables};
  for (final table in tables) {
    final escaped = table.replaceAll('"', '""');
    final columns = await db
        .customSelect('PRAGMA table_info("$escaped")')
        .get();
    shape['columns:$table'] = {
      for (final column in columns)
        column.read<String>('name'): (
          column.read<String>('type'),
          column.read<int>('notnull'),
          column.read<String?>('dflt_value'),
          column.read<int>('pk'),
        ),
    };
    final foreignKeys = await db
        .customSelect('PRAGMA foreign_key_list("$escaped")')
        .get();
    shape['foreignKeys:$table'] = [
      for (final key in foreignKeys)
        (
          key.read<String>('table'),
          key.read<String>('from'),
          key.read<String>('to'),
        ),
    ];
  }

  final indexes = await db
      .customSelect(
        'SELECT name, tbl_name FROM sqlite_master '
        "WHERE type = 'index' AND sql IS NOT NULL ORDER BY name",
      )
      .get();
  shape['indexes'] = [
    for (final index in indexes)
      '${index.read<String>('name')}|${index.read<String>('tbl_name')}',
  ];
  return shape;
}

Future<int> _count(AppDatabase db, String sql) async {
  final row = await db.customSelect(sql).getSingle();
  return row.read<int>('count');
}

Future<void> _expectNoOrphans(AppDatabase db) async {
  expect(
    await _count(
      db,
      'SELECT count(*) AS count FROM ends e '
      'LEFT JOIN sessions s ON s.id = e.session_id '
      'WHERE s.id IS NULL',
    ),
    0,
    reason: 'ends.session_id',
  );
  expect(
    await _count(
      db,
      'SELECT count(*) AS count FROM arrows a '
      'LEFT JOIN ends e ON e.id = a.end_id '
      'WHERE e.id IS NULL',
    ),
    0,
    reason: 'arrows.end_id',
  );
  expect(
    await _count(
      db,
      'SELECT count(*) AS count FROM photos p '
      'LEFT JOIN ends e ON e.id = p.end_id '
      'WHERE e.id IS NULL',
    ),
    0,
    reason: 'photos.end_id',
  );
  expect(
    await _count(
      db,
      'SELECT count(*) AS count FROM session_reflections r '
      'LEFT JOIN sessions s ON s.id = r.session_id '
      'WHERE s.id IS NULL',
    ),
    0,
    reason: 'session_reflections.session_id',
  );
}

Future<void> _expectTimestampColumnsAreIntegers(
  AppDatabase db,
  int version,
) async {
  const columns = {
    'equipment_profiles': ['created_at', 'modified_at'],
    'sessions': ['date', 'created_at', 'modified_at'],
    'ends': ['created_at'],
    'arrows': ['created_at'],
    'photos': ['captured_at', 'created_at'],
    'session_reflections': ['created_at', 'modified_at'],
  };
  for (final entry in columns.entries) {
    if (version < 2 && entry.key == 'photos') continue;
    if (version < 10 && entry.key == 'session_reflections') continue;
    for (final column in entry.value) {
      final rows = await db
          .customSelect('SELECT typeof($column) AS type FROM ${entry.key}')
          .get();
      for (final row in rows) {
        expect(
          row.read<String>('type'),
          'integer',
          reason: '${entry.key}.$column',
        );
      }
    }
  }
}

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  for (final version in _fixtureVersions) {
    test(
      'a v$version fixture upgrades to current with its data intact',
      () async {
        final db = await _openFixture(version);
        final repo = DriftSessionRepository(db);

        // Force the lazy open/migration before inspecting anything.
        await db.customSelect('SELECT count(*) FROM sqlite_master').get();
        final fresh = await _freshDatabase();

        expect(
          (await db.customSelect('PRAGMA user_version').getSingle()).read<int>(
            'user_version',
          ),
          fresh.schemaVersion,
        );
        expect(
          (await db.customSelect('PRAGMA integrity_check').getSingle())
              .read<String>('integrity_check'),
          'ok',
        );
        expect(
          (await db.customSelect('PRAGMA foreign_keys').getSingle()).read<int>(
            'foreign_keys',
          ),
          1,
        );
        expect(await _schemaShape(db), await _schemaShape(fresh));
        await _expectNoOrphans(db);
        await _expectTimestampColumnsAreIntegers(db, version);

        // No seed or migration step added, removed, or rewrote rows.
        expect(
          await _count(db, 'SELECT count(*) AS count FROM equipment_profiles'),
          1,
        );
        expect(await _count(db, 'SELECT count(*) AS count FROM sessions'), 1);
        expect(await _count(db, 'SELECT count(*) AS count FROM ends'), 1);
        expect(await _count(db, 'SELECT count(*) AS count FROM arrows'), 3);
        expect(
          await _count(db, 'SELECT count(*) AS count FROM photos'),
          version >= 2 ? 1 : 0,
        );
        expect(
          await _count(db, 'SELECT count(*) AS count FROM session_reflections'),
          version >= 10 ? 1 : 0,
        );

        final session = await repo.loadSession('fixture-session');
        expect(session, isNotNull);
        expect(session!.round?.id, 'wa-18m-recurve');
        expect(session.equipment?.id, 'fixture-equipment');
        expect(session.equipment?.name, 'Fixture bow');
        expect(session.practiceEndsTotal, 1);
        expect(session.practiceArrowsPerEnd, 3);
        expect(session.scoringStarted, isTrue);
        expect(session.faceChangedAfterPractice, isFalse);
        expect(session.lineBreaker, version >= 4 ? isFalse : isTrue);
        expect(session.newFaceFromEnd, version >= 6 ? 1 : isNull);
        expect(session.xRing, version >= 7 ? isTrue : isNull);
        expect(session.autoBeginScoring, version >= 8 ? isTrue : isFalse);
        expect(session.ended, version >= 9 ? isTrue : isFalse);

        expect([for (final arrow in session.arrows) arrow.value], [10, 9, 8]);
        expect(
          [for (final arrow in session.arrows) arrow.isX],
          [true, false, false],
        );
        expect([for (final arrow in session.arrows) arrow.spot], [0, 1, 2]);
        expect(
          [for (final arrow in session.arrows) arrow.source],
          [ArrowSource.recognized, ArrowSource.manual, ArrowSource.corrected],
        );
        expect([
          for (final arrow in session.arrows) arrow.engine,
        ], version >= 3 ? ['dartCv', 'dartCv', 'dartCv'] : [null, null, null]);
        expect(session.arrows.first.x, closeTo(0.1, 1e-9));
        expect(session.arrows.first.y, closeTo(-0.2, 1e-9));

        if (version >= 5) {
          expect(session.equipment?.specs?.bow.drawWeightLb, 40);
          expect(session.equipment?.specs?.arrow.shaft, 'X10');
        } else {
          expect(session.equipment?.specs, isNull);
        }

        final photo = await repo.photoForEnd('fixture-session:s0');
        if (version >= 2) {
          expect(photo?.contentHash, _photoHash);
          expect(
            photo?.capturedAt.toUtc(),
            DateTime.fromMillisecondsSinceEpoch(
              (_baseTime + 9) * 1000,
              isUtc: true,
            ),
          );
        } else {
          expect(photo, isNull);
        }

        final reflection = await repo.loadSessionReflection('fixture-session');
        if (version >= 10) {
          expect(reflection, isNotNull);
          expect(reflection!.feeling, ReflectionFeeling.good);
          expect(reflection.fitness, ReflectionFitness.high);
          expect(reflection.mainFocus, ReflectionFocus.technique);
          expect(reflection.focusDetails, 'Release');
          expect(reflection.progress, ReflectionProgress.some);
          expect(reflection.notes, 'Fixture reflection');
        } else {
          expect(reflection, isNull);
        }
      },
    );
  }
}
