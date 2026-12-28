/// #184's wrapper contract: the convergence type carries every
/// path's evidence unflattened, and a stored result reproduces the
/// full decision through toJson/fromJson. The converters wrap the
/// existing result types — these tests pin that nothing is lost in
/// the wrapping.
library;

import 'package:flutter_test/flutter_test.dart';

import 'package:upshot/photos/homography.dart';
import 'package:upshot/recognition/auto_calibration.dart';
import 'package:upshot/recognition/calibration_result.dart';
import 'package:upshot/recognition/isolate_work.dart';
import 'package:upshot/recognition/layout_check.dart';
import 'package:upshot/recognition/sheet_calibration.dart';

Homography _circle(double cx, double cy, double r) =>
    Homography.fromPointPairs([
      HomographyPointPair(photoX: cx, photoY: cy - r, faceX: 0, faceY: -1),
      HomographyPointPair(photoX: cx + r, photoY: cy, faceX: 1, faceY: 0),
      HomographyPointPair(photoX: cx, photoY: cy + r, faceX: 0, faceY: 1),
      HomographyPointPair(photoX: cx - r, photoY: cy, faceX: -1, faceY: 0),
    ]);

void main() {
  test('manual taps become observations with tangent metadata', () {
    final transform = _circle(200, 200, 100);
    final result = CalibrationResult.fromTaps([
      (200.0, 100.0),
      (300.0, 200.0),
      (200.0, 300.0),
      (100.0, 200.0),
    ], transform);
    expect(result.producer, 'manualTaps');
    expect(result.transform!.matrix, transform.matrix);
    expect(result.observations, hasLength(4));
    // The taps are unconstrained points (no ring claim) whose
    // photo-frame extremes carry the known tangent axes.
    expect(result.observations.every((o) => o.ring == null), isTrue);
    expect(result.observations[0].tangentAxis, 'horizontal');
    expect(result.observations[1].tangentAxis, 'vertical');
    expect(result.observations[2].tangentAxis, 'horizontal');
    expect(result.observations[3].tangentAxis, 'vertical');
    // No producer measures covariance yet — unreported, not zero.
    expect(result.observations[0].varianceX, isNull);
  });

  test('the classical chain outcome keeps its stage provenance', () {
    final transform = _circle(200, 200, 100);
    final result = CalibrationResult.fromAuto(
      AutoCalibrationResult(
        homography: transform,
        stage: AutoCalibrationStage.gradientVote,
      ),
    );
    expect(result.producer, 'gradientVote');
    expect(result.transform!.matrix, transform.matrix);
    expect(result.conventionVersion, kCalibrationConventionVersion);
  });

  test('the arbitrated outcome carries every candidate and the winner', () {
    final transform = _circle(200, 200, 100);
    final winner = CalibrationCandidate(
      stage: AutoCalibrationStage.rimContour,
      homography: transform,
      accepted: true,
      refinementScaleError: 0.02,
      verdict: SpotLayoutVerdict.pass,
    );
    final result = CalibrationResult.fromArbitrated(
      ArbitratedCalibrationResult(
        candidates: [
          winner,
          CalibrationCandidate(
            stage: AutoCalibrationStage.learnedRim,
            accepted: false,
            failureReason: 'declined',
          ),
        ],
        winner: winner,
      ),
    );
    expect(result.producer, 'rimContour');
    expect(result.winnerIndex, 0);
    expect(result.candidates, hasLength(2));
    expect(result.candidates[1].producer, 'learnedRim');
    expect(result.candidates[1].accepted, isFalse);
    expect(result.candidates[1].failureReason, 'declined');
    expect(result.candidates[0].verdict, 'pass');
    expect(result.candidates[0].refinementScaleError, 0.02);
  });

  test('the sheet fit evidence survives unflattened', () {
    final sheet = _circle(200, 200, 180);
    final result = CalibrationResult.fromSheet(
      SheetEstimateResult(
        sheetHomography: sheet,
        spots: [
          SpotCalibration(
            homography: _circle(200, 100, 50),
            provenance: SpotProvenance.seen,
          ),
          SpotCalibration(
            homography: _circle(200, 200, 50),
            provenance: SpotProvenance.seenRefined,
          ),
          SpotCalibration(
            homography: _circle(200, 300, 50),
            provenance: SpotProvenance.derived,
          ),
        ],
        matchedCandidateIndices: [0, 1, -1],
        candidateCount: 4,
        droppedCandidates: [3],
        rejection: null,
      ),
    );
    expect(result.producer, 'sheetFit');
    expect(result.spots, hasLength(3));
    expect(result.spots.map((s) => s.provenance), [
      'seen',
      'seenRefined',
      'derived',
    ]);
    // The joint evidence: the sheet transform, the matched and
    // dropped candidates, the pool size.
    expect(result.sheetHomography!.matrix, sheet.matrix);
    expect(result.matchedCandidateIndices, [0, 1, -1]);
    expect(result.droppedCandidates, [3]);
    expect(result.candidateCount, 4);
  });

  test('a stored result reproduces the full decision (sheet case)', () {
    final result = CalibrationResult.fromSheet(
      SheetEstimateResult(
        sheetHomography: _circle(200, 200, 180),
        spots: [
          SpotCalibration(
            homography: _circle(200, 100, 50),
            provenance: SpotProvenance.seen,
          ),
          SpotCalibration(
            homography: _circle(200, 300, 50),
            provenance: SpotProvenance.derived,
          ),
        ],
        matchedCandidateIndices: [0, -1],
        candidateCount: 3,
        droppedCandidates: [2],
        rejection: null,
      ),
    );
    final restored = CalibrationResult.fromJson(
      result.toJson().cast<String, Object?>(),
    );
    expect(restored.producer, result.producer);
    expect(restored.spots.length, result.spots.length);
    expect(restored.spots[1].provenance, 'derived');
    expect(restored.matchedCandidateIndices, [0, -1]);
    expect(restored.droppedCandidates, [2]);
    expect(restored.candidateCount, 3);
    expect(restored.sheetHomography!.matrix, result.sheetHomography!.matrix);
    expect(restored.conventionVersion, result.conventionVersion);
  });

  test('a stored result reproduces the full decision (arbitrated case)', () {
    final winner = CalibrationCandidate(
      stage: AutoCalibrationStage.rimContour,
      homography: _circle(200, 200, 100),
      accepted: true,
      refinementScaleError: 0.05,
      verdict: SpotLayoutVerdict.cantVerify,
    );
    final result = CalibrationResult.fromArbitrated(
      ArbitratedCalibrationResult(
        candidates: [
          winner,
          CalibrationCandidate(
            stage: AutoCalibrationStage.learnedRim,
            accepted: false,
            failureReason: 'no model asset',
          ),
        ],
        winner: winner,
      ),
    );
    final restored = CalibrationResult.fromJson(
      result.toJson().cast<String, Object?>(),
    );
    expect(restored.winnerIndex, 0);
    expect(restored.candidates, hasLength(2));
    expect(restored.candidates[0].verdict, 'cantVerify');
    expect(restored.candidates[0].refinementScaleError, 0.05);
    expect(restored.candidates[1].failureReason, 'no model asset');
    expect(
      restored.candidates[0].homography!.matrix,
      winner.homography!.matrix,
    );
  });

  test('a stored result reproduces manual taps as observations', () {
    final result = CalibrationResult.fromTaps([
      (200.0, 100.0),
      (300.0, 200.0),
      (200.0, 300.0),
      (100.0, 200.0),
    ], _circle(200, 200, 100));
    final restored = CalibrationResult.fromJson(
      result.toJson().cast<String, Object?>(),
    );
    expect(restored.observations, hasLength(4));
    expect(restored.observations[0].producer, 'manualTaps');
    expect(restored.observations[0].x, 200.0);
    expect(restored.observations[0].tangentAxis, 'horizontal');
  });

  test('a failed calibration keeps its producer and reason', () {
    final result = CalibrationResult.fromAuto(
      const AutoCalibrationResult(
        stage: AutoCalibrationStage.zoneProfile,
        failureReason: 'too dim',
      ),
    );
    expect(result.transform, isNull);
    expect(result.producer, 'zoneProfile');
    expect(result.failureReason, 'too dim');
    final restored = CalibrationResult.fromJson(
      result.toJson().cast<String, Object?>(),
    );
    expect(restored.failureReason, 'too dim');
    expect(restored.transform, isNull);
  });
}
