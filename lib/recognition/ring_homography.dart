/// Automatic face calibration: estimate the photo→face homography
/// from the target's rings (docs/DESIGN.md, "Input strategy").
///
/// The outer ring — the face rim — is the largest closed contour in
/// an edge map of the photo (every inner zone boundary is a smaller
/// concentric curve). Fitting an ellipse to it and matching the
/// ellipse's axis extremes to the face's cardinal points yields the
/// calibration, the same four-correspondence form the manual taps
/// produce — so the rest of the pipeline (rectification, taps, ring
/// overlay) is unchanged.
///
/// v1 is affine: an ellipse determines a circle's image only up to
/// perspective, and this takes the tilt-free member of that family
/// (rotation + anisotropic scale, no keystone). For the mild tilts
/// of a phone photo taken towards the boss that is close; the ring
/// overlay shows the fit, and the manual four-point calibration
/// stays the precise path for wonky shots. A future refinement can
/// use a second ring to solve the true perspective.
///
/// The rim must be fully inside the photo: a face that exactly fills
/// the frame edge-to-edge loses its rim edge at the image border,
/// and the largest closed contour then becomes an inner zone
/// boundary. Shoot with a little boss margin.
///
/// Requires the OpenCV native library; callers fall back to manual
/// calibration when [estimate] returns null.
library;

import 'dart:math' as math;

import 'package:image/image.dart' as img;
import 'package:opencv_dart/opencv_dart.dart' as cv;

import '../photos/homography.dart';

/// One candidate rim: an ellipse fitted to a substantial closed
/// contour, with the contour's enclosed area for size gating and
/// ordering.
class RimCandidate {
  const RimCandidate({required this.ellipse, required this.area});

  final cv.RotatedRect ellipse;

  /// Enclosed contour area, photo pixels².
  final double area;

  /// The ellipse's mean radius (geometric mean of the semi-axes) —
  /// the scale estimate the sheet layout fit compares across spots.
  double get meanRadius {
    final major = math.max(ellipse.size.width, ellipse.size.height);
    final minor = math.min(ellipse.size.width, ellipse.size.height);
    return math.sqrt(major * minor) / 2;
  }
}

/// The rim-detection pipeline shared by the calibration estimators:
/// Canny edges → closed contours → an ellipse per substantial
/// contour, largest first. Substantial = enclosed area at least
/// `min(w,h)² / 100` — a contour that small cannot belong to a rim
/// passing the estimators' major-axis gates, and skipping the
/// ellipse fit for the noise majority keeps photos with thousands
/// of contours cheap. Beyond the area floor and `fitEllipse`'s
/// five-point requirement this is ungated: callers apply their own
/// plausibility (the single-spot estimator gates only the largest,
/// keeping its largest-contour-or-nothing contract; the sheet fit
/// gates every candidate).
List<RimCandidate> rimCandidates(img.Image photo) {
  final width = photo.width;
  final height = photo.height;
  final gray = cv.Mat.fromList(height, width, cv.MatType.CV_8UC1, [
    for (final p in photo) (0.299 * p.r + 0.587 * p.g + 0.114 * p.b).round(),
  ]);
  final blurred = cv.gaussianBlur(gray, (5, 5), 0);
  final edges = cv.canny(blurred, 80, 160);
  final (contours, hierarchy) = cv.findContours(
    edges,
    cv.RETR_LIST,
    cv.CHAIN_APPROX_SIMPLE,
  );

  // Native handles are process-global; Dart's GC cannot reclaim
  // them, so every exit path must dispose.
  try {
    final areaFloor = math.min(width, height) * math.min(width, height) / 100;
    final candidates = <RimCandidate>[];
    for (final contour in contours) {
      final area = cv.contourArea(contour);
      if (area < areaFloor || contour.length < 5) continue;
      candidates.add(RimCandidate(ellipse: cv.fitEllipse(contour), area: area));
    }
    candidates.sort((a, b) => b.area.compareTo(a.area));
    return candidates;
  } finally {
    gray.dispose();
    blurred.dispose();
    edges.dispose();
    contours.dispose();
    hierarchy.dispose();
  }
}

class RingHomographyEstimator {
  const RingHomographyEstimator({this.maxAxisRatio = 2.0});

