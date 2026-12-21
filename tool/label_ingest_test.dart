/// The label-ingestion gate's batch runner (tooling, not app code):
/// runs app-exported calibration run records through
/// `ingestLabelRecord` against a directory of original photos, and
/// prints the per-record verdicts a labeling batch needs.
///
/// Usage (the tool pattern: a test, because the recognition stack
/// only builds under `flutter test`):
/// ```
/// flutter test tool/label_ingest_test.dart \
///   --dart-define=RECORDS=/path/to/records.json \
///   --dart-define=PHOTOS=/path/to/originals
/// ```
///
/// - `RECORDS` — the share sheet's export: one run record's JSON,
///   or the JSON array the photo viewer's share action produces.
///   Prints appear at the end of the run (`flutter test` buffers).
/// - `PHOTOS` — the ORIGINAL photos as the app received them
///   (before its `processPhoto` re-encode; camera-roll copies work
///   when the picker passed them through unscaled). Each photo is
///   re-processed exactly as capture did and indexed by the SHA-256
///   the photo store keys on; records match photos by that hash.
///
/// The output ends with the batch summary (accepted/total) and the
/// photos that matched no record — the negatives candidates.
library;

// print() is the harness's output interface, not stray app logging.
// ignore_for_file: avoid_print

import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:upshot/photos/label_ingest.dart';
import 'package:upshot/photos/photo_processing.dart';

const _recordsPath = String.fromEnvironment('RECORDS');
const _photosDirPath = String.fromEnvironment('PHOTOS');

void main() {
  test('label ingestion gate', () {
    if (_recordsPath.isEmpty || _photosDirPath.isEmpty) {
      throw ArgumentError('RECORDS and PHOTOS are required');
    }

    // -- The records: one exported object or the share array. --------
    final exported = jsonDecode(File(_recordsPath).readAsStringSync());
    final recordMaps = <Map<String, Object?>>[
      if (exported is List)
        for (final record in exported) Map<String, Object?>.from(record as Map)
      else if (exported is Map)
        Map<String, Object?>.from(exported),
    ];
    if (recordMaps.isEmpty) {
      throw ArgumentError('RECORDS held no run records');
    }

    // -- The photos: originals indexed by their processed hash. ------
    final photoByHash = <String, String>{};
    final unusable = <String, String>{};
    final photosDir = Directory(_photosDirPath);
    if (!photosDir.existsSync()) {
      throw ArgumentError('PHOTOS directory does not exist');
    }
    for (final entity in photosDir.listSync()) {
      if (entity is! File) continue;
      if (entity.uri.pathSegments.last.startsWith('.')) continue;
      try {
        final hash = sha256
            .convert(processPhoto(entity.readAsBytesSync()))
            .toString();
        photoByHash[hash] = entity.path;
      } on ArgumentError catch (error) {
        unusable[entity.path] = error.message.toString();
      }
    }

    // -- Every record through the gate. -------------------------------
    final referencedHashes = <String>{};
    var accepted = 0;
    for (final map in recordMaps) {
      if (_processRecord(map, photoByHash, referencedHashes)) accepted++;
    }

    // -- The summary and the negatives candidates. --------------------
    final negatives = [
      ...photoByHash.entries.where(
        (entry) => !referencedHashes.contains(entry.key),
      ),
    ]..sort((a, b) => a.value.compareTo(b.value));
    print('');
    print('accepted $accepted of ${recordMaps.length} records');
    if (negatives.isNotEmpty) {
      print('photos matching no record (negatives candidates):');
      for (final entry in negatives) {
        print('  ${entry.value} (${entry.key})');
      }
    }
    if (unusable.isNotEmpty) {
      print('photos the pipeline rejected (not candidates):');
      for (final entry in unusable.entries) {
        print('  ${entry.key} — ${entry.value}');
      }
    }
  }, timeout: const Timeout(Duration(minutes: 10)));
}

/// Runs one record through the gate and prints its report; returns
/// whether it was accepted. Total on any shape of input — a batch
/// must survive its worst record.
bool _processRecord(
  Map<String, Object?> map,
  Map<String, String> photoByHash,
  Set<String> referencedHashes,
) {
  final runId = map['runId'] as String? ?? '(no runId)';
  print('=== record $runId ===');
  try {
    final contentHash = (map['photo'] as Map?)?['contentHash'] as String?;
    if (contentHash == null) {
      print('  REJECTED — the record carries no photo.contentHash');
      return false;
    }
    // Referenced even on rejection below, so the photo never lists
    // as a negatives candidate for a record that failed parsing.
    referencedHashes.add(contentHash);
    final photoPath = photoByHash[contentHash];
    if (photoPath == null) {
      print(
        '  REJECTED — no photo hashes to $contentHash '
        '(photos must be the ORIGINALS, pre-processPhoto)',
      );
      return false;
    }
    final report = ingestLabelRecord(
      recordJson: map,
      photoBytes: File(photoPath).readAsBytesSync(),
    );
    print(
      '  photo: ${photoPath.split('/').last} '
      '(hash ${report.hashMatched ? 'matched' : 'MISMATCHED'})',
    );
    print('  face: ${report.face == null ? 'UNRESOLVED' : report.face!.name}');
    final agreement = report.storedHomographyAgreement;
    String agreementLine;
    if (agreement == null) {
      agreementLine = 'not rebuilt';
    } else if (agreement.agrees) {
      agreementLine = 'agrees (max deviation ${agreement.maxDeviation})';
    } else {
      agreementLine = 'DISAGREES (max deviation ${agreement.maxDeviation})';
    }
    print('  stored homography: $agreementLine');
    for (final spot in report.spots) {
      print(
        '  spot ${spot.spot}: ${spot.verdict.name} — ${spot.reason}'
        '${spot.derived ? ' [derived]' : ''}',
      );
    }
    if (report.accepted) {
      print('  -> ACCEPTED');
      return true;
    }
    print('  -> REJECTED');
    for (final reason in report.reasons) {
      print('     - $reason');
    }
    return false;
  } on Object catch (error) {
    print('  REJECTED — not a valid run record: $error');
    return false;
  }
}
