/// The learned-alignment seam: a single-face rim estimator that can
/// sit in front of the classical auto-calibration chain.
///
/// Kept separate from `auto_calibration.dart` so the learned
/// implementation (LiteRT, asset loading) does not leak into the
/// chain's pure-Dart contract. A null homography means "decline" —
/// the chain falls through to its classical stages, exactly as it
/// does for a failed contour/vote/zone stage.
library;

import 'package:image/image.dart' as img;

import '../photos/homography.dart';

/// One learned-estimator outcome: a photo→face homography, or a
/// decline with a reason.
class RimEstimate {
  const RimEstimate({this.homography, this.failureReason});

  final Homography? homography;
  final String? failureReason;
}

/// A single-face rim estimator. Implementations must be sendable
/// across the recognition isolate boundary.
abstract interface class RimEstimator {
  RimEstimate estimate(img.Image photo);
}
