import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:upshot/db/backup.dart';
import 'package:upshot/db/database.dart';
import 'package:upshot/db/repository.dart';
import 'package:upshot/domain/equipment.dart';
import 'package:upshot/domain/rounds.dart';
import 'package:upshot/domain/scoring_session.dart';
import 'package:upshot/domain/session.dart';
import 'package:upshot/photos/photo_store.dart';
import 'package:upshot/photos/run_record.dart';

RunRecord runRecord(String runId) => RunRecord(
  runId: runId,
  recordedAt: DateTime.utc(2026, 12, 18),
  engine: const RunEngine(id: 'peak', paramsVersion: 1),
  photo: const RunPhoto(contentHash: 'h', width: 10, height: 10),
  calibration: const RunCalibration(
    mode: RunCalibrationMode.manual,
    taps: [],
    homography: [1, 0, 0, 0, 1, 0, 0, 0, 1],
    autoAttempted: false,
    autoFailed: false,
    redone: false,
  ),
  candidates: const [],
  arrows: const [],
  context: const RunContext(
    faceId: 'f',
    discipline: 'indoor',
    distanceM: 18,
    lineBreaker: true,
    knownHoleCoverage: 0,
    degradedToManual: false,
  ),
);

void main() {
  // The round trip legitimately opens one path with sequential
  // AppDatabase instances (target closed by restore, then the
  // restored connection) — drift's same-executor warning is noise
  // here, not a race.
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  late Directory sourceDir;
  late Directory targetDir;
  late Directory tempDir;

  setUp(() async {
    sourceDir = await Directory.systemTemp.createTemp('backup_source');
    targetDir = await Directory.systemTemp.createTemp('backup_target');
    tempDir = await Directory.systemTemp.createTemp('backup_temp');
  });

  tearDown(() async {
    for (final dir in [sourceDir, targetDir, tempDir]) {
      if (await dir.exists()) await dir.delete(recursive: true);
    }
  });

  Uint8List bytesOf(String content) => Uint8List.fromList(content.codeUnits);

  /// Rewrites [entryName]'s compression method to 98 (PPMd), which
  /// ZipDecoder does not support, in both the local file header and
  /// the central directory. The compressed payload is left as-is:
  /// the decoder must refuse the entry before inflating it.
  Uint8List withUnsupportedCompression(Uint8List zip, String entryName) {
    final bytes = Uint8List.fromList(zip);
    final name = utf8.encode(entryName);

    bool nameAt(int offset) {
      if (offset + name.length > bytes.length) return false;
      for (var i = 0; i < name.length; i++) {
        if (bytes[offset + i] != name[i]) return false;
      }
      return true;
    }

    var patched = 0;
    for (var i = 0; i + 30 <= bytes.length; i++) {
      final sig =
          bytes[i] |
          (bytes[i + 1] << 8) |
          (bytes[i + 2] << 16) |
          (bytes[i + 3] << 24);
      if (sig == 0x04034b50) {
        final nameLen = bytes[i + 26] | (bytes[i + 27] << 8);
        if (nameLen == name.length && nameAt(i + 30)) {
          bytes[i + 8] = 98;
          bytes[i + 9] = 0;
          patched++;
        }
      } else if (sig == 0x02014b50 && i + 46 <= bytes.length) {
        final nameLen = bytes[i + 28] | (bytes[i + 29] << 8);
        if (nameLen == name.length && nameAt(i + 46)) {
          bytes[i + 10] = 98;
          bytes[i + 11] = 0;
          patched++;
        }
      }
    }
    expect(patched, 2, reason: 'local + central headers for $entryName');
    return bytes;
  }

  File dbFileIn(Directory dir) => File('${dir.path}/archery_scorer.sqlite');

  /// A complete little world: one round session with positioned
  /// arrows, its equipment, one stored photo attached to its first
  /// end, and one run-record sidecar on that photo.
  Future<(AppDatabase, DriftSessionRepository, LocalPhotoStore, String)>
  seedWorld(Directory dir) async {
    final db = AppDatabase.connect(NativeDatabase(dbFileIn(dir)));
    final repo = DriftSessionRepository(db);
    final store = LocalPhotoStore(() async => dir);

    await repo.upsertEquipment(
      const EquipmentProfile(
        id: 'e1',
        name: 'Target bow',
        type: EquipmentType.recurve,
      ),
    );
    final hash = await store.put(bytesOf('end photo bytes'));
    await store.appendRunRecord(hash, runRecord('run-1'));

    var session = ScoringSession.forRound(
      wa18mRecurve,
      id: 'seeded',
      equipment: const EquipmentProfile(
        id: 'e1',
        name: 'Target bow',
        type: EquipmentType.recurve,
      ),
    );
    session = session
        .addArrow(const ScoredArrow(value: 10, spot: 0, x: 0.1, y: 0.1))
        .addArrow(const ScoredArrow(value: 9, spot: 1, x: 0.2, y: -0.1))
        .addArrow(const ScoredArrow(value: 8, spot: 2, x: -0.1, y: 0.2));
    await repo.syncSession(session);
    await repo.attachPhotoToEnd(
      endId: session.endIdFor(isPractice: false, index: 0),
      contentHash: hash,
      capturedAt: DateTime(2026, 12, 18, 10),
    );
    return (db, repo, store, hash);
  }

  /// The failure-rejection harness: a target device with one row
  /// worth protecting, plus the restore call over [archiveFile].
  Future<void> expectRefused(
    File archiveFile,
    BackupFailureReason reason,
  ) async {
    final targetDb = AppDatabase.connect(NativeDatabase(dbFileIn(targetDir)));
    addTearDown(targetDb.close);
    await DriftSessionRepository(targetDb).upsertEquipment(
      const EquipmentProfile(
        id: 'keep',
        name: 'Keep',
        type: EquipmentType.other,
      ),
    );

    await expectLater(
      restoreBackup(
        archiveFile: archiveFile,
        db: targetDb,
        databaseFile: dbFileIn(targetDir),
        photoStore: LocalPhotoStore(() async => targetDir),
        tempDirectory: () async => tempDir,
      ),
      throwsA(isA<BackupException>().having((e) => e.reason, 'reason', reason)),
    );

    // The refusal left the database open and its row intact —
    // validation happens before any mutation.
    final profiles = await targetDb.select(targetDb.equipmentProfiles).get();
    expect(profiles.map((p) => p.id), ['keep']);
  }

  test('export → fresh device → import round-trips everything', () async {
    final (sourceDb, _, sourceStore, hash) = await seedWorld(sourceDir);

    final archive = await exportBackup(
      db: sourceDb,
      photoStore: sourceStore,
      tempDirectory: () async => tempDir,
      appVersion: '1.0.0+42',
    );
    expect(await archive.exists(), isTrue);
    expect(archive.lengthSync(), greaterThan(0));
    await sourceDb.close();

    // A fresh device with a little data of its own — replace-all
    // must sweep it.
    final targetDb = AppDatabase.connect(NativeDatabase(dbFileIn(targetDir)));
    final targetStore = LocalPhotoStore(() async => targetDir);
    await DriftSessionRepository(targetDb).upsertEquipment(
      const EquipmentProfile(id: 'old', name: 'Old', type: EquipmentType.other),
    );

    final manifest = await restoreBackup(
      archiveFile: archive,
      db: targetDb,
      databaseFile: dbFileIn(targetDir),
      photoStore: targetStore,
      tempDirectory: () async => tempDir,
    );
    expect(manifest.schemaVersion, targetDb.schemaVersion);
    expect(manifest.appVersion, '1.0.0+42');

    // The app opens a fresh connection over the replaced file —
    // exactly what refreshing the database provider does.
    final restoredDb = AppDatabase.connect(NativeDatabase(dbFileIn(targetDir)));
    addTearDown(restoredDb.close);
    final repo = DriftSessionRepository(restoredDb);

    final sessions = await repo.loadAllSessions();
    expect(sessions, hasLength(1));
    final session = sessions.single;
    expect(session.id, 'seeded');
    expect(session.round?.id, 'wa-18m-recurve');
    expect(session.arrows.map((a) => a.value), [10, 9, 8]);
    expect(session.arrows.map((a) => a.spot), [0, 1, 2]);
    expect(session.equipment?.name, 'Target bow');
    final profiles = await restoredDb
        .select(restoredDb.equipmentProfiles)
        .get();
    expect(profiles.map((p) => p.id), ['e1'], reason: 'replace-all swept old');

    final endId = session.endIdFor(isPractice: false, index: 0);
    expect((await repo.photoForEnd(endId))?.contentHash, hash);

    // Photos and sidecars came through the store, byte-identical.
    expect(await targetStore.get(hash), bytesOf('end photo bytes'));
    final records = await targetStore.runRecords(hash);
    expect(records.map((r) => r.runId), ['run-1']);
    expect(records.single.engine.id, 'peak');
  });

  test('a foreign file is refused without touching live data', () async {
    final junk = File('${tempDir.path}/junk.zip')
      ..writeAsBytesSync(bytesOf('definitely not a zip'));
    await expectRefused(junk, BackupFailureReason.notBackup);
  });

  test('a backup from a newer schema is refused', () async {
    final manifestJson = utf8.encode(
      '{"format":"upshot-backup","manifestVersion":1,'
      '"schemaVersion":99,"appVersion":"9.9.9",'
      '"createdAt":"2027-01-01T00:00:00.000"}',
    );
    final dbBytes = utf8.encode('irrelevant');
    final archive = Archive()
      ..add(ArchiveFile('manifest.json', manifestJson.length, manifestJson))
      ..add(ArchiveFile('archery_scorer.sqlite', dbBytes.length, dbBytes));
    final future = File('${tempDir.path}/future.zip')
      ..writeAsBytesSync(ZipEncoder().encodeBytes(archive));
    await expectRefused(future, BackupFailureReason.newerSchema);
  });

  test('photo bytes that do not match their hash are refused', () async {
    final (sourceDb, _, sourceStore, hash) = await seedWorld(sourceDir);
    final archive = await exportBackup(
      db: sourceDb,
      photoStore: sourceStore,
      tempDirectory: () async => tempDir,
    );
    await sourceDb.close();

    // Tamper: keep the entry name (the hash the DB references) but
    // swap the bytes — they no longer hash to it.
    final decoded = ZipDecoder().decodeBytes(await archive.readAsBytes());
    final tampered = Archive();
    for (final file in decoded.files) {
      final bytes = file.name.endsWith('.jpg')
          ? bytesOf('tampered bytes')
          : file.content;
      tampered.add(ArchiveFile(file.name, bytes.length, bytes));
    }
    final tamperedArchive = File('${tempDir.path}/tampered.zip')
      ..writeAsBytesSync(ZipEncoder().encodeBytes(tampered));

    await expectRefused(tamperedArchive, BackupFailureReason.corrupt);
    // Sanity: the hash we broke really was the referenced one.
    expect(hash, isNotEmpty);
  });

  test('a sidecar not named by a photo hash is refused', () async {
    final (sourceDb, _, sourceStore, _) = await seedWorld(sourceDir);
    final archive = await exportBackup(
      db: sourceDb,
      photoStore: sourceStore,
      tempDirectory: () async => tempDir,
    );
    await sourceDb.close();

    final decoded = ZipDecoder().decodeBytes(await archive.readAsBytes());
    final renamed = Archive();
    for (final file in decoded.files) {
      final name = file.name.endsWith('.runs.json')
          ? 'photos/not-a-hash.runs.json'
          : file.name;
      renamed.add(ArchiveFile(name, file.content.length, file.content));
    }
    final renamedArchive = File('${tempDir.path}/renamed.zip')
      ..writeAsBytesSync(ZipEncoder().encodeBytes(renamed));

    await expectRefused(renamedArchive, BackupFailureReason.corrupt);
  });

  test('a photo entry with unsupported compression is refused', () async {
    final (sourceDb, _, sourceStore, hash) = await seedWorld(sourceDir);
    final archive = await exportBackup(
      db: sourceDb,
      photoStore: sourceStore,
      tempDirectory: () async => tempDir,
    );
    await sourceDb.close();

    // archive 4.8 throws ArchiveUnsupportedException when an
    // entry's compression method is one the decoder does not
    // support. It must surface as a corrupt backup, not a raw
    // exception from the photo loop.
    final patched = withUnsupportedCompression(
      await archive.readAsBytes(),
      'photos/$hash.jpg',
    );
    final file = File('${tempDir.path}/unsupported.zip')
      ..writeAsBytesSync(patched);

    await expectRefused(file, BackupFailureReason.corrupt);
  });

  test('referenced-but-missing photos export without failing', () async {
    final (db, _, store, _) = await seedWorld(sourceDir);
    // A DB row pointing at a file that is not in the store.
    await DriftSessionRepository(db).attachPhotoToEnd(
      endId: 'seeded:s0',
      contentHash: '0' * 64,
      capturedAt: DateTime(2026, 12, 18, 11),
    );
    final archive = await exportBackup(
      db: db,
      photoStore: store,
      tempDirectory: () async => tempDir,
    );
    await db.close();
    expect(await archive.exists(), isTrue);
  });
}
