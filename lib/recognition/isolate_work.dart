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

import 'package:image/image.dart' as img;

import '../domain/target_face.dart';
import '../photos/homography.dart';
import '../photos/photo_processing.dart' show decodePhotoBytes;
import '../photos/rectify.dart';
import 'auto_calibration.dart';
import 'boundary_refine.dart';
import 'calibration_agreement.dart';
import 'conic_bootstrap.dart';
import 'conic_geometry.dart';
import 'engine.dart';
import 'layout_check.dart';
import 'rim_estimator.dart';
import 'ring_edge_evidence.dart';
import 'sheet_calibration.dart';
import 'target_selection.dart';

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

/// One proposer's outcome in the arbitrated calibration — pure
/// data, sendable across the isolate port.
class CalibrationCandidate {
  const CalibrationCandidate({
    required this.stage,
    this.homography,
    this.accepted = false,
    this.refinementScaleError = 0,
    this.verdict,
    this.failureReason,
    this.geometricDisagreement,
  });

  /// Which proposer: `learnedRim` or the classical chain's stage.
  final AutoCalibrationStage stage;

  /// The proposer's calibration, null when it declined.
  final Homography? homography;

  /// Whether the verify/refine gate accepted it.
  final bool accepted;

  /// |s − 1| of the refinement the gate applied, 0 when none — the
  /// arbitration's "less correction needed" signal.
  final double refinementScaleError;

  /// The gate's final verdict, null when the proposer declined.
  final SpotLayoutVerdict? verdict;

  /// When the winner was chosen over another ACCEPTED candidate
  /// whose scoring geometry disagrees beyond the conflict
  /// threshold (#186's both-pass-but-disagree policy): the measured
  /// worst radial disagreement, in face units. Null: no conflict —
  /// the winner agreed with every other accepted candidate, or ran
  /// alone. The flag makes a contested selection visible instead
  /// of silent; the escalation it feeds is the follow-up flow
  /// work.
  final double? geometricDisagreement;

  /// The same candidate with the disagreement flag set (#186).
  CalibrationCandidate withGeometricDisagreement(double value) =>
      CalibrationCandidate(
        stage: stage,
        homography: homography,
        accepted: accepted,
        refinementScaleError: refinementScaleError,
        verdict: verdict,
        failureReason: failureReason,
        geometricDisagreement: value,
      );

  /// Why the proposer declined, when it did.
  final String? failureReason;
}

/// Both proposers' outcomes plus the arbitrated winner.
class ArbitratedCalibrationResult {
  const ArbitratedCalibrationResult({
    required this.candidates,
    this.winner,
    this.selection,
  });

  /// Both proposers' outcomes, for the A/B telemetry.
  final List<CalibrationCandidate> candidates;

  /// The chosen candidate, null when neither proposer produced a
  /// calibration.
  final CalibrationCandidate? winner;

  /// #63's selection telemetry from the classical chain.
  final SelectionResult? selection;

  Homography? get homography => winner?.homography;
  AutoCalibrationStage? get stage => winner?.stage;

  /// Why no calibration came out, when neither proposer produced
  /// one — the developer-mode failure detail.
  String? get failureReason {
    if (winner != null) return null;
    final reasons = [
      for (final candidate in candidates)
        if (candidate.failureReason != null)
          '${candidate.stage.name}: ${candidate.failureReason}',
    ];
    return reasons.isEmpty ? null : reasons.join('; ');
  }
}

/// The arbitration's verdict rank: positive evidence of a correct
/// layout first, then the honest can't-verify, then a mismatch.
int _verdictRank(SpotLayoutVerdict? verdict) => switch (verdict) {
  SpotLayoutVerdict.pass => 0,
  SpotLayoutVerdict.cantVerify || SpotLayoutVerdict.skipped => 1,
  SpotLayoutVerdict.mismatch => 2,
  null => 3,
};

