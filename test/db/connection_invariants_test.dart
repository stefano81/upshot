import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:upshot/db/database.dart';
import 'package:upshot/domain/equipment.dart';

void main() {
  late Directory dir;
  late AppDatabase db;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('upshot-connection');
    db = AppDatabase.file(File('${dir.path}/connection.sqlite'));
    await db.customSelect('SELECT count(*) FROM sqlite_master').get();
  });

  tearDown(() async {
    await db.close();
    if (await dir.exists()) await dir.delete(recursive: true);
  });

  test('file connections enable foreign keys before opening', () async {
    final row = await db.customSelect('PRAGMA foreign_keys').getSingle();
    expect(row.read<int>('foreign_keys'), 1);
  });

  test('local and UTC DateTimes store the same epoch seconds', () async {
    final utc = DateTime.utc(2026, 1, 2, 3, 4, 5);
    final local = utc.toLocal();
    await db
        .into(db.equipmentProfiles)
        .insert(
          EquipmentProfilesCompanion.insert(
            id: 'utc-check',
            name: 'UTC check',
            type: EquipmentType.recurve,
            createdAt: utc,
            modifiedAt: local,
          ),
        );

    final row = await db
        .customSelect(
          'SELECT created_at, modified_at, typeof(created_at) AS type '
          "FROM equipment_profiles WHERE id = 'utc-check'",
        )
        .getSingle();
    final epochSeconds = utc.millisecondsSinceEpoch ~/ 1000;
    expect(row.read<int>('created_at'), epochSeconds);
    expect(row.read<int>('modified_at'), epochSeconds);
    expect(row.read<String>('type'), 'integer');
  });
}
