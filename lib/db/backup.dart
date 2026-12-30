/// Data portability (#40): the whole local dataset as one archive.
///
/// The bundle is a zip holding three things — a clean SQLite
/// snapshot of the database (`VACUUM INTO`, safe while the
/// connection is open), every photo the database references, and
/// each photo's run-record sidecar. Photos go through the
/// [PhotoStore] interface, not the file system, so orphans never
/// ride along (the set is driven by the `Photos` table) and the
/// same code keeps working over a remote store (#31).
///
/// Restore is **replace-all**: the snapshot replaces the live
/// database file (migrations run while validating, so an older
/// backup imports into a newer app) and the photo store is cleared
/// and rebuilt. App *preferences* (SharedPreferences) are not part
/// of the dataset and are deliberately left alone. Everything is
/// validated before anything is mutated — a corrupt or
/// wrong-version archive leaves the live data untouched.
library;

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:crypto/crypto.dart';
import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:path/path.dart' as p;

import '../photos/photo_store.dart';
import '../photos/run_record.dart';
import 'database.dart';

/// Why a restore refused — the UI maps each to a localized string;
/// [detail] carries the technical reason for developer mode.
class BackupException implements Exception {
  const BackupException(this.reason, [this.detail]);

  final BackupFailureReason reason;
  final String? detail;

  @override
  String toString() => detail == null ? reason.name : '${reason.name}: $detail';
}

enum BackupFailureReason {
  /// Not a zip, or missing the manifest/database entry.
  notBackup,

  /// Manifest present but malformed.
  malformed,

  /// From a newer app version than this build understands.
  newerSchema,

  /// The snapshot is not a readable database, or a photo's bytes do
  /// not hash to the name the database references.
  corrupt,
}

/// The archive's identity card: enough to refuse cleanly instead of
/// guessing at bytes.
class BackupManifest {
  const BackupManifest({
    required this.schemaVersion,
    required this.appVersion,
    required this.createdAt,
  });

  static const String formatName = 'upshot-backup';
  static const int manifestVersion = 1;

  /// The drift schema version of the snapshot inside.
  final int schemaVersion;

  /// The exporting app's `version+build` (lib/app_info.dart).
  final String appVersion;

  final DateTime createdAt;

  Map<String, Object?> toJson() => {
    'format': formatName,
    'manifestVersion': manifestVersion,
    'schemaVersion': schemaVersion,
    'appVersion': appVersion,
    'createdAt': createdAt.toIso8601String(),
  };

  factory BackupManifest.fromJson(Map<String, Object?> json) {
    if (json['format'] != formatName || json['schemaVersion'] is! int) {
      throw const BackupException(BackupFailureReason.notBackup);
    }
    if (json['manifestVersion'] is! int ||
        json['manifestVersion'] as int > manifestVersion) {
      throw const BackupException(BackupFailureReason.malformed);
    }
    final createdAt = DateTime.tryParse('${json['createdAt']}');
    if (createdAt == null) {
      throw const BackupException(BackupFailureReason.malformed);
    }
    return BackupManifest(
      schemaVersion: json['schemaVersion'] as int,
      appVersion: '${json['appVersion']}',
      createdAt: createdAt,
    );
  }
}

const _manifestEntry = 'manifest.json';
const _databaseEntry = 'archery_scorer.sqlite';
const _photosPrefix = 'photos/';
const _sidecarSuffix = '.runs.json';
const _photoSuffix = '.jpg';
final _sha256Hex = RegExp(r'^[0-9a-f]{64}$');