/// The arbitration: both accepted → the stronger verdict, then the
/// one needing less refinement, ties to the classical incumbent;
/// one accepted → it; neither → the classical candidate when it
/// produced one (today's failure path).
CalibrationCandidate? pickCalibrationWinner(
  List<CalibrationCandidate> candidates,
) {
  final usable = [
    for (final candidate in candidates)
      if (candidate.homography != null) candidate,
  ];
  final accepted = [
    for (final candidate in usable)
      if (candidate.accepted) candidate,
  ];
  if (accepted.isNotEmpty) {
    accepted.sort((a, b) {
      // The learned conic, when its own gates and the verify gate both
      // accepted it, outranks the classical proposers: the tap
      // adjudication measured the classical winners' scale error at
      // ~7% for gradientVote while the conic is within tapping noise,
      // and their verdicts do not separate the two.
      final aConic = a.stage == AutoCalibrationStage.learnedConic;
      final bConic = b.stage == AutoCalibrationStage.learnedConic;
      if (aConic != bConic) return aConic ? -1 : 1;
      final byVerdict = _verdictRank(a.verdict)
          .compareTo(_verdictRank(b.verdict));
      if (byVerdict != 0) return byVerdict;
      final byScale = a.refinementScaleError.compareTo(b.refinementScaleError);
      if (byScale != 0) return byScale;
      // Tie: the classical incumbent over the learned challenger.
      if (a.stage == b.stage) return 0;
      return a.stage == AutoCalibrationStage.learnedRim ? 1 : -1;
    });
    var winner = accepted.first;
    // #186's both-pass-but-disagree policy: a winner chosen over
    // another accepted candidate whose scoring geometry disagrees
    // beyond the layout check's own boundary tolerance is
    // CONTESTED — the selection is made visible, never silent.
    // The realistic case is the dim photo where both read
    // can't-verify (both accepted) and the tie-break alone would
    // decide between incompatible transforms.
    // A conic winner is never contested by the classical candidates
    // it was chosen over: they disagree with it by a median 0.14
    // face radii, which is their error, not the conic's.
    if (winner.stage != AutoCalibrationStage.learnedConic &&
        winner.homography != null &&
        accepted.length > 1) {
      var worstConflict = 0.0;
      for (final other in accepted.skip(1)) {
        if (other.homography == null) continue;
        final conflict = geometricDisagreement(
          winner.homography!,
          other.homography!,
        );
        if (conflict > worstConflict) worstConflict = conflict;
      }
      if (worstConflict > kCalibrationDisagreementTolerance) {
        winner = winner.withGeometricDisagreement(worstConflict);
      }
    }
    return winner;
  }
  // Neither passed the gate — hand the classical candidate to the
  // existing mismatch path (its telemetry is the richer one).
  if (usable.isEmpty) return null;
  return usable.firstWhere(
    (candidate) =>
        candidate.stage != AutoCalibrationStage.learnedRim &&
        candidate.stage != AutoCalibrationStage.learnedConic,
    orElse: () => usable.first,
  );
}

CalibrationCandidate _verifyCandidate(
  AutoCalibrationStage stage,
  Homography? homography,
  String? failureReason,
  img.Image photo,
  TargetFace face,
  int resolution,
) {
  if (homography == null) {
    return CalibrationCandidate(stage: stage, failureReason: failureReason);
  }
  final verification = verifySpotCalibration(
    photo,
    face,
    homography,
    resolution: resolution,
    spot: 0,
  );
  return CalibrationCandidate(
    stage: stage,
    homography: homography,
    accepted: verification.accepted,
    refinementScaleError: verification.refinementScaleError,
    verdict: verification.check.verdict,
    failureReason: failureReason,
  );
}

/// The learned conic proposer: the ring-edge evidence through the
/// two-conic bootstrap, then the same verify/refine gate as the
/// others. A bootstrap whose own gates reject the evidence declines
/// without a homography — the classical candidates stand.
CalibrationCandidate _conicCandidate(
  RingEdgeEvidence evidence,
  img.Image photo,
  TargetFace face,
  int resolution,
) {
  const stage = AutoCalibrationStage.learnedConic;
  final ConicBootstrapResult? result;
  try {
    result = evidence.calibrate(photo);
  } on Object catch (error) {
    return CalibrationCandidate(stage: stage, failureReason: '$error');
  }
  if (result == null) {
    return const CalibrationCandidate(
      stage: stage,
      failureReason: 'the ring-edge evidence supports no transform',
    );
  }
  if (!result.accepted) {
    final rings = conicGateLimits(result.gates['n_rings']!);
    final limits = {
      'inc_p95': rings.incidenceP95,
      'stability': rings.stability,
      'layout_median': maxLayoutMedian,
      'inner_p95': maxInnerLayoutP95,
    };
    final failed = [
      for (final entry in limits.entries)
        if (result.gates[entry.key]! > entry.value)
          '${entry.key} ${result.gates[entry.key]!.toStringAsFixed(4)}'
              ' > ${entry.value}',
    ];
    return CalibrationCandidate(
      stage: stage,
      failureReason: 'conic gates failed: ${failed.join(', ')}',
    );
  }
  return _verifyCandidate(
    stage,
    Homography.fromMatrix(alignToCardinalGauge(result.estimate)),
    null,
    photo,
    face,
    resolution,
  );
}

