/// Content-addressed photo storage (docs/DESIGN.md, "Photo pipeline").
///
/// Files are named by the SHA-256 of their bytes, so identical photos
/// deduplicate for free and a future sync backend can verify
/// integrity by re-hashing. The interface is the seam: local files
/// today, a remote backup implementation later, callers unchanged.
///
/// Each photo also carries a run-record sidecar (M0 corpus capture,
/// ROADMAP Phase 3(a)): a `<hash>.runs.json` file holding one
/// [RunRecord] per recognition run executed on that photo. The
/// sidecar dies with the photo — [delete] removes both, so the
/// orphan-cleanup path needs no change.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:path/path.dart' as p;

import 'run_record.dart';

final _runRecordLocks = <String, Future<void>>{};

/// Runs [action] once every earlier action for [contentHash] has
/// settled — the one-at-a-time gate for sidecar read-modify-write
/// sequences. A sidecar is rewritten whole, so two overlapping
/// sequences on the same photo (an append racing the upload queue's
/// checkpoint) would silently drop the loser's records. The lock is
/// in-process, which is the only writer population there is.
Future<T> withRunRecordLock<T>(
  String contentHash,
  Future<T> Function() action,
) {
  final previous = _runRecordLocks[contentHash] ?? Future<void>.value();
  final run = previous.then((_) => action());
  final settled = run.then<void>((_) {}, onError: (_) {});
  _runRecordLocks[contentHash] = settled;
  unawaited(
    settled.whenComplete(
      () => _runRecordLocks.removeWhere(
        (hash, tail) => hash == contentHash && identical(tail, settled),
      ),
    ),
  );
  return run;
}

abstract class PhotoStore {
  /// Stores processed image bytes; returns the content hash (the
  /// store key). Idempotent: identical bytes are written once.
  Future<String> put(Uint8List bytes);

  /// The stored bytes, or null when the hash is unknown.
  Future<Uint8List?> get(String contentHash);

  /// Removes the photo *and* its run-record sidecar.
  Future<void> delete(String contentHash);

  Future<bool> exists(String contentHash);

  /// Appends [record] to the photo's run-record sidecar, creating it
  /// on first use.
  Future<void> appendRunRecord(String contentHash, RunRecord record);

  /// Replaces the photo's run-record sidecar wholesale — the upload
  /// queue's checkpoint (#44): markers (uploaded-at, attempts,
  /// backoff) persist as the queue progresses, so a kill mid-queue
  /// resumes without duplicates.
  Future<void> replaceRunRecords(String contentHash, List<RunRecord> records);

  /// The run records collected for [contentHash], oldest first.
  /// Empty when none; throws [FormatException] if the sidecar is
  /// corrupt (it is our own atomic write — corruption means
  /// something external touched it, and failing loudly beats
  /// silently dropping labels).
  Future<List<RunRecord>> runRecords(String contentHash);

  /// Every photo hash holding run records — the upload queue's
  /// enumeration (#44). Order is unspecified.
  Future<List<String>> photoHashesWithRunRecords();

  /// Removes every stored photo and sidecar — the replace-all
  /// restore path (#40). A remote implementation later answers to
  /// the same contract.
  Future<void> clear();
}

class LocalPhotoStore implements PhotoStore {
  /// [_baseDirectory] is resolved lazily on first use (the app's
  /// documents directory comes from an async API).
  LocalPhotoStore(this._baseDirectory);

  final Future<Directory> Function() _baseDirectory;

  Future<Directory> get _photosDirectory async {
    final base = await _baseDirectory();
    final directory = Directory(p.join(base.path, 'photos'));
    await directory.create(recursive: true);
    return directory;
  }

  Future<File> _fileFor(String contentHash) async =>
      File(p.join((await _photosDirectory).path, '$contentHash.jpg'));

  Future<File> _sidecarFor(String contentHash) async =>
      File(p.join((await _photosDirectory).path, '$contentHash.runs.json'));

  @override
  Future<String> put(Uint8List bytes) async {
    final contentHash = sha256.convert(bytes).toString();
    final file = await _fileFor(contentHash);
    if (!await file.exists()) {
      await file.writeAsBytes(bytes, flush: true);
    }
    return contentHash;
  }

  @override
  Future<Uint8List?> get(String contentHash) async {
    final file = await _fileFor(contentHash);
    if (!await file.exists()) return null;
    return Uint8List.fromList(await file.readAsBytes());
  }

  @override
  Future<void> delete(String contentHash) async {
    final file = await _fileFor(contentHash);
    if (await file.exists()) {
      await file.delete();
    }
    // The sidecar dies with the photo — labels without their image
    // are dead weight, and orphaned labels would outlive every
    // reference to them.
    final sidecar = await _sidecarFor(contentHash);
    if (await sidecar.exists()) {
      await sidecar.delete();
    }
  }

  @override
  Future<bool> exists(String contentHash) async {
    return (await _fileFor(contentHash)).exists();
  }

  @override
  Future<void> appendRunRecord(String contentHash, RunRecord record) =>
      withRunRecordLock(contentHash, () async {
        final sidecar = await _sidecarFor(contentHash);
        final records = await _readSidecar(sidecar);
        records.add(record);
        await _writeSidecar(sidecar, records);
      });

  @override
  Future<void> replaceRunRecords(
    String contentHash,
    List<RunRecord> records,
  ) async => _writeSidecar(await _sidecarFor(contentHash), records);

