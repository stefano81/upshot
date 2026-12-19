/// Sheet-level calibration for multi-spot faces (#24): the joint
/// fit of the printed spot layout to every detected rim (decision:
/// DESIGN.md "Decided", 2026-12-17).
///
/// One spot's rim exactly determines that spot's homography with
/// zero redundancy — localization noise passes straight through.
/// The sheet fit instead matches every detected rim to the printed
/// layout ([TargetFace.sheetSpotCentersCm]): rims that agree with
/// the layout merge (noise averages over the whole sheet's lever
/// arm), a rim that disagrees drops (two still determine), and
/// spots whose rim was never seen are placed from the layout. Three
/// rims agreeing with the layout is itself the multi-face detector,
/// the spot indexer and the false-positive filter — on exactly the
/// dim photos where single-rim detection struggles.
///
/// Stages, all traceable through [SheetEstimateResult]:
///
/// 1. rim candidates ([rimCandidates]) gated for plausibility, each
///    kept (the single-spot estimator keeps only the largest);
/// 2. layout hypotheses: every ordered pair of candidates matched to
///    every ordered pair of template spots defines a similarity
///    (translation + rotation + scale); remaining spots claim the
///    nearest unclaimed candidate within tolerance — the hypothesis
///    with the most assigned spots and least residual wins;
/// 3. per-rim homographies ([homographyFromEllipse]) composed with
///    the template's spot transforms give candidate photo → sheet
///    transforms, merged by per-sample-point medians (robust to one
///    bad rim) into the consensus sheet homography — a rim whose
///    images deviate from the consensus beyond
///    [consensusDropRadii] is dropped and the merge redone;
/// 4. per-spot homographies from the merged transform — the direct
///    evidence of every agreeing rim, unlike a single spot's
///    zero-redundancy fit.
///
/// Requires the OpenCV native library; the chain falls back to
/// manual calibration when [estimate] reports a rejection.
library;

import 'dart:math' as math;

import 'package:image/image.dart' as img;

import '../domain/target_face.dart';
import '../photos/homography.dart';
import 'ring_homography.dart';

/// How a spot's calibration was obtained.
enum SpotProvenance {
  /// The spot's rim was detected and matched to the layout.
  seen,

  /// The spot's rim was detected, matched, and locally refined on
  /// top of the sheet fit (the paper-bow cascade).
  seenRefined,

  /// No rim was detected for the spot — the merged sheet fit placed
  /// it from the printed layout.
  derived,
}

/// One spot's calibration: photo pixels → that spot's face space
/// (unit circle, the contract `rectifyToFace` and the engines
/// consume), plus how it was obtained.
class SpotCalibration {
  const SpotCalibration({required this.homography, required this.provenance});

  final Homography homography;
  final SpotProvenance provenance;
}

/// The estimator's full outcome — homographies and provenance per
/// spot in reading order, the consensus photo → sheet transform,
/// which candidates matched, and the rejection reason on failure.
class SheetEstimateResult {
  const SheetEstimateResult({
    required this.sheetHomography,
    required this.spots,
    required this.matchedCandidateIndices,
    required this.candidateCount,
    required this.droppedCandidates,
    required this.rejection,
  });

  /// Photo pixels → sheet centimeters, or null on failure.
  final Homography? sheetHomography;

  /// Empty on failure; otherwise one entry per spot, reading order.
  final List<SpotCalibration> spots;

  /// Per spot: the rim-candidate index that matched it, or -1 when
  /// derived. Empty on failure.
  final List<int> matchedCandidateIndices;

  /// How many plausible rim candidates the extraction found.
  final int candidateCount;

  /// Candidate indices the layout fit rejected (gated out before
  /// the fit, or dropped by consensus).
  final List<int> droppedCandidates;

  /// Why the estimate failed, when it did.
  final String? rejection;

  bool get accepted => sheetHomography != null && spots.isNotEmpty;
}

class SheetCalibrationEstimator {
  const SheetCalibrationEstimator({
    this.maxAxisRatio = 2.0,
    this.minRimFraction = 8.0,
    this.centerToleranceRadii = 0.35,
    this.radiusTolerance = 0.2,
    this.consensusDropRadii = 0.35,
  });

  /// Reject absurdly eccentric rim fits — the single-spot
  /// estimator's gate, applied per candidate here.
  final double maxAxisRatio;

  /// A rim's major axis must span at least min(w,h) / this — the
  /// single-spot estimator's floor.
  final double minRimFraction;

