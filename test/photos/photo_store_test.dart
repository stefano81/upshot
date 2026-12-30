import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';

import 'package:upshot/photos/photo_store.dart';
import 'package:upshot/photos/run_record.dart';

void main() {
  late Directory tempDir;
  late LocalPhotoStore store;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('photo_store_test');
    store = LocalPhotoStore(() async => tempDir);
  });

  tearDown(() async {
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  Uint8List bytesOf(String content) => Uint8List.fromList(content.codeUnits);

  test('put returns the sha-256 hash and stores a .jpg file', () async {
    final hash = await store.put(bytesOf('hello photo'));
    expect(hash, hasLength(64));
    expect(hash, matches(RegExp(r'^[0-9a-f]{64}$')));
    final file = File('${tempDir.path}/photos/$hash.jpg');
    expect(await file.exists(), isTrue);
    expect(await file.readAsBytes(), bytesOf('hello photo'));
  });

  test('get round-trips, null for unknown hashes', () async {
    final hash = await store.put(bytesOf('hello photo'));
    expect(await store.get(hash), bytesOf('hello photo'));
    expect(await store.get('0' * 64), isNull);
  });

  test('identical bytes deduplicate to one file', () async {
    final first = await store.put(bytesOf('same'));
    final second = await store.put(bytesOf('same'));
    expect(second, first);
    final photosDir = Directory('${tempDir.path}/photos');
    expect(await photosDir.list().length, 1);
  });

  test('delete removes the file; exists tracks it', () async {
    final hash = await store.put(bytesOf('gone soon'));
    expect(await store.exists(hash), isTrue);
    await store.delete(hash);
    expect(await store.exists(hash), isFalse);
    expect(await store.get(hash), isNull);
    // Deleting again is not an error.
    await store.delete(hash);
  });

  RunRecord record(String runId) => RunRecord(
    runId: runId,
    recordedAt: DateTime.utc(2026, 12, 17),
    engine: const RunEngine(id: 'peak', paramsVersion: 1),
    photo: RunPhoto(contentHash: 'h', width: 10, height: 10),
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

  test('run records append to the sidecar and read back in order', () async {
    final hash = await store.put(bytesOf('with sidecar'));
    await store.appendRunRecord(hash, record('run-1'));
    await store.appendRunRecord(hash, record('run-2'));

    final records = await store.runRecords(hash);
    expect(records.map((r) => r.runId), ['run-1', 'run-2']);
    // The records survive the real JSON file round trip.
    expect(records.last.engine.id, 'peak');
    expect(records.first.calibration.homography, [1, 0, 0, 0, 1, 0, 0, 0, 1]);
  });

  test('concurrent appends to one sidecar are all kept', () async {
    final hash = await store.put(bytesOf('racing appends'));
    await Future.wait([
      for (var i = 0; i < 10; i++)
        store.appendRunRecord(hash, record('run-$i')),
    ]);

    final records = await store.runRecords(hash);
    expect(records.map((r) => r.runId).toSet(), {
      for (var i = 0; i < 10; i++) 'run-$i',
    });
  });

  test('unknown hashes have no run records', () async {
    expect(await store.runRecords('0' * 64), isEmpty);
  });

  test('crash-leftover tmp sidecars are swept on enumeration (#71)', () async {
    final hash = await store.put(bytesOf('swept'));
    await store.appendRunRecord(hash, record('run-1'));
    final stray = File('${tempDir.path}/photos/$hash.runs.json.tmp');
    await stray.writeAsString('[partial');
    expect(await stray.exists(), isTrue);

    final hashes = await store.photoHashesWithRunRecords();

    // The stray never reads as a record, and the same listing that
    // saw it deleted it.
    expect(hashes, [hash]);
    expect(await stray.exists(), isFalse);
  });

  test('delete removes the sidecar with the photo', () async {
    final hash = await store.put(bytesOf('gone soon'));
    await store.appendRunRecord(hash, record('run-1'));
    await store.delete(hash);
    expect(await store.runRecords(hash), isEmpty);
    expect(
      await File('${tempDir.path}/photos/$hash.runs.json').exists(),
      isFalse,
    );
  });

  test('a corrupt sidecar fails loudly on read', () async {
    final hash = await store.put(bytesOf('corrupt neighbor'));
    await File('${tempDir.path}/photos/$hash.runs.json')
        .writeAsString('not json at all');
    expect(() => store.runRecords(hash), throwsFormatException);
  });

  test('wrong-shaped records fail as FormatException', () async {
    final hash = await store.put(bytesOf('wrong shapes'));
    final sidecar = File('${tempDir.path}/photos/$hash.runs.json');

    // Valid JSON, but the list element is not a record map.
    await sidecar.writeAsString('[1]');
    await expectLater(store.runRecords(hash), throwsFormatException);

    // A record map with a wrong-typed field must fail the same way,
    // not leak a TypeError through the queue's FormatException catch.
    final valid = record('run-1').toJson()..['runId'] = 1;
    await sidecar.writeAsString(jsonEncode([valid]));
    await expectLater(store.runRecords(hash), throwsFormatException);
  });

  group('TransientPhotoStore', () {
    late TransientPhotoStore transient;

    setUp(() {
      transient = TransientPhotoStore();
    });

    test('put/get round-trip; identical bytes deduplicate', () async {
      final first = await transient.put(bytesOf('in memory'));
      final second = await transient.put(bytesOf('in memory'));
      expect(second, first);
      expect(await transient.get(first), bytesOf('in memory'));
      expect(await transient.get('0' * 64), isNull);
      expect(await transient.exists(first), isTrue);
    });

    test('delete removes the photo and its sidecar; clear empties', () async {
      final hash = await transient.put(bytesOf('ephemeral'));
      await transient.appendRunRecord(hash, record('run-1'));
      await transient.delete(hash);
      expect(await transient.get(hash), isNull);
      expect(await transient.runRecords(hash), isEmpty);
      expect(await transient.photoHashesWithRunRecords(), isEmpty);

      final other = await transient.put(bytesOf('kept briefly'));
      await transient.appendRunRecord(other, record('run-2'));
      expect(transient.isNotEmpty, isTrue);
      await transient.clear();
      expect(transient.isNotEmpty, isFalse);
      expect(await transient.photoHashesWithRunRecords(), isEmpty);
    });

    test('run records append in order and read back as a copy', () async {
      final hash = await transient.put(bytesOf('with sidecar'));
      await transient.appendRunRecord(hash, record('run-1'));
      await transient.appendRunRecord(hash, record('run-2'));
      expect((await transient.runRecords(hash)).map((r) => r.runId), [
        'run-1',
        'run-2',
      ]);
      // The returned list is a copy — mutating it must not corrupt
      // the store (the upload queue rewrites records in place).
      final records = await transient.runRecords(hash);
      records.clear();
      expect(await transient.runRecords(hash), hasLength(2));
      expect(await transient.photoHashesWithRunRecords(), contains(hash));
    });

    test(
      'drainInto moves photos and sidecars to the target, then empties',
      () async {
        final hash = await transient.put(bytesOf('drain me'));
        await transient.appendRunRecord(hash, record('run-1'));
        await transient.appendRunRecord(hash, record('run-2'));

        await transient.drainInto(store);
        // The target (the local store under tempDir) now holds both.
        expect(await store.get(hash), bytesOf('drain me'));
        expect((await store.runRecords(hash)).map((r) => r.runId), [
          'run-1',
          'run-2',
        ]);
        // The transient store gave everything up.
        expect(transient.isNotEmpty, isFalse);
        expect(await transient.get(hash), isNull);
        expect(await transient.runRecords(hash), isEmpty);
      },
    );
  });
}
