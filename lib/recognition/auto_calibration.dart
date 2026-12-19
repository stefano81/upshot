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
import 'ring_homography.dart';
import 'zone_profile.dart';

/// Which chain stage produced (or last failed) a calibration.
enum AutoCalibrationStage {
  /// `RingHomographyEstimator` — largest closed contour, native.
  rimContour,

  /// `GradientVotingEstimator` — zone-color anchored, pure Dart.
  gradientVote,

  /// `ZoneProfileEstimator` — inner zone boundaries, pure Dart.
  zoneProfile,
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
    this.zoneProfile = const ZoneProfileEstimator(),
  });

  final RingHomographyEstimator contour;
  final GradientVotingEstimator voting;
  final ZoneProfileEstimator zoneProfile;

  /// Runs the chain on [photo]. The zone-profile stage derives its
  /// ink-run geometry from [face]; the contour and voting stages
  /// measure the rim directly and stay face-agnostic.
  AutoCalibrationResult estimate(img.Image photo, TargetFace face) {
    final fromContour = contour.estimate(photo);
    if (fromContour != null) {
      return AutoCalibrationResult(
        homography: fromContour,
        stage: AutoCalibrationStage.rimContour,
      );
    }
    final fromVoting = voting.estimateDetailed(photo);
    if (fromVoting.homography != null) {
      return AutoCalibrationResult(
        homography: fromVoting.homography,
        stage: AutoCalibrationStage.gradientVote,
      );
    }
    final fromZones = zoneProfile.estimateDetailed(photo, face);
    return AutoCalibrationResult(
      homography: fromZones.homography,
      stage: AutoCalibrationStage.zoneProfile,
      failureReason: fromZones.rejection,
    );
  }
}