  /// A candidate claims a predicted spot when its center sits
  /// within this many of the predicted spot's radii — loose, because
  /// the pair-derived similarity carries no perspective.
  final double centerToleranceRadii;

  /// …and when its mean radius agrees with the predicted spot's
  /// radius within this fraction. Perspective stretches rims (the
  /// 2026-12-18 photos measured ~18% apex/base radius spread), but
  /// an inner zone ring masquerading as a spot is off by ≥20% —
  /// the tolerance walks that line.
  final double radiusTolerance;

  /// A rim drops from the consensus when its sample-point images
  /// deviate from the per-point median by more than this many of
  /// its own radii on average.
  final double consensusDropRadii;

  /// Fits [face]'s printed layout to the photo's rims. Fails loudly
  /// (rejection set, no homographies) when fewer than two rims agree
  /// with the layout — the caller falls back to manual calibration,
  /// never to a garbage transform.
  SheetEstimateResult estimate(img.Image photo, TargetFace face) {
    if (face.spotCount < 2) {
      throw ArgumentError('sheet calibration is for multi-spot faces');
    }

    final template = face.sheetSpotCentersCm;
    final radiusCm = face.radiusCm;
    final width = photo.width;
    final height = photo.height;

    // -- 1. Plausible rim candidates (original indices kept). ------
    final all = rimCandidates(photo);
    final gated = <int, RimCandidate>{};
    final dropped = <int>[];
    for (var i = 0; i < all.length; i++) {
      final candidate = all[i];
      final ellipse = candidate.ellipse;
      final center = ellipse.center;
      final major = math.max(ellipse.size.width, ellipse.size.height);
      final minor = math.min(ellipse.size.width, ellipse.size.height);
      final plausible =
          minor > 0 &&
          major / minor <= maxAxisRatio &&
          major >= math.min(width, height) / minRimFraction &&
          center.x >= -major &&
          center.x <= width + major &&
          center.y >= -major &&
          center.y <= height + major;
      if (plausible) {
        gated[i] = candidate;
      } else {
        dropped.add(i);
      }
    }
    if (gated.length < 2) {
      return _rejected(
        candidateCount: all.length,
        dropped: dropped,
        reason:
            'sheet fit needs at least two plausible rims '
            '(${gated.length} of ${all.length} candidates) — '
            'shoot with more of the sheet in frame',
      );
    }

    // -- 2. The best layout assignment. ----------------------------
    final best = _bestAssignment(gated, template, radiusCm);
    if (best == null) {
      return _rejected(
        candidateCount: all.length,
        dropped: dropped,
        reason:
            'no pair of rims agrees with the printed layout '
            '(${gated.length} candidates) — wrong face for the photo?',
      );
    }

    // -- 3. Per-rim photo → sheet transforms, consensus merge. -----
    final merged = _consensusMerge(
      face: face,
      assignment: best.assignment,
      hypothesis: best.hypothesis,
      gated: gated,
      dropped: dropped,
    );
    if (merged == null) {
      return SheetEstimateResult(
        sheetHomography: null,
        spots: const [],
        // The assignment the merge could not reconcile — the
        // harness's tables want which rims were tried.
        matchedCandidateIndices: [
          for (var spot = 0; spot < template.length; spot++)
            best.assignment[spot] ?? -1,
        ],
        candidateCount: all.length,
        droppedCandidates: dropped,
        rejection:
            'the matched rims disagree with the layout beyond '
            '${consensusDropRadii.toStringAsFixed(2)} radii — '
            'not a ${face.name} sheet?',
      );
    }
    final (sheetFromPhoto, kept) = merged;

    // -- 4. Per-spot homographies from the merged transform. -------
    // A rim dropped by the merge demotes its spot to derived — the
    // layout places it, not the rejected measurement.
    final spots = <SpotCalibration>[];
    final matched = <int>[];
    for (var spot = 0; spot < template.length; spot++) {
      final spotFromUnit = _spotFromUnit(face, spot);
      final candidateIndex = kept[spot];
      spots.add(
        SpotCalibration(
          homography: spotFromUnit.inverse.compose(sheetFromPhoto),
          provenance: candidateIndex == null
              ? SpotProvenance.derived
              : SpotProvenance.seen,
        ),
      );
      matched.add(candidateIndex ?? -1);
    }
    // Gated candidates the winning hypothesis never claimed are
    // layout rejects too — report them with the rest.
    for (final index in gated.keys) {
      if (!kept.containsValue(index) && !dropped.contains(index)) {
        dropped.add(index);
      }
    }
    return SheetEstimateResult(
      sheetHomography: sheetFromPhoto,
      spots: spots,
      matchedCandidateIndices: matched,
      candidateCount: all.length,
      droppedCandidates: dropped,
      rejection: null,
    );
  }

