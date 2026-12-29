import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:upshot/db/database.dart';

void main() {
  test('a v9 database gains session reflections on upgrade', () async {
    final dir = await Directory.systemTemp.createTemp('upshot-migration');
    final file = File('${dir.path}/v9.sqlite');

    // A minimal v9 database: the ended column shipped in schema v9,
    // before reflections existed.
    final db = AppDatabase.connect(
      NativeDatabase(
        file,
        setup: (raw) {
          raw.execute(
            'CREATE TABLE sessions '
            '(ended INTEGER NOT NULL DEFAULT 0)',
          );
          raw.execute('PRAGMA user_version = 9');
        },
      ),
    );
    addTearDown(() async {
      await db.close();
      if (await dir.exists()) await dir.delete(recursive: true);
    });

    expect(await db.select(db.sessionReflections).get(), isEmpty);
    final version = await db.customSelect('PRAGMA user_version').getSingle();
    expect(version.read<int>('user_version'), 10);
  });
}