/// Writes the full backup archive and returns it. The caller owns
/// the file (typically the share sheet next); [tempDirectory] must
/// be writable but persistent enough for that.
Future<File> exportBackup({
  required AppDatabase db,
  required PhotoStore photoStore,
  required Future<Directory> Function() tempDirectory,
  String appVersion = 'unknown',
}) async {
  // A clean, WAL-safe snapshot without closing the connection.
  final snapshot = File(
    p.join(
      (await tempDirectory()).path,
      'upshot-snapshot-${DateTime.now().microsecondsSinceEpoch}.sqlite',
    ),
  );
  await db.customStatement(
    "VACUUM INTO '${snapshot.path.replaceAll("'", "''")}'",
  );

  final archive = Archive();
  final manifest = BackupManifest(
    schemaVersion: db.schemaVersion,
    appVersion: appVersion,
    createdAt: DateTime.now(),
  );
  _addBytes(
    archive,
    _manifestEntry,
    utf8.encode(const JsonEncoder.withIndent('  ').convert(manifest.toJson())),
  );
  final snapshotBytes = await snapshot.readAsBytes();
  archive.add(ArchiveFile(_databaseEntry, snapshotBytes.length, snapshotBytes));
  await snapshot.delete();

  // Only what the database references — the export is orphan-free
  // by construction. A referenced-but-missing photo file is skipped
  // (the delete path should have swept the row; a broken export is
  // worse than an honest hole).
  final hashes = (await db.select(db.photos).get())
      .map((row) => row.contentHash)
      .toSet();
  for (final hash in hashes) {
    final bytes = await photoStore.get(hash);
    if (bytes == null) continue;
    archive.add(
      ArchiveFile('$_photosPrefix$hash$_photoSuffix', bytes.length, bytes),
    );
    // A corrupt sidecar must not sink the export — the photo is the
    // primary artifact; the labels are best-effort.
    try {
      final records = await photoStore.runRecords(hash);
      if (records.isNotEmpty) {
        _addBytes(
          archive,
          '$_photosPrefix$hash$_sidecarSuffix',
          utf8.encode(jsonEncode([for (final r in records) r.toJson()])),
        );
      }
    } on FormatException {
      // Skipped deliberately.
    }
  }

  final bytes = ZipEncoder().encodeBytes(archive);
  final archiveFile = File(
    p.join(
      (await tempDirectory()).path,
      'upshot-backup-${DateTime.now().toIso8601String().split('T').first}.zip',
    ),
  );
  await archiveFile.writeAsBytes(bytes, flush: true);
  return archiveFile;
}