  SheetEstimateResult _rejected({
    required int candidateCount,
    required List<int> dropped,
    required String reason,
  }) => SheetEstimateResult(
    sheetHomography: null,
    spots: const [],
    matchedCandidateIndices: const [],
    candidateCount: candidateCount,
    droppedCandidates: dropped,
    rejection: reason,
  );

  // -- The layout assignment ------------------------------------------------

  /// The best layout hypothesis: the assignment of candidate
  /// indices (into [gated]'s values) to template spots, with the
  /// similarity that won — or null when no hypothesis assigns at
  /// least two spots within tolerance.
  ({Map<int, int> assignment, _Similarity hypothesis})? _bestAssignment(
    Map<int, RimCandidate> gated,
    List<(double, double)> template,
    double radiusCm,
  ) {
    final indices = gated.keys.toList();
    ({Map<int, int> assignment, _Similarity hypothesis})? best;
    // Scored lexicographically: most spots assigned, least
    // residual, then the smallest rotation — symmetric layouts (a
    // column of identical circles, a triangle of them) admit
    // several geometrically equivalent assignments, and a camera
    // cannot mirror, so the least-rotated reading is the upright
    // one. Beyond ±90° of upright the spot indices permute; the
    // per-session anchoring that would pin them across photos is
    // noted in the class docs.
    var bestCount = -1;
    var bestResidual = double.infinity;
    var bestRotation = double.infinity;
    for (var ii = 0; ii < indices.length; ii++) {
      for (var jj = 0; jj < indices.length; jj++) {
        if (jj == ii) continue;
        final i = indices[ii];
        final j = indices[jj];
        for (var a = 0; a < template.length; a++) {
          for (var b = 0; b < template.length; b++) {
            if (b == a) continue;
            final hypothesis = _similarityFromPair(
              gated[i]!,
              template[a],
              gated[j]!,
              template[b],
            );
            if (hypothesis == null) continue;
            final outcome = _assignRemaining(
              hypothesis,
              gated,
              {a: i, b: j},
              template,
              radiusCm,
            );
            if (outcome == null) continue;
            final rotation = hypothesis.rotationAngle.abs();
            final better =
                outcome.$1 > bestCount ||
                (outcome.$1 == bestCount && outcome.$2 < bestResidual) ||
                (outcome.$1 == bestCount &&
                    outcome.$2 == bestResidual &&
                    rotation < bestRotation);
            if (better) {
              bestCount = outcome.$1;
              bestResidual = outcome.$2;
              bestRotation = rotation;
              best = (assignment: outcome.$3, hypothesis: hypothesis);
            }
          }
        }
      }
    }
    return best;
  }

  /// The similarity (template cm → photo px) two correspondences
  /// determine, or null when the template pair is degenerate.
  _Similarity? _similarityFromPair(
    RimCandidate first,
    (double, double) firstSpot,
    RimCandidate second,
    (double, double) secondSpot,
  ) {
    final templateDx = secondSpot.$1 - firstSpot.$1;
    final templateDy = secondSpot.$2 - firstSpot.$2;
    final templateDistance = math.sqrt(
      templateDx * templateDx + templateDy * templateDy,
    );
    if (templateDistance < 1e-9) return null;
    final firstCenter = first.ellipse.center;
    final secondCenter = second.ellipse.center;
    final photoDx = secondCenter.x - firstCenter.x;
    final photoDy = secondCenter.y - firstCenter.y;
    final scale =
        math.sqrt(photoDx * photoDx + photoDy * photoDy) / templateDistance;
    if (scale < 1e-9) return null;
    final cos =
        (templateDx * photoDx + templateDy * photoDy) /
        (templateDistance * templateDistance * scale);
    final sin =
        (templateDx * photoDy - templateDy * photoDx) /
        (templateDistance * templateDistance * scale);
    return _Similarity(
      cos,
      sin,
      scale,
      firstCenter.x - scale * (cos * firstSpot.$1 - sin * firstSpot.$2),
      firstCenter.y - scale * (sin * firstSpot.$1 + cos * firstSpot.$2),
    );
  }

