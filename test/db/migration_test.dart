import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:upshot/db/database.dart';

void main() {
  Future<AppDatabase> openLegacy(int userVersion) async {
    final dir = await Directory.systemTemp.createTemp('upshot-migration');
    final file = File('${dir.path}/legacy.sqlite');

    // A minimal legacy database: only the columns the migrations under
    // test touch. The ended column shipped in schema v9, before
    // reflections existed; the child tables carry just the columns the
    // v11 indexes cover.
    final db = AppDatabase.connect(
      NativeDatabase(
        file,
        setup: (raw) {
          raw.execute(
            'CREATE TABLE sessions '
            '(ended INTEGER NOT NULL DEFAULT 0)',
          );
          raw.execute('CREATE TABLE ends (session_id TEXT NOT NULL)');
          raw.execute('CREATE TABLE arrows (end_id TEXT NOT NULL)');
          raw.execute('CREATE TABLE photos (end_id TEXT NOT NULL)');
          raw.execute('PRAGMA user_version = $userVersion');
        },
      ),
    );
    addTearDown(() async {
      await db.close();
      if (await dir.exists()) await dir.delete(recursive: true);
    });
    return db;
  }

  test('a v9 database gains session reflections on upgrade', () async {
    final db = await openLegacy(9);

    expect(await db.select(db.sessionReflections).get(), isEmpty);
    final version = await db.customSelect('PRAGMA user_version').getSingle();
    expect(version.read<int>('user_version'), 11);
  });

  test('a v10 database gains the child-table lookup indexes', () async {
    final db = await openLegacy(10);

    final rows = await db
        .customSelect("SELECT name FROM sqlite_master WHERE type = 'index'")
        .get();
    final names = rows.map((row) => row.read<String>('name')).toSet();
    expect(
      names,
      containsAll(['ends_session_id', 'arrows_end_id', 'photos_end_id']),
    );
  });
}
