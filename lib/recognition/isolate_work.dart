/// The photo-scoring work that runs in a background isolate, built
/// where nothing unsendable can leak into it.
///
/// `Isolate.run` sends the work closure across a port, and the send
/// refuses anything rooted in the widget tree. The trap: Dart gives
/// every closure created in the same method scope one shared
/// context, so a closure that only reads its locals still carries
/// `this` when any sibling closure in that method — a `setState`
/// callback, say — needs it. Work closures written inline in the
/// State's methods therefore drag the element tree along, and the
/// isolate dies at spawn with "object is unsendable".
///
/// Building them here — top level, from arguments alone — is the
/// guarantee. The view hands these to its runner instead of writing
/// the closures inline; a test pins the contract by sending each
/// builder's closure through a real `Isolate.run`.
library;

import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';

import '../domain/target_face.dart';
import '../photos/homography.dart';
import '../photos/photo_processing.dart' show decodePhotoBytes;
import '../photos/rectify.dart';
import 'auto_calibration.dart';
import 'boundary_refine.dart';
import 'engine.dart';
import 'layout_check.dart';
import 'rim_estimator.dart';
import 'sheet_calibration.dart';

/// Multi-spot calibration: the sheet-level joint fit — every rim
/// matched to the printed layout, unseen spots placed from it, the
/// selection (#102) picking the sheet first. [pickHypothesis] is
/// the ambiguity question's answer, mirroring the single-spot
/// seam's pickPoolIndex: the enumeration re-runs deterministically
/// and the pick indexes it.
FutureOr<SheetEstimateResult?> Function() sheetCalibrationWork(
  Uint8List bytes,
  TargetFace face, {
  int? pickHypothesis,
}) => () {
  final photo = decodePhotoBytes(bytes);
  return photo == null
      ? null
      : const SheetCalibrationEstimator().estimate(
          photo,
          face,
          pickHypothesis: pickHypothesis,
        );
};

/// Single-spot calibration: the homography from the face's rings.
/// [pickPoolIndex] is the ambiguity question's answer (#63): the
/// chain calibrates exactly that candidate instead of selecting.
FutureOr<AutoCalibrationResult?> Function() faceCalibrationWork(
  Uint8List bytes,
  TargetFace face, {
  int? pickPoolIndex,
  RimEstimator? learned,
}) => () {
  final photo = decodePhotoBytes(bytes);
  return photo == null
      ? null
      : AutoCalibration(learned: learned)
            .estimate(photo, face, pickPoolIndex: pickPoolIndex);
};

/// Recognition's work result: the candidates the engines found,
/// and the per-spot layout-check telemetry (#63's run-record v2)
/// computed along the way — the checks the scoring view carries
/// into the run record. Pure data, sendable across the isolate's
/// port.
class RecognitionWorkResult {
  const RecognitionWorkResult({required this.candidates, required this.checks});

  final List<ArrowCandidate> candidates;

  /// One [SpotLayoutCheck] per spot, in spot order — on pass and
  /// can't-verify too: the field-success rate needs its
  /// denominator.
  final List<SpotLayoutCheck> checks;
}