/// The single-face proposers, arbitrated through the same
/// verify/refine gate. Multi-spot faces never come here (the sheet
/// fit owns their geometry). A null [learned] or [learnedConic] — the
/// model asset unavailable, or the conic's feature flag off —
/// leaves that proposer out; with both null this is the classical
/// chain alone.
FutureOr<ArbitratedCalibrationResult?> Function() arbitratedCalibrationWork(
  Uint8List bytes,
  TargetFace face, {
  RimEstimator? learned,
  RingEdgeEvidence? learnedConic,
}) => () {
  final photo = decodePhotoBytes(bytes);
  if (photo == null) return null;
  final resolution = recognitionResolution(face);

  final classical = AutoCalibration().estimate(photo, face);
  final learnedEstimate = learned?.estimate(photo);
  final candidates = [
    _verifyCandidate(
      classical.stage,
      classical.homography,
      classical.failureReason,
      photo,
      face,
      resolution,
    ),
    if (learned != null)
      _verifyCandidate(
        AutoCalibrationStage.learnedRim,
        learnedEstimate?.homography,
        learnedEstimate?.failureReason,
        photo,
        face,
        resolution,
      ),
    if (learnedConic != null)
      _conicCandidate(learnedConic, photo, face, resolution),
  ];

  return ArbitratedCalibrationResult(
    candidates: candidates,
    winner: pickCalibrationWinner(candidates),
    selection: classical.selection,
  );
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

/// One candidate calibration's trip through #66's verify/refine
/// loop: the proposer's homography, the rectified image the loop
/// settled on, and the final verdict.
class SpotVerification {
  const SpotVerification({
    required this.homography,
    required this.rectifiedHomography,
    required this.rectified,
    required this.layout,
    required this.check,
    required this.refinementScaleError,
  });

  /// The candidate as the proposer produced it — what the run record
  /// keeps (refinement stays a detection-time correction).
  final Homography homography;

  /// The homography [rectified] was produced through: [homography], or
  /// the refined one when the loop's correction was kept.
  final Homography rectifiedHomography;

  /// The rectified face the engine sees: through the refined
  /// homography when the loop's correction improved the verdict.
  final img.Image rectified;

  /// The final layout verdict, post-refinement.
  final LayoutCheckResult layout;

  /// The run-record telemetry for [layout].
  final SpotLayoutCheck check;

  /// |s − 1| of the refinement kept, 0 when none — the arbitration's
  /// "less correction needed" signal.
  final double refinementScaleError;

  /// Whether the accept gate let the candidate through.
  bool get accepted => layout.verdict != LayoutVerdict.mismatch;
}

/// Runs #66's measure → correct → re-verify loop for one candidate
/// calibration. Shared by recognition (the accept gate) and the
/// arbitrated calibration (the A/B decision).
SpotVerification verifySpotCalibration(
  img.Image photo,
  TargetFace face,
  Homography homography, {
  required int resolution,
  required int spot,
}) {
  var rectified = rectifyToFace(photo, homography, resolution: resolution);
  var rectifiedHomography = homography;
  var layout = checkLayout(rectified, face);
  var scaleError = 0.0;
  if (layout.verdict != LayoutVerdict.pass) {
    final refined = refineFromBoundaries(homography, layout);
    if (refined != null) {
      final s = (_radialScaleOf(refined, homography) - 1).abs();
      if (s <= _maxRefinementScaleError) {
        final reRectified = rectifyToFace(
          photo,
          refined,
          resolution: resolution,
        );
        final rechecked = checkLayout(reRectified, face);
        if (_refinementImproves(rechecked, layout)) {
          rectified = reRectified;
          rectifiedHomography = refined;
          layout = rechecked;
          scaleError = s;
        }
      }
    }
  }
  return SpotVerification(
    homography: homography,
    rectifiedHomography: rectifiedHomography,
    rectified: rectified,
    layout: layout,
    check: SpotLayoutCheck.fromResult(spot: spot, face: face, result: layout),
    refinementScaleError: scaleError,
  );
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
  final found = <ArrowCandidate>[];
  final checks = <SpotLayoutCheck>[];
  try {
    final photo = decodePhotoBytes(bytes);
    if (photo == null) throw ArgumentError('undecodable photo');
    final resolution = recognitionResolution(face);
    for (var spot = 0; spot < spotHomographies.length; spot++) {
      // #62/#66: the rectified face must agree with the selected type
      // before the engine scores it — the verify/refine loop, shared
      // with the arbitrated calibration.
      final verification = verifySpotCalibration(
        photo,
        face,
        spotHomographies[spot],
        resolution: resolution,
        spot: spot,
      );
      // #63's telemetry: the check's per-spot summary rides the work
      // result — and the mismatch exception, below — into the run
      // record, the failing spot's entry included.
      checks.add(verification.check);
      if (!verification.accepted) {
        throw LayoutMismatchException(
          spot: spot,
          result: verification.layout,
          checks: checks,
        );
      }
      // The derived-spot gate: a spot placed by geometry alone must
      // earn a pass — can't-verify is enough for a rim-confirmed or
      // hand-tapped spot, never for an unconfirmed derivation.
      final requiresPass =
          spot < requireLayoutPass.length && requireLayoutPass[spot];
      if (requiresPass && verification.layout.verdict != LayoutVerdict.pass) {
        throw LayoutMismatchException(
          spot: spot,
          result: verification.layout,
          reason:
              'derived calibration unverifiable — '
              '${verification.layout.reason}',
          checks: checks,
        );
      }
      final spotCandidates = await engine.detectArrows(
        RecognitionImage(image: verification.rectified, face: face),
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
  } finally {
    // The learned engine keeps its compiled model across spots; the
    // isolate's end would otherwise leak it.
    releaseEngine(engine);
  }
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