/// Validates and restores [archiveFile] (replace-all). [db] is
/// closed by this call; the caller must rebuild its database
/// provider afterwards. [databaseFile] is where the live database
/// lives — [AppDatabase.defaultFile]. The replaced file is parked
/// beside it as `.pre-restore` (one generation) rather than
/// deleted, so a failed or regretted restore is recoverable.
Future<BackupManifest> restoreBackup({
  required File archiveFile,
  required AppDatabase db,
  required File databaseFile,
  required PhotoStore photoStore,
  required Future<Directory> Function() tempDirectory,
}) async {
  // -- Read and validate everything before touching live data ----
  final Archive archive;
  try {
    archive = ZipDecoder().decodeBytes(await archiveFile.readAsBytes());
  } on Object {
    throw const BackupException(BackupFailureReason.notBackup);
  }
  final entries = <String, ArchiveFile>{
    for (final file in archive.files)
      if (file.isFile) file.name: file,
  };
  final manifestEntry = entries[_manifestEntry];
  final databaseEntry = entries[_databaseEntry];
  if (manifestEntry == null || databaseEntry == null) {
    throw const BackupException(BackupFailureReason.notBackup);
  }
  final BackupManifest manifest;
  try {
    manifest = BackupManifest.fromJson(_jsonMap(_bytesOf(manifestEntry)));
  } on BackupException {
    rethrow;
  } on Object {
    throw const BackupException(BackupFailureReason.malformed);
  }
  if (manifest.schemaVersion > db.schemaVersion) {
    throw const BackupException(BackupFailureReason.newerSchema);
  }

  // The snapshot must open as this app's database — drift validates
  // the schema version and runs migrations *here*, so an older
  // backup is upgraded in the scratch copy that later becomes the
  // live file. The scratch is only cleaned up when validation
  // fails; on success its (possibly migrated) bytes are the
  // restore source.
  final scratch = File(
    p.join(
      (await tempDirectory()).path,
      'upshot-restore-${DateTime.now().microsecondsSinceEpoch}.sqlite',
    ),
  );
  AppDatabase? validation;
  try {
    await scratch.writeAsBytes(_bytesOf(databaseEntry), flush: true);
    validation = AppDatabase.connect(NativeDatabase(scratch));
    // A query that must parse — catches non-SQLite bytes where the
    // lazy open alone would not.
    await validation.customSelect('SELECT count(*) FROM sqlite_master').get();
  } on Object catch (error) {
    await validation?.close();
    if (await scratch.exists()) await scratch.delete();
    throw BackupException(BackupFailureReason.corrupt, '$error');
  }

  // Photos must hash to the names the database will reference —
  // otherwise the restored archive would point at files that do not
  // exist. Checked on the raw entry bytes before any mutation.
  final photos = <String, Uint8List>{};
  final sidecars = <String, List<RunRecord>>{};
  try {
    for (final entry in entries.values) {
      if (!entry.name.startsWith(_photosPrefix)) continue;
      final basename = p.basename(entry.name);
      if (basename.endsWith(_sidecarSuffix)) {
        final hash = basename.substring(
          0,
          basename.length - _sidecarSuffix.length,
        );
        // Sidecars are named by the photo's sha-256; anything else
        // would become an arbitrary file name in the photo store.
        if (!_sha256Hex.hasMatch(hash)) {
          throw const BackupException(BackupFailureReason.corrupt);
        }
        final decoded = jsonDecode(utf8.decode(_bytesOf(entry)));
        if (decoded is! List) {
          throw const BackupException(BackupFailureReason.corrupt);
        }
        sidecars[hash] = [
          for (final record in decoded)
            RunRecord.fromJson(Map<String, Object?>.from(record as Map)),
        ];
      } else if (basename.endsWith(_photoSuffix)) {
        final hash = basename.substring(
          0,
          basename.length - _photoSuffix.length,
        );
        photos[hash] = _bytesOf(entry);
      }
    }
    photos.forEach((hash, bytes) {
      if (sha256.convert(bytes).toString() != hash) {
        throw const BackupException(BackupFailureReason.corrupt);
      }
    });
  } on BackupException {
    await validation.close();
    await scratch.delete();
    rethrow;
  } on Object catch (error) {
    // archive 4.8 throws ArchiveUnsupportedException (not a
    // BackupException) when an entry's compression method is one
    // the decoder does not support — a foreign or damaged zip.
    // Clean up and report it as a corrupt backup, not a raw crash.
    await validation.close();
    await scratch.delete();
    throw BackupException(BackupFailureReason.corrupt, '$error');
  }

  // -- Replace (the caller confirmed the destructive step) --------
  await validation.close();
  await db.close();

  // Stale WAL/SHM would corrupt the restored file on next open.
  // After a clean close these are usually already gone; deleting
  // crash leftovers is safe (they are derived files).
  for (final stale in [
    File('${databaseFile.path}-wal'),
    File('${databaseFile.path}-shm'),
  ]) {
    if (await stale.exists()) await stale.delete();
  }

  // The swap parks the old file instead of deleting it: nothing is
  // destroyed until the snapshot is in place, a failed move rolls
  // back, and the parked copy is the undo for a regretted restore
  // (the next restore replaces it — at most one is kept).
  final parked = File('${databaseFile.path}.pre-restore');
  if (await parked.exists()) await parked.delete();
  if (await databaseFile.exists()) {
    await databaseFile.rename(parked.path);
  }
  try {
    await scratch.rename(databaseFile.path);
  } on Object {
    await parked.rename(databaseFile.path);
    rethrow;
  }

  await photoStore.clear();
  for (final entry in photos.entries) {
    // put() recomputes the hash — already verified above.
    await photoStore.put(entry.value);
  }
  for (final entry in sidecars.entries) {
    for (final record in entry.value) {
      await photoStore.appendRunRecord(entry.key, record);
    }
  }

  return manifest;
}

void _addBytes(Archive archive, String name, List<int> bytes) =>
    archive.add(ArchiveFile(name, bytes.length, bytes));

Uint8List _bytesOf(ArchiveFile file) => file.content;

Map<String, Object?> _jsonMap(Uint8List bytes) {
  final decoded = jsonDecode(utf8.decode(bytes));
  if (decoded is! Map) {
    throw const BackupException(BackupFailureReason.malformed);
  }
  return Map<String, Object?>.from(decoded);
}
