/// The label-ingestion gate's unit tests: exported records built
/// around the painted fixtures, with taps at the fixtures' PAINTED
/// geometry in processed-photo pixels.
///
/// Fixture geometry (measured on the decoded photos — the sheet
/// fixture's doc comment claims spot centers at x=200, but the
/// paint lands at x=140; the taps follow the paint):
///
/// - `paintedFacePhotoBytes`: 400×400 canvas, the rim a circle of
///   radius ~100 px around (200, 200) — taps at the canvas center
///   ±100;
/// - `paintedSheetPhotoBytes`: 400×400 canvas, spot centers at
///   (140, 95), (140, 200), (140, 305), rims ~50 px — the
///   sheet-spanning taps are the top spot's top (140, 45), the
///   middle spot's right (190, 200), the bottom spot's bottom
///   (140, 355), the middle spot's left (90, 200).
///
/// Both photos sit under `processPhoto`'s 1600-px cap, so processing
/// keeps the pixel grid — tap positions mean the same in original
/// and processed pixels.
library;

import 'dart:convert';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;

import 'package:upshot/domain/rounds.dart';
import 'package:upshot/domain/target_face.dart';
import 'package:upshot/photos/homography.dart';
import 'package:upshot/photos/label_ingest.dart';
import 'package:upshot/photos/photo_processing.dart';
import 'package:upshot/photos/run_record.dart';

import '../recognition/synthetic_face.dart';

/// The single-face fixture's rim taps: top, right, bottom, left.
const List<(double, double)> _faceTaps = [
  (200, 100),
  (300, 200),
  (200, 300),
  (100, 200),
];

/// The sheet fixture's span-the-sheet taps (the manual flow's order:
/// topmost spot's top, rightmost spot's right, bottommost spot's
/// bottom, leftmost spot's left).
const List<(double, double)> _sheetTaps = [
  (140, 45),
  (190, 200),
  (140, 355),
  (90, 200),
];

/// Builds one exported record around [photoBytes]: the app's own
/// serialization (a [RunRecord] carried through a JSON round trip,
/// as the share sheet's text parses back), carrying the calibration
/// the manual flow would have stored for [taps] — the sheet
/// transform on multi-spot faces, the face transform on single-spot
/// ones, exactly `_calibrationSnapshot`'s choice.
Map<String, Object?> _exportedRecord({
  required TargetFace face,
  required Uint8List photoBytes,
  required List<(double, double)> taps,
  String? faceId,
  String? contentHash,
  RunCalibrationMode mode = RunCalibrationMode.manual,
  List<String>? spotProvenance,
  List<double>? storedMatrix,
}) {
  final stored = processPhoto(photoBytes);
  final decoded = img.decodeImage(stored)!;
  final targets = face.sheetCalibrationPointsCm;
  final sheet = Homography.fromPointPairs([
    for (var i = 0; i < 4; i++)
      HomographyPointPair(
        photoX: taps[i].$1,
        photoY: taps[i].$2,
        faceX: targets[i].x,
        faceY: targets[i].y,
      ),
  ]);
  final record = RunRecord(
    runId: '0f1e2d3c-4b5a-6978-8796-a5b4c3d2e1f0',
    recordedAt: DateTime.parse('2026-12-21T10:30:00Z'),
    engine: const RunEngine(id: 'peak', paramsVersion: 1),
    photo: RunPhoto(
      contentHash: contentHash ?? sha256.convert(stored).toString(),
      width: decoded.width,
      height: decoded.height,
    ),
    calibration: RunCalibration(
      mode: mode,
      taps: taps,
      homography: storedMatrix ?? sheet.matrix,
      autoAttempted: false,
      autoFailed: false,
      redone: false,
      spotProvenance: spotProvenance,
    ),
    candidates: const [],
    arrows: const [],
    context: RunContext(
      faceId: faceId ?? face.id,
      discipline: 'indoor',
      distanceM: 18,
      arrowsPerEnd: 3,
      lineBreaker: true,
      knownHoleCoverage: 0,
      degradedToManual: false,
    ),
  );
  return Map<String, Object?>.from(jsonDecode(jsonEncode(record.toJson())));
}

/// The single-face fixture at ~40% brightness — a photo too dim for
/// the zone palette, the canonical can't-verify case (#62's dim
/// labels proceed; they are the reason task B exists).
Uint8List _dimmedFacePhotoBytes(TargetFace face) {
  final photo = img.decodeImage(paintedFacePhotoBytes(face))!;
  final dimmed = img.Image(width: photo.width, height: photo.height);
  for (final p in photo) {
    dimmed.setPixelRgba(
      p.x,
      p.y,
      (p.r * 0.4).round(),
      (p.g * 0.4).round(),
      (p.b * 0.4).round(),
      255,
    );
  }
  return Uint8List.fromList(img.encodeJpg(dimmed));
}

