/// The auto-calibration chain: photo in, homography or failure out.
///
/// Stage 1 is the rim-seeking contour estimator (native OpenCV);
/// stage 2 the gradient-voting estimator (pure Dart, zone-color
/// anchored — issue #32); stage 3 the zone-color radial profile
/// (pure Dart, inner rings only — issue #21), which catches what
/// both rim-measuring stages cannot: a close-up that clips the rim
/// out of the frame, a blended rim with crisp zones. The chain's
/// contract is its stages' contract: a homography, or a failure
/// with the reason, so the caller falls back to manual taps and
/// never gets a garbage transform. The stage that succeeded is
/// reported — the run record stores it, and the per-stage field
/// stats (#20's machinery) decide whether the order should flip
/// someday (#32's step 3).
library;

import 'package:image/image.dart' as img;

import '../domain/target_face.dart';
import '../photos/homography.dart';
import 'gradient_voting.dart';
import 'rim_estimator.dart';
import 'ring_homography.dart';
import 'target_selection.dart';
import 'zone_profile.dart';

/// Which chain stage produced (or last failed) a calibration.
enum AutoCalibrationStage {
  /// `RingHomographyEstimator` — largest closed contour, native.
  rimContour,

  /// `GradientVotingEstimator` — zone-color anchored, pure Dart.
  gradientVote,

  /// `ZoneProfileEstimator` — inner zone boundaries, pure Dart.
  zoneProfile,

  /// The learned single-face coordinate head — the alternative
  /// pipeline's proposal, before classical refinement.
  learnedRim,

  /// The learned ring-edge net feeding the two-conic bootstrap
  /// (`RingEdgeEvidence.calibrate`) — the proposer behind the
  /// `LEARNED_CONIC` flag (on by default).
  learnedConic,
}

/// The chain's outcome.
class AutoCalibrationResult {
  const AutoCalibrationResult({
    this.homography,
    required this.stage,
    this.failureReason,
    this.selection,
  });

  /// The calibration (photo pixels → face space), or null.
  final Homography? homography;

  /// The stage that succeeded — with a null homography, the stage
  /// that failed last.
  final AutoCalibrationStage stage;

  /// Why the chain failed, when it did.
  final String? failureReason;

  /// #63's target selection, when it ran (single-spot faces): the
  /// scored pool and the aim it gave the contour stage. Pure data —
  /// it crosses the recognition isolate's port into the run
  /// record's `selection` telemetry.
  final SelectionResult? selection;
}

class AutoCalibration {
  const AutoCalibration({
    this.contour = const RingHomographyEstimator(),
    this.voting = const GradientVotingEstimator(),
    this.zoneProfile = const ZoneProfileEstimator(),
    this.learned,
  });

  final RingHomographyEstimator contour;
  final GradientVotingEstimator voting;
  final ZoneProfileEstimator zoneProfile;

  /// The alternative pipeline's learned single-face front-end. Null
  /// (the default) keeps the chain exactly classical. A decline falls
  /// through to the classical stages; multi-spot faces never use it
  /// (the sheet fit owns their geometry).
  final RimEstimator? learned;

  /// Runs the chain on [photo]. The zone-profile stage derives its
  /// ink-run geometry from [face]; the contour and voting stages
  /// measure the rim directly and stay face-agnostic.
  ///
  /// #63's advisory seam runs first on single-spot faces: the
  /// selection scores the contour pool and aims the contour stage —
  /// the winner's ellipse instead of the largest-contour lock. Every
  /// relax path (empty pool, no survivor, unresolved ambiguity, a
  /// winner failing the plausibility gates) lands exactly on today's
  /// behavior, so the seam is never worse than frame-wide. Multi-spot
  /// faces keep the sheet fit's own candidate handling; extending
  /// the pool interface there is the follow-up. The later stages
  /// stay frame-wide for now — per-stage region parameters grow
  /// opportunistically after.
  AutoCalibrationResult estimate(
    img.Image photo,
    TargetFace face, {
    int? pickPoolIndex,
  }) {
    // The ambiguity question's answer (#63): calibrate exactly the
    // picked candidate, plausibility gates and all — no re-scoring,
    // the pool re-enumerates and the pick indexes it. The selection
    // telemetry stays the caller's: the original ambiguous result
    // with the user's pick recorded on it.
    if (pickPoolIndex != null) {
      return AutoCalibrationResult(
        homography: contour.estimate(photo, selectionIndex: pickPoolIndex),
        stage: AutoCalibrationStage.rimContour,
      );
    }
    String? learnedFailure;
    if (face.spotCount == 1 && learned != null) {
      final proposal = learned!.estimate(photo);
      if (proposal.homography != null) {
        return AutoCalibrationResult(
          homography: proposal.homography,
          stage: AutoCalibrationStage.learnedRim,
        );
      }
      learnedFailure = proposal.failureReason;
    }
    SelectionResult? selection;
    List<RimCandidate>? pool;
    if (face.spotCount == 1) {
      pool = rimCandidates(photo);
      selection = selectTarget(photo, face, pool: pool);
    }
    final fromContour = pool == null
        ? contour.estimate(photo)
        : contour.estimate(
            photo,
            candidates: pool,
            selectionIndex:
                selection != null &&
                    !selection.relaxed &&
                    !selection.ambiguous &&
                    selection.winnerPoolIndex >= 0
                ? selection.winnerPoolIndex
                : null,
          );
    if (fromContour != null) {
      return AutoCalibrationResult(
        homography: fromContour,
        stage: AutoCalibrationStage.rimContour,
        selection: selection,
      );
    }
    final fromVoting = voting.estimateDetailed(photo);
    if (fromVoting.homography != null) {
      return AutoCalibrationResult(
        homography: fromVoting.homography,
        stage: AutoCalibrationStage.gradientVote,
        selection: selection,
      );
    }
    final fromZones = zoneProfile.estimateDetailed(photo, face);
    return AutoCalibrationResult(
      homography: fromZones.homography,
      stage: AutoCalibrationStage.zoneProfile,
      failureReason: fromZones.rejection ?? learnedFailure,
      selection: selection,
    );
  }
}
