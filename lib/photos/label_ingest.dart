/// The label-ingestion gate (task B, docs/DATA_SERVICE.md "The run
/// record"): turns an app-exported calibration run record plus its
/// matching original photo into a trustable task-B label candidate —
/// or a recorded rejection.
///
/// The labeling flow is the app itself: import a photo, tap the four
/// rim extremes, share the sidecar run records as JSON (the photo
/// viewer's share action). This gate is what that output flows
/// through before any label enters the training pool, in order:
///
/// 1. the provided photo must hash to `photo.contentHash` — either
///    the stored photo itself (its own SHA-256; what an export
///    attaching photos hands over) or the picker bytes
///    [processPhoto] reproduces the stored photo from. Both
///    provenances land the gate in the stored photo's pixels, the
///    space the taps refer to;
/// 2. `context.faceId` must resolve against the seeded face catalog;
/// 3. the four taps must reconstruct the calibration exactly as the
///    manual flow built it (`_handleCalibrationTap`'s math — the
///    unit-circle cardinals on single-spot faces, the
///    sheet-spanning extremes of `sheetCalibrationPointsCm` on
///    multi-spot faces, composed per spot via `spotFromUnitCircle`);
/// 4. the calibration must be manual and carry no derived spot
///    placements — auto calibrations and geometry-derived spots are
///    exactly the pseudo-labels task B must never train on;
/// 5. every spot's rectified face must survive #62's layout check
///    with no mismatch reading — can't-verify is acceptable, because
///    dim photos are the reason task B exists.
///
/// The rebuilt-vs-stored homography agreement is a report field, not
/// a gate: the rebuild is the same computation the app ran, so a
/// genuine export agrees to floating-point noise, and a disagreement
/// means the stored matrix does not belong to the recorded taps —
/// worth seeing, never worth crashing on.
///
/// Pure Dart (host-testable): no Flutter imports.
library;

import 'dart:math' as math;
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:image/image.dart' as img;

import '../domain/rounds.dart' show faceById;
import '../domain/target_face.dart' show TargetFace;
import '../recognition/engine.dart' show recognitionResolution;
import '../recognition/layout_check.dart' show LayoutVerdict, checkLayout;
import '../recognition/sheet_calibration.dart' show spotFromUnitCircle;
import 'homography.dart';
import 'photo_processing.dart'
    show decodePhotoBytes, decodeStoredPhoto, processPhoto;
import 'rectify.dart' show rectifyToFace;
import 'run_record.dart';

/// One spot's outcome: #62's three verdicts plus [skipped] — the
/// check never ran because an earlier gate rejected the record.
enum LabelSpotVerdict { pass, mismatch, cantVerify, skipped }

/// Per-spot facts: the verdict, its reason, and whether the record's
/// sheet fit derived the spot (manual calibrations never do — the
/// flag rides the report so the derived-never rule stays auditable).
class LabelSpotReport {
  const LabelSpotReport({
    required this.spot,
    required this.verdict,
    required this.reason,
    required this.derived,
  });

  /// Reading-order spot index (0 on single-spot faces).
  final int spot;

  final LabelSpotVerdict verdict;

  /// The layout check's own one-liner, or why the spot was skipped.
  final String reason;

  /// Whether `calibration.spotProvenance` marks this spot 'derived'.
  final bool derived;
}

/// What the gate concluded about one record.
class LabelIngestReport {
  const LabelIngestReport({
    required this.runId,
    required this.hashMatched,
    required this.face,
    required this.spots,
    required this.reasons,
    required this.spotHomographies,
    this.storedHomographyAgreement,
  });

  /// The record's run id — the batch's key for this verdict.
  final String runId;

  /// Whether `photo.contentHash` matched the provided photo — its
  /// own SHA-256 (the stored photo) or the SHA-256 of its
  /// re-processing exactly as capture did (the picker bytes). False
  /// also when the photo made it through neither leg (see
  /// [reasons]).
  final bool hashMatched;

  /// The face resolved from `context.faceId` (the catalog lookup,
  /// including the retired-id alias), or null when unresolved —
  /// that null IS the "face resolved?" answer.
  final TargetFace? face;

  /// One entry per spot in reading order; empty when the face did
  /// not resolve.
  final List<LabelSpotReport> spots;

  /// Every rejection reason found, in gate order. Empty exactly when
  /// [accepted] — one pass tells everything wrong with the record.
  final List<String> reasons;

  /// The rebuilt per-spot homographies, processed-photo pixels →
  /// spot face space — the label a training pipeline consumes. Empty
  /// when the taps did not reconstruct.
  final List<Homography> spotHomographies;