  /// Extends the seed assignment with every unclaimed spot's nearest
  /// candidate within tolerance. Returns (assigned count, residual,
  /// assignment) or null when the seed pair itself is inconsistent.
  (int, double, Map<int, int>)? _assignRemaining(
    _Similarity hypothesis,
    Map<int, RimCandidate> gated,
    Map<int, int> seed,
    List<(double, double)> template,
    double radiusCm,
  ) {
    final assignment = Map.of(seed);
    var residual = 0.0;
    // The seed pair's own radii must agree with the implied scale —
    // a fragment rim paired with a real rim does not.
    for (final entry in seed.entries) {
      final candidate = gated[entry.value]!;
      final predictedRadius = hypothesis.scale * radiusCm;
      final mismatch =
          (candidate.meanRadius - predictedRadius).abs() / predictedRadius;
      if (mismatch > radiusTolerance) return null;
      residual += mismatch;
    }
    for (var spot = 0; spot < template.length; spot++) {
      if (assignment.containsKey(spot)) continue;
      final (px, py) = hypothesis.apply(template[spot].$1, template[spot].$2);
      final predictedRadius = hypothesis.scale * radiusCm;
      var bestCandidate = -1;
      var bestDistance = centerToleranceRadii * predictedRadius;
      for (final entry in gated.entries) {
        if (assignment.containsValue(entry.key)) continue;
        final center = entry.value.ellipse.center;
        final distance = math.sqrt(
          (center.x - px) * (center.x - px) + (center.y - py) * (center.y - py),
        );
        final mismatch =
            (entry.value.meanRadius - predictedRadius).abs() / predictedRadius;
        if (distance > bestDistance || mismatch > radiusTolerance) continue;
        bestDistance = distance;
        bestCandidate = entry.key;
      }
      if (bestCandidate >= 0) {
        assignment[spot] = bestCandidate;
        residual += bestDistance / predictedRadius;
      }
    }
    return (assignment.length, residual, assignment);
  }

  // -- The consensus merge --------------------------------------------------

  /// The joint fit: every matched rim contributes its four
  /// axis-aligned photo extremes paired with the spot circle's
  /// cardinal points in sheet centimeters, and one least-squares
  /// homography absorbs them all — noise averages, exactly the
  /// merge the design decided on. Extremes, not the ellipse's own
  /// axes: a fitted circle's axis direction is arbitrary, which
  /// radial single-spot scoring never sees but sheet composition
  /// would; the bounding-box extremes carry no such freedom and
  /// are exact under the affine approximation the single-spot
  /// estimator already makes. A rim whose extremes the fit misses
  /// by more than [consensusDropRadii] on average drops and the
  /// fit redoes; at least two must survive.
  (Homography, Map<int, int>)? _consensusMerge({
    required TargetFace face,
    required Map<int, int> assignment,
    required _Similarity hypothesis,
    required Map<int, RimCandidate> gated,
    required List<int> dropped,
  }) {
    final radiusCm = face.radiusCm;
    var kept = Map.of(assignment);
    while (true) {
      final pairsBySpot = <int, List<HomographyPointPair>>{};
      for (final entry in kept.entries) {
        pairsBySpot[entry.key] = _cardinalPairs(
          gated[entry.value]!,
          face.sheetSpotCentersCm[entry.key],
          radiusCm,
          hypothesis,
        );
      }
      final Homography fit;
      try {
        fit = Homography.fromPointPairsLeastSquares([
          for (final pairs in pairsBySpot.values) ...pairs,
        ]);
      } on ArgumentError {
        return null;
      }
      // Per-rim residual: how far the fit places that rim's photo
      // extremes from the sheet cardinal points, in centimeters.
      var worstSpot = -1;
      var worstResidual = 0.0;
      for (final entry in pairsBySpot.entries) {
        var residual = 0.0;
        for (final pair in entry.value) {
          final (sx, sy) = fit.apply(pair.photoX, pair.photoY);
          residual += math.sqrt(
            (sx - pair.faceX) * (sx - pair.faceX) +
                (sy - pair.faceY) * (sy - pair.faceY),
          );
        }
        residual /= entry.value.length;
        if (residual > consensusDropRadii * radiusCm &&
            residual > worstResidual) {
          worstResidual = residual;
          worstSpot = entry.key;
        }
      }
      if (worstSpot >= 0) {
        if (kept.length <= 2) return null;
        dropped.add(kept.remove(worstSpot)!);
        continue;
      }
      return (fit, kept);
    }
  }