/// Recognition: decode once, rectify per spot, run the engine per
/// rectified spot. The engines are spot-agnostic (they see one
/// rectified spot); the spot index is this loop's to assign.
///
/// A spot whose layout check does not pass first runs #66's
/// measure → correct → re-verify loop (`refineFromBoundaries`):
/// when the measured boundaries agree on one scale within the
/// refinement scope below, the corrected calibration is re-rectified
/// and re-checked, and kept only if the verdict improves — otherwise
/// the spot is judged exactly as it would be without the loop.
///
/// [requireLayoutPass] names spots whose calibration nothing has
/// measured — the sheet fit's derived placements (#62's gate): a
/// rim-confirmed or hand-tapped spot tolerates the check's
/// can't-verify, but a spot placed by geometry alone must earn a
/// pass, because an unverifiable derivation is an unconfirmed
/// calibration. Defaults to none (every existing caller), and a
/// list shorter than the spot count reads as false beyond its end.
FutureOr<RecognitionWorkResult> Function() recognitionWork({
  required Uint8List bytes,
  required TargetFace face,
  required ArrowRecognitionEngine engine,
  required List<Homography> spotHomographies,
  List<bool> requireLayoutPass = const [],
}) => () async {
  final photo = decodePhotoBytes(bytes);
  if (photo == null) throw ArgumentError('undecodable photo');
  final resolution = recognitionResolution(face);
  final found = <ArrowCandidate>[];
  final checks = <SpotLayoutCheck>[];
  for (var spot = 0; spot < spotHomographies.length; spot++) {
    var rectified = rectifyToFace(
      photo,
      spotHomographies[spot],
      resolution: resolution,
    );
    // #62: the rectified face must agree with the selected
    // type before the engine scores it — mismatch aborts the
    // run into the flow's failure path (retype, another
    // target, retake, or recalibrate); too-dim-to-verify
    // proceeds by design, and the verdict is per spot.
    var layout = checkLayout(rectified, face);
    // #66's classical path: measure → correct → re-verify. A
    // non-pass verdict with boundary measurements that agree on
    // one scale is a calibration scale error, quantified — fit
    // the correction, re-rectify, re-check, and keep it only if
    // the verdict improves. A correction that does not help (or
    // falls outside the refinement scope below) is dropped and
    // the spot behaves exactly as it would have without it: the
    // relax-on-failure is the loop's safety property, and it
    // lives here, not in the fitter.
    if (layout.verdict != LayoutVerdict.pass) {
      final refined = refineFromBoundaries(spotHomographies[spot], layout);
      if (refined != null &&
          (_radialScaleOf(refined, spotHomographies[spot]) - 1).abs() <=
              _maxRefinementScaleError) {
        final reRectified = rectifyToFace(
          photo,
          refined,
          resolution: resolution,
        );
        final rechecked = checkLayout(reRectified, face);
        if (_refinementImproves(rechecked, layout)) {
          rectified = reRectified;
          layout = rechecked;
        }
      }
    }
    // #63's telemetry: the check's per-spot summary rides the work
    // result — and the mismatch exception, below — into the run
    // record, the failing spot's entry included.
    checks.add(
      SpotLayoutCheck.fromResult(spot: spot, face: face, result: layout),
    );
    if (layout.verdict == LayoutVerdict.mismatch) {
      throw LayoutMismatchException(spot: spot, result: layout, checks: checks);
    }
    // The derived-spot gate: a spot placed by geometry alone must
    // earn a pass — can't-verify is enough for a rim-confirmed or
    // hand-tapped spot, never for an unconfirmed derivation.
    final requiresPass =
        spot < requireLayoutPass.length && requireLayoutPass[spot];
    if (requiresPass && layout.verdict != LayoutVerdict.pass) {
      throw LayoutMismatchException(
        spot: spot,
        result: layout,
        reason: 'derived calibration unverifiable — ${layout.reason}',
        checks: checks,
      );
    }
    final spotCandidates = await engine.detectArrows(
      RecognitionImage(image: rectified, face: face),
    );
    found.addAll([
      for (final candidate in spotCandidates)
        ArrowCandidate(
          spot: spot,
          x: candidate.x,
          y: candidate.y,
          confidence: candidate.confidence,
        ),
    ]);
  }
  return RecognitionWorkResult(candidates: found, checks: checks);
};

/// The largest radial-scale correction the loop attempts, relative
/// to the calibration (|s − 1| ≤ this).
///
/// A scope bound, not a quality gate — the re-check still judges
/// every attempt. It exists because the re-check CANNOT judge this
/// one class: a lock on a different circle than the rim (a 3-spot
/// spot read as a single face) fits a uniform scale of ~½, and the
/// corrected inner zones genuinely align with the expected table
/// while the outer boundaries land beyond the lock in unclassifiable
/// content — a valid-looking can't-verify, indistinguishable from a
/// dim near-miss. Such locks are #62's recovery sheet's to own
/// (retype the face); a correction that halves the calibration is a
/// re-identification, not a refinement. Genuine estimator imprecision
/// on the right target stays far inside the window (the 2026-12-21
/// field set's true corrections: 0.81–1.15; its wrong-type locks:
/// 0.50–0.53).
const double _maxRefinementScaleError = 0.25;

/// The uniform radial scale [refined] applies on top of [original]:
/// composing S after H scales both matrix rows by s, so the row-norm
/// ratio reads s exactly, whatever rotation or keystone H carries.
double _radialScaleOf(Homography refined, Homography original) {
  double rowNorm(List<double> m, int row) => math.sqrt(
    m[row * 3] * m[row * 3] +
        m[row * 3 + 1] * m[row * 3 + 1] +
        m[row * 3 + 2] * m[row * 3 + 2],
  );
  return rowNorm(refined.matrix, 0) / rowNorm(original.matrix, 0);
}

/// Whether a refinement's re-verified [recheck] improves on the
/// original [layout] enough to keep the corrected calibration —
/// the re-verify half of measure → correct → re-verify.
///
/// A pass is always an improvement (every expected boundary read
/// and fit through the corrected homography). A mismatch relaxed to
/// can't-verify is an improvement when the readings got better: a
/// can't-verify of this kind has, by the check's own rule order, no
/// boundary displaced beyond tolerance any more — the positive
/// wrongness the mismatch named is gone, and what remains is absent
/// evidence (a boundary too dim to read is the check's honest
/// can't-verify, not a wrongness). The readings must not have
/// shrunk, though: a correction that pushed readable boundaries out
/// of the sampling annulus would blind the re-check, and a blinder
/// verdict is not a better one. Everything else — mismatch staying
/// mismatch (the wrong-type locks' displaced evidence survives the
/// correction), can't-verify staying can't-verify — keeps the
/// original verdict and calibration.
bool _refinementImproves(LayoutCheckResult recheck, LayoutCheckResult layout) {
  if (recheck.verdict == LayoutVerdict.pass) return true;
  if (layout.verdict != LayoutVerdict.mismatch ||
      recheck.verdict != LayoutVerdict.cantVerify) {
    return false;
  }
  int readableBoundaries(LayoutCheckResult result) =>
      result.expected.where((b) => result.measured.containsKey(b.color)).length;
  return readableBoundaries(recheck) >= readableBoundaries(layout);
}