void main() {
  test('a good single-face label is accepted with a pass verdict', () {
    final photoBytes = paintedFacePhotoBytes(face40Single);
    final report = ingestLabelRecord(
      recordJson: _exportedRecord(
        face: face40Single,
        photoBytes: photoBytes,
        taps: _faceTaps,
      ),
      photoBytes: photoBytes,
    );

    expect(report.accepted, isTrue, reason: report.reasons.join('; '));
    expect(report.hashMatched, isTrue);
    expect(report.face?.id, 'wa-40');
    expect(report.spotHomographies, hasLength(1));
    expect(report.storedHomographyAgreement!.agrees, isTrue);
    expect(report.spots, hasLength(1));
    expect(report.spots.single.verdict, LabelSpotVerdict.pass);
    expect(report.spots.single.derived, isFalse);
  });

  test('a good sheet label is accepted with per-spot verdicts', () {
    final photoBytes = paintedSheetPhotoBytes(face40Triple);
    final report = ingestLabelRecord(
      recordJson: _exportedRecord(
        face: face40Triple,
        photoBytes: photoBytes,
        taps: _sheetTaps,
      ),
      photoBytes: photoBytes,
    );

    expect(report.accepted, isTrue, reason: report.reasons.join('; '));
    expect(report.hashMatched, isTrue);
    expect(report.face?.id, 'wa-40-3spot');
    // The label a training pipeline consumes: one homography per
    // spot, processed-photo pixels → that spot's face space.
    expect(report.spotHomographies, hasLength(3));
    expect(report.storedHomographyAgreement!.agrees, isTrue);
    expect(report.spots, hasLength(3));
    expect(
      report.spots.map((spot) => spot.verdict),
      everyElement(LabelSpotVerdict.pass),
    );
  });

  test('a dim photo reads cantVerify and still proceeds', () {
    final photoBytes = _dimmedFacePhotoBytes(face40Single);
    final report = ingestLabelRecord(
      recordJson: _exportedRecord(
        face: face40Single,
        photoBytes: photoBytes,
        taps: _faceTaps,
      ),
      photoBytes: photoBytes,
    );

    expect(report.spots.single.verdict, LabelSpotVerdict.cantVerify);
    expect(report.accepted, isTrue, reason: report.reasons.join('; '));
  });

  test('a content hash mismatch is rejected', () {
    final photoBytes = paintedFacePhotoBytes(face40Single);
    final report = ingestLabelRecord(
      recordJson: _exportedRecord(
        face: face40Single,
        photoBytes: photoBytes,
        taps: _faceTaps,
        contentHash: '0' * 64,
      ),
      photoBytes: photoBytes,
    );

    expect(report.accepted, isFalse);
    expect(report.hashMatched, isFalse);
    expect(report.reasons.single, contains('content hash mismatch'));
    // The photo-record pairing is broken: verdicts are skipped, not
    // guessed on the wrong photo.
    expect(report.spots.single.verdict, LabelSpotVerdict.skipped);
    expect(report.spotHomographies, isNotEmpty); // still a rebuildable fact
  });

  test('an automatic calibration is rejected as a pseudo-label', () {
    final photoBytes = paintedFacePhotoBytes(face40Single);
    final report = ingestLabelRecord(
      recordJson: _exportedRecord(
        face: face40Single,
        photoBytes: photoBytes,
        taps: _faceTaps,
        mode: RunCalibrationMode.automatic,
      ),
      photoBytes: photoBytes,
    );

    expect(report.accepted, isFalse);
    expect(report.reasons.single, contains('not manual'));
    expect(report.hashMatched, isTrue);
    expect(report.spots.single.verdict, LabelSpotVerdict.skipped);
  });

  test('a derived spot provenance is rejected', () {
    final photoBytes = paintedSheetPhotoBytes(face40Triple);
    final report = ingestLabelRecord(
      recordJson: _exportedRecord(
        face: face40Triple,
        photoBytes: photoBytes,
        taps: _sheetTaps,
        spotProvenance: const ['seen', 'derived', 'seenRefined'],
      ),
      photoBytes: photoBytes,
    );

    expect(report.accepted, isFalse);
    expect(report.reasons.single, contains('derived'));
    // The per-spot flags keep the rule auditable.
    expect(report.spots.map((spot) => spot.derived), [false, true, false]);
  });

  test('displaced taps mismatch and are rejected', () {
    final photoBytes = paintedFacePhotoBytes(face40Single);
    // Taps on the rim's inner ring: the reconstruction succeeds, but
    // the rectified face reads every zone boundary at half radius.
    const displaced = [
      (200.0, 150.0),
      (250.0, 200.0),
      (200.0, 250.0),
      (150.0, 200.0),
    ];
    final report = ingestLabelRecord(
      recordJson: _exportedRecord(
        face: face40Single,
        photoBytes: photoBytes,
        taps: displaced,
      ),
      photoBytes: photoBytes,
    );

    expect(report.accepted, isFalse);
    expect(report.hashMatched, isTrue);
    expect(report.spots.single.verdict, LabelSpotVerdict.mismatch);
    expect(report.reasons.single, contains('layout mismatch'));
  });

  test('an unknown face is rejected', () {
    final photoBytes = paintedFacePhotoBytes(face40Single);
    final report = ingestLabelRecord(
      recordJson: _exportedRecord(
        face: face40Single,
        photoBytes: photoBytes,
        taps: _faceTaps,
        faceId: 'wa-999',
      ),
      photoBytes: photoBytes,
    );

    expect(report.accepted, isFalse);
    expect(report.face, isNull);
    expect(report.reasons.single, contains('not in the catalog'));
    expect(report.spots, isEmpty);
    expect(report.spotHomographies, isEmpty);
  });

  test('degenerate taps are rejected', () {
    final photoBytes = paintedFacePhotoBytes(face40Single);
    // Three collinear taps cannot determine a homography; the stored
    // matrix is arbitrary (the app never gets this far).
    final report = ingestLabelRecord(
      recordJson: _exportedRecord(
        face: face40Single,
        photoBytes: photoBytes,
        taps: const [(200, 100), (200, 200), (200, 300), (100, 200)],
        storedMatrix: const [1, 0, 0, 0, 1, 0, 0, 0, 1],
      ),
      photoBytes: photoBytes,
    );

    expect(report.accepted, isFalse);
    expect(report.reasons.single, contains('do not reconstruct'));
    expect(report.storedHomographyAgreement, isNull);
    expect(report.spotHomographies, isEmpty);
  });

  test('a stored matrix disagreeing with the taps is reported, not fatal', () {
    final photoBytes = paintedFacePhotoBytes(face40Single);
    final report = ingestLabelRecord(
      recordJson: _exportedRecord(
        face: face40Single,
        photoBytes: photoBytes,
        taps: _faceTaps,
        storedMatrix: const [1, 0, 0, 0, 1, 0, 0, 0, 1],
      ),
      photoBytes: photoBytes,
    );

    // The agreement cross-check is a field, not a gate: the taps are
    // the label, and they stand on the layout check alone.
    expect(report.storedHomographyAgreement!.agrees, isFalse);
    expect(report.storedHomographyAgreement!.maxDeviation, greaterThan(1));
    expect(report.accepted, isTrue, reason: report.reasons.join('; '));
    expect(report.spots.single.verdict, LabelSpotVerdict.pass);
  });

  test('the stored photo itself is accepted (exports that attach photos)', () {
    // The picker bytes are transient; the durable artifact an export
    // can attach is the stored photo. Re-processing it re-encodes
    // the JPEG, so only the direct hash can match.
    final photoBytes = paintedFacePhotoBytes(face40Single);
    final storedBytes = processPhoto(photoBytes);
    expect(
      sha256.convert(processPhoto(storedBytes)).toString(),
      isNot(sha256.convert(storedBytes).toString()),
      reason:
          'the re-encode must change bytes, or the direct leg '
          'would not be load-bearing',
    );
    final report = ingestLabelRecord(
      recordJson: _exportedRecord(
        face: face40Single,
        photoBytes: photoBytes,
        taps: _faceTaps,
      ),
      photoBytes: storedBytes,
    );

    expect(report.accepted, isTrue, reason: report.reasons.join('; '));
    expect(report.hashMatched, isTrue);
    expect(report.spots.single.verdict, LabelSpotVerdict.pass);
    expect(report.storedHomographyAgreement!.agrees, isTrue);
  });

  test('stored bytes that do not decode are rejected', () {
    // A crafted pair whose contentHash names undecodable bytes: the
    // direct-hash leg matches, the guarded decode does not.
    final garbage = Uint8List.fromList([1, 2, 3, 4, 5]);
    final report = ingestLabelRecord(
      recordJson: _exportedRecord(
        face: face40Single,
        photoBytes: paintedFacePhotoBytes(face40Single),
        taps: _faceTaps,
        contentHash: sha256.convert(garbage).toString(),
      ),
      photoBytes: garbage,
    );

    expect(report.accepted, isFalse);
    expect(report.hashMatched, isTrue);
    expect(report.reasons.single, contains('not ingestible'));
    expect(report.spots.single.verdict, LabelSpotVerdict.skipped);
  });
}