  @override
  Future<List<RunRecord>> runRecords(String contentHash) async =>
      await _readSidecar(await _sidecarFor(contentHash));

  @override
  Future<List<String>> photoHashesWithRunRecords() async {
    final directory = await _photosDirectory;
    if (!await directory.exists()) return [];
    final hashes = <String>[];
    // Crash-leftover temp files from the atomic sidecar write ride
    // along in the same listing (#71): swept here, a stray `.tmp`
    // never accumulates — and never reads as a record.
    await for (final entity in directory.list()) {
      if (entity is! File) continue;
      final name = entity.uri.pathSegments.last;
      if (name.endsWith('.runs.json')) {
        hashes.add(name.replaceAll('.runs.json', ''));
      } else if (name.endsWith('.runs.json.tmp')) {
        await entity.delete();
      }
    }
    return hashes;
  }

  @override
  Future<void> clear() async {
    // The whole photos directory is ours — nothing else writes
    // there. Recreated lazily on the next put().
    final directory = await _photosDirectory;
    if (await directory.exists()) {
      await directory.delete(recursive: true);
    }
  }

  /// Parses [sidecar] as the JSON array of run records; an absent
  /// file is an empty list.
  static Future<List<RunRecord>> _readSidecar(File sidecar) async {
    if (!await sidecar.exists()) return [];
    final decoded = jsonDecode(await sidecar.readAsString());
    if (decoded is! List) {
      throw const FormatException('run-record sidecar is not a list');
    }
    try {
      return [
        for (final record in decoded)
          RunRecord.fromJson(Map<String, Object?>.from(record as Map)),
      ];
    } on FormatException {
      rethrow;
    } on Object {
      // The queue's corrupt-sidecar path catches FormatException.
      // JSON type mismatches (a non-map element, a wrong-typed
      // field) arrive here as TypeError; normalize them so one bad
      // sidecar cannot abort the whole pass.
      throw const FormatException('run-record sidecar has an invalid record');
    }
  }

  /// Writes [records] atomically (temp file + rename): a crash
  /// mid-write must not corrupt the labels collected so far — or
  /// the queue's progress markers.
  static Future<void> _writeSidecar(File sidecar, List<RunRecord> records) =>
      _atomicWrite(sidecar, jsonEncode(records));

  static Future<void> _atomicWrite(File file, String contents) async {
    final temp = File('${file.path}.tmp');
    await temp.writeAsString(contents, flush: true);
    await temp.rename(file.path);
  }
}

/// The non-persisting implementation (2026-12-19 privacy decision:
/// photos exist on device only to share or to debug): everything in
/// memory, dying with the process. The capture and scoring flows
/// are unaffected — the photo-scoring UI already falls back to the
/// face view when bytes are missing (scoring_screen), so the one
/// loss is resuming an interrupted end's photo scoring after a
/// process kill, which costs a re-shot (accepted with the decision).
///
/// The DB `Photos` rows are still written for transient photos —
/// they are what the live viewer watches, and they carry a content
/// hash and timestamps, never image data. [drainInto] is the
/// durability upgrade path: flipping consent or the keep-photos
/// switch mid-session must not lose the photo being looked at.
class TransientPhotoStore implements PhotoStore {
  final _photos = <String, Uint8List>{};
  final _sidecars = <String, List<RunRecord>>{};

  @override
  Future<String> put(Uint8List bytes) async {
    final contentHash = sha256.convert(bytes).toString();
    // Deduplicate like the local store: identical bytes are stored
    // once, and a re-put must not overwrite (idempotence).
    _photos.putIfAbsent(contentHash, () => bytes);
    return contentHash;
  }

  @override
  Future<Uint8List?> get(String contentHash) async => _photos[contentHash];

  @override
  Future<void> delete(String contentHash) async {
    _photos.remove(contentHash);
    _sidecars.remove(contentHash);
  }

  @override
  Future<bool> exists(String contentHash) async =>
      _photos.containsKey(contentHash);

  @override
  Future<void> appendRunRecord(String contentHash, RunRecord record) async {
    _sidecars.putIfAbsent(contentHash, () => []).add(record);
  }

  @override
  Future<void> replaceRunRecords(
    String contentHash,
    List<RunRecord> records,
  ) async {
    _sidecars[contentHash] = List.of(records);
  }

  @override
  Future<List<RunRecord>> runRecords(String contentHash) async =>
      List.of(_sidecars[contentHash] ?? const <RunRecord>[]);

  @override
  Future<List<String>> photoHashesWithRunRecords() async =>
      List.of(_sidecars.keys);

  @override
  Future<void> clear() async {
    _photos.clear();
    _sidecars.clear();
  }

  /// Anything held? The durability upgrade's cheap pre-check: an
  /// empty store skips the drain entirely.
  bool get isNotEmpty => _photos.isNotEmpty || _sidecars.isNotEmpty;

  /// Copies everything into [target] and empties itself — the
  /// durability upgrade (consent granted, or the keep-photos switch
  /// flipped, mid-session). Called unawaited by the provider: a few
  /// file writes behind the swap, invisible to the UI.
  Future<void> drainInto(PhotoStore target) async {
    for (final entry in _photos.entries) {
      await target.put(entry.value);
    }
    for (final entry in _sidecars.entries) {
      if (entry.value.isNotEmpty) {
        await target.replaceRunRecords(entry.key, entry.value);
      }
    }
    await clear();
  }
}
