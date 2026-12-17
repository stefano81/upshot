/// The auto-calibration chain: photo in, homography or failure out.
///
/// Stage 1 is the rim-seeking contour estimator (native OpenCV);
/// stage 2 the gradient-voting estimator (pure Dart, zone-color
/// anchored — issue #32). The chain's contract is its stages'
/// contract: a homography, or a failure with the reason, so the
/// caller falls back to manual taps and never gets a garbage
/// transform. The stage that succeeded is reported — the run
/// record stores it, and the per-stage field stats (#20's
/// machinery) decide whether the order should flip someday
/// (#32's step 3).
library;

import 'package:image/image.dart' as img;

import '../photos/homography.dart';
import 'gradient_voting.dart';
import 'ring_homography.dart';

/// Which chain stage produced (or last failed) a calibration.
enum AutoCalibrationStage {
  /// `RingHomographyEstimator` — largest closed contour, native.
  rimContour,

  /// `GradientVotingEstimator` — zone-color anchored, pure Dart.
  gradientVote,
}

/// The chain's outcome.
class AutoCalibrationResult {
  const AutoCalibrationResult({
    this.homography,
    required this.stage,
    this.failureReason,
  });

  /// The calibration (photo pixels → face space), or null.
  final Homography? homography;

  /// The stage that succeeded — with a null homography, the stage
  /// that failed last.
  final AutoCalibrationStage stage;

  /// Why the chain failed, when it did.
  final String? failureReason;
}

class AutoCalibration {
  const AutoCalibration({
    this.contour = const RingHomographyEstimator(),
    this.voting = const GradientVotingEstimator(),
  });

  final RingHomographyEstimator contour;
  final GradientVotingEstimator voting;

  /// Runs the chain on [photo].
  AutoCalibrationResult estimate(img.Image photo) {
    final fromContour = contour.estimate(photo);
    if (fromContour != null) {
      return AutoCalibrationResult(
        homography: fromContour,
        stage: AutoCalibrationStage.rimContour,
      );
    }
    final fromVoting = voting.estimateDetailed(photo);
    return AutoCalibrationResult(
      homography: fromVoting.homography,
      stage: AutoCalibrationStage.gradientVote,
      failureReason: fromVoting.rejection,
    );
  }
}