  /// The rim's four support points along the hypothesis-rotated
  /// cardinal directions, paired with the spot circle's cardinal
  /// points in sheet centimeters (top, right, bottom, left — the
  /// manual flow's tap order). The pairing follows the winning
  /// layout hypothesis's rotation, not the photo's axes: a sheet
  /// photographed at an angle (or the symmetric-layout equivalent
  /// assignments) maps sheet-up to a rotated photo direction, and
  /// the rim point furthest along THAT direction is where the
  /// sheet cardinal's image sits under the affine approximation.
  List<HomographyPointPair> _cardinalPairs(
    RimCandidate candidate,
    (double, double) spotCenter,
    double radiusCm,
    _Similarity hypothesis,
  ) {
    final ellipse = candidate.ellipse;
    final center = ellipse.center;
    // Normalize to the major-axis angle with semi-axes a ≥ b (the
    // same convention as homographyFromEllipse).
    var theta = ellipse.angle * math.pi / 180;
    var a = ellipse.size.width / 2;
    var b = ellipse.size.height / 2;
    if (ellipse.size.height > ellipse.size.width) {
      theta += math.pi / 2;
      a = ellipse.size.height / 2;
      b = ellipse.size.width / 2;
    }
    final axisCos = math.cos(theta);
    final axisSin = math.sin(theta);
    final (cx, cy) = spotCenter;
    final r = radiusCm;
    final cardinals = [
      ((0.0, -1.0), (cx, cy - r)),
      ((1.0, 0.0), (cx + r, cy)),
      ((0.0, 1.0), (cx, cy + r)),
      ((-1.0, 0.0), (cx - r, cy)),
    ];
    final pairs = <HomographyPointPair>[];
    for (final (sheetDirection, sheetPoint) in cardinals) {
      // The photo direction this sheet direction maps to under
      // the hypothesis (a rotation — a camera cannot mirror).
      final dx =
          hypothesis.cos * sheetDirection.$1 -
          hypothesis.sin * sheetDirection.$2;
      final dy =
          hypothesis.sin * sheetDirection.$1 +
          hypothesis.cos * sheetDirection.$2;
      // The support point: the rim point furthest along (dx, dy).
      // Maximize dx·x + dy·y over the ellipse parametrization
      // x = a·axisCos·cosφ − b·axisSin·sinφ,
      // y = a·axisSin·cosφ + b·axisCos·sinφ — a sinusoid in φ.
      final amplitudeA = dx * a * axisCos + dy * a * axisSin;
      final amplitudeB = -dx * b * axisSin + dy * b * axisCos;
      final norm = math.sqrt(amplitudeA * amplitudeA + amplitudeB * amplitudeB);
      if (norm < 1e-9) continue;
      final cosPhi = amplitudeA / norm;
      final sinPhi = amplitudeB / norm;
      pairs.add(
        HomographyPointPair(
          photoX: center.x + a * axisCos * cosPhi - b * axisSin * sinPhi,
          photoY: center.y + a * axisSin * cosPhi + b * axisCos * sinPhi,
          faceX: sheetPoint.$1,
          faceY: sheetPoint.$2,
        ),
      );
    }
    return pairs;
  }

  /// The template transform mapping a spot's unit circle to its
  /// printed circle in sheet centimeters.
  Homography _spotFromUnit(TargetFace face, int spot) {
    final centers = face.sheetSpotCentersCm;
    final r = face.radiusCm;
    final (cx, cy) = centers[spot];
    return Homography.fromPointPairs([
      HomographyPointPair(photoX: 0, photoY: -1, faceX: cx, faceY: cy - r),
      HomographyPointPair(photoX: 1, photoY: 0, faceX: cx + r, faceY: cy),
      HomographyPointPair(photoX: 0, photoY: 1, faceX: cx, faceY: cy + r),
      HomographyPointPair(photoX: -1, photoY: 0, faceX: cx - r, faceY: cy),
    ]);
  }
}

/// A similarity transform (template cm → photo px) derived from two
/// point correspondences — rotation + uniform scale + translation,
/// no perspective. Layout hypotheses only; the merge and the final
/// homographies are perspective.
class _Similarity {
  const _Similarity(this.cos, this.sin, this.scale, this.tx, this.ty);

  final double cos;
  final double sin;
  final double scale;
  final double tx;
  final double ty;

  (double, double) apply(double x, double y) =>
      (scale * (cos * x - sin * y) + tx, scale * (sin * x + cos * y) + ty);

  /// The rotation's magnitude in radians, for the upright
  /// preference among symmetric-equivalent assignments.
  double get rotationAngle => math.atan2(sin, cos).abs();
}
