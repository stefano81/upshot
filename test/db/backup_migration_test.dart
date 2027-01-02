import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:flutter_test/flutter_test.dart';

import 'package:upshot/db/backup.dart';
import 'package:upshot/db/database.dart';
import 'package:upshot/db/repository.dart';
import 'package:upshot/domain/equipment.dart';
import 'package:upshot/photos/photo_store.dart';

void main() {
  // Restore legitimately opens the scratch and live paths with
  // sequential AppDatabase instances.
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  late Directory targetDir;
  late Directory tempDir;

  setUp(() async {
    targetDir = await Directory.systemTemp.createTemp('upshot-old-backup');
    tempDir = await Directory.systemTemp.createTemp('upshot-old-backup-temp');
  });

  tearDown(() async {
    for (final dir in [targetDir, tempDir]) {
      if (await dir.exists()) await dir.delete(recursive: true);
    }
  });

  test('a schema-v1 backup restores into the current app', () async {
    final manifest = BackupManifest(
      schemaVersion: 1,
      appVersion: '0.0.0',
      createdAt: DateTime.utc(2026, 1, 1),
    );
    final dbBytes = await File('test/fixtures/db/v1.sqlite').readAsBytes();
    final manifestBytes = utf8.encode(jsonEncode(manifest.toJson()));
    final archive = Archive()
      ..add(ArchiveFile('manifest.json', manifestBytes.length, manifestBytes))
      ..add(ArchiveFile('archery_scorer.sqlite', dbBytes.length, dbBytes));
    final archiveFile = File('${tempDir.path}/v1-backup.zip')
      ..writeAsBytesSync(ZipEncoder().encodeBytes(archive));

    final databaseFile = File('${targetDir.path}/archery_scorer.sqlite');
    final targetDb = AppDatabase.file(databaseFile);
    await DriftSessionRepository(targetDb).upsertEquipment(
      const EquipmentProfile(
        id: 'old-target-row',
        name: 'Replaced',
        type: EquipmentType.other,
      ),
    );

    final restoredManifest = await restoreBackup(
      archiveFile: archiveFile,
      db: targetDb,
      databaseFile: databaseFile,
      photoStore: LocalPhotoStore(() async => targetDir),
      tempDirectory: () async => tempDir,
    );
    expect(restoredManifest.schemaVersion, 1);

    final restoredDb = AppDatabase.file(databaseFile);
    addTearDown(restoredDb.close);
    final repo = DriftSessionRepository(restoredDb);

    // Replace-all removed the target's own row; the fixture's profile
    // is the only one left.
    expect(
      [for (final profile in await repo.watchAllEquipment().first) profile.id],
      ['fixture-equipment'],
    );

    final session = await repo.loadSession('fixture-session');
    expect(session, isNotNull);
    expect(session!.round?.id, 'wa-18m-recurve');
    expect(session.equipment?.name, 'Fixture bow');
    expect([for (final arrow in session.arrows) arrow.value], [10, 9, 8]);
    expect(
      [for (final arrow in session.arrows) arrow.engine],
      [null, null, null],
    );
    expect(session.lineBreaker, isTrue);
    expect(session.xRing, isNull);
    expect(session.autoBeginScoring, isFalse);
    expect(session.ended, isFalse);
  });
}