  /// Reject absurdly eccentric rim fits — a real target seen from
  /// any shootable angle is much rounder than this.
  final double maxAxisRatio;

  /// Estimates the photo-pixel → face-space homography, or null when
  /// no plausible rim is found (let the caller fall back to manual
  /// calibration).
  ///
  /// [candidates] reuses an already-enumerated pool (the selection
  /// shares one Canny pass with this stage). [selectionIndex] is
  /// #63's advisory seam: the selection's winner replaces the
  /// largest-contour lock — the rim encloses every other ring on a
  /// single-target photo, but on a multi-target one the largest
  /// contour is simply the biggest thing, spot or face alike. The
  /// same plausibility gates apply to whichever candidate is
  /// chosen, and a selected candidate that fails them relaxes to
  /// today's largest-area choice: the seam is never worse than
  /// frame-wide.
  Homography? estimate(
    img.Image photo, {
    List<RimCandidate>? candidates,
    int? selectionIndex,
  }) {
    final width = photo.width;
    final height = photo.height;
    final pool = candidates ?? rimCandidates(photo);

    // The rim encloses every other ring: the largest enclosed
    // area — first candidate, or nothing.
    if (pool.isEmpty) return null;
    var index = 0;
    if (selectionIndex != null &&
        selectionIndex > 0 &&
        selectionIndex < pool.length) {
      index = selectionIndex;
    }
    final homography = _plausibleHomography(pool[index], width, height);
    if (homography != null) return homography;
    if (index != 0) {
      // The selection's winner failed the plausibility gates —
      // relax to today's largest-contour choice.
      return _plausibleHomography(pool.first, width, height);
    }
    return null;
  }

  /// Plausibility: a round-enough, substantial ellipse near the
  /// middle of the photo. Anything else is a misdetected rim.
  Homography? _plausibleHomography(
    RimCandidate candidate,
    int width,
    int height,
  ) {
    final ellipse = candidate.ellipse;
    final center = ellipse.center;
    final major = math.max(ellipse.size.width, ellipse.size.height);
    final minor = math.min(ellipse.size.width, ellipse.size.height);
    if (minor <= 0 || major / minor > maxAxisRatio) return null;
    if (major < math.min(width, height) / 8) return null;
    final margin = major;
    if (center.x < -margin ||
        center.x > width + margin ||
        center.y < -margin ||
        center.y > height + margin) {
      return null;
    }
    return homographyFromEllipse(ellipse);
  }
}

/// The ellipse's axis extremes ↔ the face's cardinal points (see
/// the library docs for the symmetry argument and the affine-v1
/// caveat). Shared with the sheet-level calibration (#24), which
/// builds one homography per detected rim the same way.
Homography homographyFromEllipse(cv.RotatedRect ellipse) {
  final center = ellipse.center;
  // OpenCV's RotatedRect angle belongs to the *width* axis, which
  // is not necessarily the major one — normalize so the angle and
  // lengths describe the major axis.
  var majorAngle = ellipse.angle * math.pi / 180;
  var majorLength = ellipse.size.width;
  var minorLength = ellipse.size.height;
  if (ellipse.size.height > ellipse.size.width) {
    majorAngle += math.pi / 2;
    majorLength = ellipse.size.height;
    minorLength = ellipse.size.width;
  }
  final ux = (
    majorLength / 2 * math.cos(majorAngle),
    majorLength / 2 * math.sin(majorAngle),
  );
  final uy = (
    -minorLength / 2 * math.sin(majorAngle),
    minorLength / 2 * math.cos(majorAngle),
  );
  return Homography.fromPointPairs([
    HomographyPointPair(
      photoX: center.x + ux.$1,
      photoY: center.y + ux.$2,
      faceX: 1,
      faceY: 0,
    ),
    HomographyPointPair(
      photoX: center.x - ux.$1,
      photoY: center.y - ux.$2,
      faceX: -1,
      faceY: 0,
    ),
    HomographyPointPair(
      photoX: center.x + uy.$1,
      photoY: center.y + uy.$2,
      faceX: 0,
      faceY: 1,
    ),
    HomographyPointPair(
      photoX: center.x - uy.$1,
      photoY: center.y - uy.$2,
      faceX: 0,
      faceY: -1,
    ),
  ]);
}