  /// How the rebuild compares to the record's stored
  /// `calibration.homography`: the maximum distance the taps map to
  /// through both transforms, in the record's output space (sheet
  /// centimeters on multi-spot faces, face units on single-spot),
  /// and whether that sits within floating-point noise of zero.
  /// Null when no rebuild happened (a stored matrix that is not a
  /// 3×3 rejects the record instead — see [reasons]).
  final ({bool agrees, double maxDeviation})? storedHomographyAgreement;

  /// Whether the record becomes a task-B label candidate: no
  /// rejection reason, which on the layout leg means no spot read
  /// mismatch (can't-verify proceeds by design).
  bool get accepted => reasons.isEmpty;
}

/// The agreement cutoff: the rebuild runs the app's own computation
/// on the app's own taps, so a genuine export agrees to ~1e-15;
/// anything beyond this is a real inconsistency, well within it is
/// float noise.
const double _storedAgreementTolerance = 1e-6;

/// Ingests one exported run record against its original photo.
///
/// Throws only what [RunRecord.fromJson] throws — a record that is
/// not shape-valid is a caller problem, not a verdict. Every
/// data-level problem (wrong photo, unknown face, unreconstructable
/// taps, auto or derived calibration, a mismatching layout) is a
/// rejection reason in the returned report.
LabelIngestReport ingestLabelRecord({
  required Map<String, Object?> recordJson,
  required Uint8List photoBytes,
}) {
  final record = RunRecord.fromJson(recordJson);
  final reasons = <String>[];

  // -- The mode gate: only manual taps are labels. ----------------------
  // Auto calibrations are the derived-never/pseudo-label rule's
  // whole point: the aligner must not learn from its own (or any
  // estimator's) geometric guesses.
  if (record.calibration.mode != RunCalibrationMode.manual) {
    reasons.add(
      'calibration mode is "${record.calibration.mode.name}", not manual '
      '— auto calibrations are not tap labels',
    );
  }

  // -- The photo: two provenances, one pixel space. ----------------------
  // The record's hash is the photo store's key: SHA-256 of the
  // PROCESSED bytes (photo_store.put's rule), and the taps live in
  // that photo's pixels. Two byte strings carry that hash: the
  // stored photo itself (what an export attaching photos hands
  // over — hash it directly, since re-processing a stored JPEG
  // re-encodes it) and the picker bytes the app received
  // (processPhoto reproduces the stored photo from them). Anything
  // else is a mismatch.
  img.Image? processed;
  String? processedHash;
  final storedPhotoHash = sha256.convert(photoBytes).toString();
  if (storedPhotoHash == record.photo.contentHash) {
    processedHash = storedPhotoHash;
    try {
      processed = decodeStoredPhoto(photoBytes);
      if (processed == null) {
        reasons.add('the stored photo does not decode');
      }
    } on ArgumentError catch (error) {
      reasons.add('the stored photo is not ingestible: ${error.message}');
    }
  } else {
    try {
      final stored = processPhoto(photoBytes);
      processedHash = sha256.convert(stored).toString();
      processed = decodePhotoBytes(stored);
      if (processed == null) {
        reasons.add('the processed photo does not decode');
      }
    } on ArgumentError catch (error) {
      reasons.add('photo rejected by the capture pipeline: ${error.message}');
    }
  }
  final hashMatched =
      processedHash != null && processedHash == record.photo.contentHash;
  if (processedHash != null && !hashMatched) {
    reasons.add(
      'content hash mismatch: record says ${record.photo.contentHash}, '
      'photo hashes to $processedHash',
    );
  }

  // -- The face: the catalog's geometry is what the taps mean. -----------
  final face = faceById(record.context.faceId);
  if (face == null) {
    reasons.add('face "${record.context.faceId}" is not in the catalog');
  }

  // -- The rebuild: the taps through the manual flow's own math. ---------
  // sheetCalibrationPointsCm is the manual flow's target set both
  // ways: the unit-circle cardinals on single-spot faces (where the
  // "sheet" transform IS the face transform — exactly what the view
  // stores), the sheet-spanning extremes on multi-spot faces.
  var spotHomographies = const <Homography>[];
  Homography? rebuilt;
  if (face != null) {
    final taps = record.calibration.taps;
    if (taps.length != 4) {
      reasons.add(
        'manual calibration carries ${taps.length} taps, not 4 — '
        'the taps cannot reconstruct',
      );
    } else {
      try {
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
        final spots = face.spotCount > 1
            ? [
                for (var spot = 0; spot < face.spotCount; spot++)
                  spotFromUnitCircle(face, spot).inverse.compose(sheet),
              ]
            : [sheet];
        // Invertibility is part of reconstructing: a solve that
        // collapses the face plane (three collinear taps pass the
        // solver yet map the face to a line) is no calibration —
        // rectification would reject it, so the gate does first.
        // The getter's throw IS the check; the inverse is discarded.
        for (final homography in spots) {
          homography.inverse;
        }
        rebuilt = sheet;
        spotHomographies = spots;
      } on ArgumentError {
        reasons.add(
          'the taps do not reconstruct a calibration (degenerate geometry)',
        );
      }
    }
  }

  // -- The stored matrix: shape-checked, then cross-checked. -------------
  final storedMatrix = record.calibration.homography;
  if (rebuilt != null && storedMatrix.length != 9) {
    reasons.add('stored homography has ${storedMatrix.length} entries, not 9');
  }
  final agreement = rebuilt != null && storedMatrix.length == 9
      ? _storedAgreement(rebuilt, Homography.fromMatrix(storedMatrix), record)
      : null;

  // -- The provenance: derived placements are not labels. ----------------
  final provenance = record.calibration.spotProvenance;
  if (provenance != null && provenance.contains('derived')) {
    reasons.add(
      'spotProvenance ${provenance.join('/')} carries a derived '
      'placement — derived spots are not labels',
    );
  }

  // -- The layout check: #62 per spot, mismatch rejects. -----------------
  final spotCount = face?.spotCount ?? 0;
  final derived = [
    for (var spot = 0; spot < spotCount; spot++)
      provenance != null && spot < provenance.length
          ? provenance[spot] == 'derived'
          : false,
  ];
  final spots = <LabelSpotReport>[];
  if (reasons.isEmpty && processed != null && face != null) {
    // The app's own resolution and rectification, so the verdict is
    // exactly the one the run lived under — minus #66's refine loop,
    // deliberately: a label whose taps needed correcting is a wrong
    // label, and the gate must say so, not fix it.
    final resolution = recognitionResolution(face);
    for (var spot = 0; spot < spotCount; spot++) {
      final rectified = rectifyToFace(
        processed,
        spotHomographies[spot],
        resolution: resolution,
      );
      final layout = checkLayout(rectified, face);
      spots.add(
        LabelSpotReport(
          spot: spot,
          verdict: switch (layout.verdict) {
            LayoutVerdict.pass => LabelSpotVerdict.pass,
            LayoutVerdict.mismatch => LabelSpotVerdict.mismatch,
            LayoutVerdict.cantVerify => LabelSpotVerdict.cantVerify,
          },
          reason: layout.reason,
          derived: derived[spot],
        ),
      );
      if (layout.verdict == LayoutVerdict.mismatch) {
        reasons.add('spot $spot layout mismatch: ${layout.reason}');
      }
    }
  } else {
    spots.addAll([
      for (var spot = 0; spot < spotCount; spot++)
        LabelSpotReport(
          spot: spot,
          verdict: LabelSpotVerdict.skipped,
          reason: 'rejected before the layout check — see the reasons',
          derived: derived[spot],
        ),
    ]);
  }

  return LabelIngestReport(
    runId: record.runId,
    hashMatched: hashMatched,
    face: face,
    spots: spots,
    reasons: reasons,
    spotHomographies: spotHomographies,
    storedHomographyAgreement: agreement,
  );
}

/// The maximum distance the record's taps map to through the rebuilt
/// and the stored transform, in the record's output space — the
/// agreement cross-check. A stored matrix that maps a tap to
/// infinity counts as maximal disagreement, not a crash.
({bool agrees, double maxDeviation}) _storedAgreement(
  Homography rebuilt,
  Homography stored,
  RunRecord record,
) {
  var maxDeviation = 0.0;
  for (final (x, y) in record.calibration.taps) {
    final double rx, ry, sx, sy;
    try {
      final rebuiltPoint = rebuilt.apply(x, y);
      final storedPoint = stored.apply(x, y);
      rx = rebuiltPoint.$1;
      ry = rebuiltPoint.$2;
      sx = storedPoint.$1;
      sy = storedPoint.$2;
    } on ArgumentError {
      return (agrees: false, maxDeviation: double.infinity);
    }
    final deviation = math.sqrt((rx - sx) * (rx - sx) + (ry - sy) * (ry - sy));
    if (deviation > maxDeviation) maxDeviation = deviation;
  }
  return (
    agrees: maxDeviation <= _storedAgreementTolerance,
    maxDeviation: maxDeviation,
  );
}
