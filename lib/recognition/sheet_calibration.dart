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
/// 3. the matched rims' cardinal support points (paired along the
///    winning hypothesis's rotation) merge into one least-squares
///    sheet homography — a rim whose extremes the fit misses beyond
///    [consensusDropRadii] drops and the merge redoes;
/// 4. per-spot homographies from the merged transform — the direct
///    evidence of every agreeing rim, unlike a single spot's
///    zero-redundancy fit;
/// 5. the refinement cascade: each seen spot's rim is re-measured by
///    windowed ink-anchored rays seeded with the sheet fit (the
///    coarse→refined pass the design decided for paper bow and
///    keystone), refined spots get local homographies and
///    [SpotProvenance.seenRefined], and the sheet transform re-merges
///    over the measured pairs. A dim spot whose rays find no ink
///    keeps the sheet-fit prediction.
///
/// Requires the OpenCV native library; the chain falls back to
/// manual calibration when [estimate] reports a rejection.
library;

import 'dart:math' as math;

import 'package:image/image.dart' as img;
import 'package:opencv_dart/opencv_dart.dart' as cv;

import '../domain/target_face.dart';
import '../photos/homography.dart';
import 'ring_fit.dart';
import 'ring_homography.dart';
import 'target_selection.dart';
import 'wa_ink.dart';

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
    this.selection,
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

  /// #102's sheet selection, when it ran: the scored hypotheses,
  /// the winner (or the ambiguity that paused the flow), riding the
  /// same telemetry shape the single-spot chain records — pure
  /// data, it crosses the isolate port into the run record's
  /// `selection` field, so the consented corpus sees the strict-min
  /// rule at work (eliminated hypotheses carry typeScore 0.0).
  final SelectionResult? selection;

  bool get accepted => sheetHomography != null && spots.isNotEmpty;
}

class SheetCalibrationEstimator {
  const SheetCalibrationEstimator({
    this.maxAxisRatio = 2.0,
    this.minRimFraction = 8.0,
    this.centerToleranceRadii = 0.35,
    this.radiusTolerance = 0.2,
    this.consensusDropRadii = 0.35,
    this.refineWindowLow = 0.7,
    this.refineWindowHigh = 1.25,
    this.refineDirections = 8,
    this.minRefinedDirections = 6,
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
  /// 2026-12-18 photos measured ~18% apex/base radius spread), so
  /// the band cannot be tight; 0.2 sits just under the ink-blob
  /// measurement's center contraction (~13-20% of a radius on
  /// asymmetric classification, which shrinks the pair-implied
  /// scale) — the follow-up that ports the zone-profile ray
  /// machinery per blob (#24 follow-up) exists to remove that
  /// contraction. The contour-era inner-ring masquerade cannot
  /// occur under blob seeding: a spot's zones form ONE connected
  /// ink disk, so no inner ring ever exists as a candidate.
  final double radiusTolerance;

  /// A rim drops from the consensus when its sample-point images
  /// deviate from the per-point median by more than this many of
  /// its own radii on average.
  final double consensusDropRadii;

  /// The refinement cascade's ray window, as a fraction of the
  /// sheet-fit-predicted rim radius: rays search for the ink's
  /// outer edge only inside
  /// [refineWindowLow, refineWindowHigh] × the prediction — the
  /// constrained neighborhood the design decided on. The high side
  /// stays below the gap to a neighboring spot's ink (spots sit
  /// 2.1 radii apart, so a neighbor's ink begins 1.1 radii out and
  /// each ray stops at ITS spot's first ink-to-paper transition).
  final double refineWindowLow;

  /// See [refineWindowLow].
  final double refineWindowHigh;

  /// How many directions the refinement walks per spot.
  final int refineDirections;

  /// A spot refines only when at least this many of its rays found
  /// a confirmed ink boundary — fewer means the rim is dim or
  /// mostly occluded, and the spot keeps the sheet-fit prediction.
  final int minRefinedDirections;

  /// Fits [face]'s printed layout to the photo's rims. Fails loudly
  /// (rejection set, no homographies) when fewer than two rims agree
  /// with the layout — the caller falls back to manual calibration,
  /// never to a garbage transform.
  SheetEstimateResult estimate(
    img.Image photo,
    TargetFace face, {
    int? pickHypothesis,
  }) {
    if (face.spotCount < 2) {
      throw ArgumentError('sheet calibration is for multi-spot faces');
    }

    final template = face.sheetSpotCentersCm;
    final radiusCm = face.radiusCm;
    final width = photo.width;
    final height = photo.height;

    // -- 1. Plausible rim candidates (original indices kept). ------
    // Ink blobs, not contour ellipses: on exactly the soft indoor
    // photos where 3-spot sheets live, the rim edge is too blurred
    // for Canny to close (the 2026-12-18 round measured photo 2's
    // rims never forming contours at any threshold), while the
    // ink classification reads them cleanly — the same split the
    // zone-profile estimator (#21) is built on.
    final all = inkBlobCandidates(photo);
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

    // -- 2. Layout hypotheses, enumerated best-first. ---------------
    final hypotheses = _enumerateHypotheses(gated, template, radiusCm);
    if (hypotheses.isEmpty) {
      return _rejected(
        candidateCount: all.length,
        dropped: dropped,
        reason:
            'no pair of rims agrees with the printed layout '
            '(${gated.length} candidates) — wrong face for the photo?',
      );
    }

    // -- 2b. #102: the selection scores the hypotheses as units
    // (strict-min over their assigned rims' type verdicts) and picks
    // the sheet — the same scorer #63 aimed singles with. The
    // question's answer arrives as [pickHypothesis]: calibrate
    // exactly that one, no re-scoring — the enumeration is
    // deterministic, the pick indexes it, mirroring the single-spot
    // seam's pickPoolIndex contract.
    SelectionResult? selection;
    SheetHypothesis chosen;
    if (pickHypothesis != null) {
      if (pickHypothesis < 0 || pickHypothesis >= hypotheses.length) {
        return _rejected(
          candidateCount: all.length,
          dropped: dropped,
          reason:
              'the picked hypothesis ($pickHypothesis) is out of range '
              '(${hypotheses.length} enumerated) — the photo changed?',
        );
      }
      chosen = hypotheses[pickHypothesis];
    } else {
      selection = selectSheetTarget(
        photo,
        face,
        hypotheses: hypotheses,
        candidates: gated,
      );
      if (selection.ambiguous) {
        // The one-tap question pauses the flow: nothing accepted,
        // the selection is what the caller (and the record) keep —
        // exactly the single-spot seam's exception path.
        return SheetEstimateResult(
          sheetHomography: null,
          spots: const [],
          matchedCandidateIndices: const [],
          candidateCount: all.length,
          droppedCandidates: dropped,
          rejection: 'two sheets compete for the frame — which one?',
          selection: selection,
        );
      }
      // Relax (no survivor) falls back to the enumeration's head —
      // today's behavior exactly, so the seam is never worse.
      chosen = selection.relaxed || selection.winnerPoolIndex < 0
          ? hypotheses.first
          : hypotheses[selection.winnerPoolIndex];
    }

    // -- 3. Per-rim photo → sheet transforms, consensus merge. -----
    final merged = _consensusMerge(
      face: face,
      assignment: chosen.assignment,
      hypothesis: chosen.similarity,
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
            chosen.assignment[spot] ?? -1,
        ],
        candidateCount: all.length,
        droppedCandidates: dropped,
        rejection:
            'the matched rims disagree with the layout beyond '
            '${consensusDropRadii.toStringAsFixed(2)} radii — '
            'not a ${face.name} sheet?',
        selection: selection,
      );
    }
    final (unrefinedSheet, kept) = merged;

    // -- 4. The refinement cascade. --------------------------------
    // Each seen spot's rim is re-measured by windowed ink rays
    // seeded with the sheet fit; refined spots get local
    // photo → sheet fits (paper bow and keystone land here), the
    // sheet transform re-merges over the measured pairs, and spots
    // whose rays found nothing keep the predictions.
    final refined = _refineSeenSpots(
      photo,
      face,
      kept,
      gated,
      unrefinedSheet,
      chosen.similarity,
    );
    final sheetFromPhoto = refined.reMergedSheet ?? unrefinedSheet;

    // -- 5. Per-spot homographies. ---------------------------------
    // A rim dropped by the merge demotes its spot to derived — the
    // layout places it, not the rejected measurement. A refined
    // spot uses its local fit; everything else the merged sheet
    // transform.
    final spots = <SpotCalibration>[];
    final matched = <int>[];
    for (var spot = 0; spot < template.length; spot++) {
      final spotFromUnit = spotFromUnitCircle(face, spot);
      final candidateIndex = kept[spot];
      final localFit = refined.localFits[spot];
      spots.add(
        SpotCalibration(
          homography: localFit != null
              ? spotFromUnit.inverse.compose(localFit)
              : spotFromUnit.inverse.compose(sheetFromPhoto),
          provenance: localFit != null
              ? SpotProvenance.seenRefined
              : (candidateIndex == null
                    ? SpotProvenance.derived
                    : SpotProvenance.seen),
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
      selection: selection,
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

  /// How many layout hypotheses the enumeration keeps for the
  /// selection to score (#102) — mirrors the single-spot selection's
  /// `defaultMaxScored`: a sheet beaten by eight better hypotheses
  /// is not the sheet being scored, and the bound keeps busy photos
  /// cheap.
  static const int maxHypotheses = 8;

  /// Every layout hypothesis the rim pool admits, best first: each
  /// is an assignment of candidate indices (into [gated]'s values)
  /// to template spots under a pair-derived similarity. The
  /// selection (#102) scores these as units; the merge consumes the
  /// chosen one. Empty when no hypothesis assigns at least two
  /// spots within tolerance.
  List<SheetHypothesis> _enumerateHypotheses(
    Map<int, RimCandidate> gated,
    List<(double, double)> template,
    double radiusCm,
  ) {
    final indices = gated.keys.toList();
    // (count, rotation, residual, seed ii, seed jj, seed a, seed b,
    //  hypothesis) — the seeds ride along because Dart's sort is not
    // stable and the question's pick must index a re-enumeration
    // identically: the seed order is the final, total tiebreak.
    final outcomes =
        <(int, double, double, int, int, int, int, SheetHypothesis)>[];
    // Scored lexicographically: most spots assigned, then the
    // smallest rotation, then residual. Rotation outranks residual
    // because symmetric layouts (a column of identical circles, a
    // triangle of them) admit several geometrically equivalent
    // assignments whose residuals differ only by keystone noise —
    // residual-first lets a rotated equivalence win by a
    // microsecond of fit (measured: the 120° reading of the
    // perspective synthetic beat the true one that way). A camera
    // cannot mirror, so the least-rotated reading is the upright
    // one; beyond ±90° of upright the spot indices permute, and
    // the per-session anchoring that would pin them across photos
    // is the documented follow-up.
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
            outcomes.add((
              outcome.$1,
              hypothesis.rotationAngle,
              outcome.$2,
              ii,
              jj,
              a,
              b,
              SheetHypothesis(
                assignment: outcome.$3,
                similarity: hypothesis,
                residual: outcome.$2,
              ),
            ));
          }
        }
      }
    }
    outcomes.sort((x, y) {
      final count = y.$1.compareTo(x.$1);
      if (count != 0) return count;
      final rotation = x.$2.compareTo(y.$2);
      if (rotation != 0) return rotation;
      final residual = x.$3.compareTo(y.$3);
      if (residual != 0) return residual;
      final ii = x.$4.compareTo(y.$4);
      if (ii != 0) return ii;
      final jj = x.$5.compareTo(y.$5);
      if (jj != 0) return jj;
      final a = x.$6.compareTo(y.$6);
      if (a != 0) return a;
      return x.$7.compareTo(y.$7);
    });
    return [for (final outcome in outcomes.take(maxHypotheses)) outcome.$8];
  }

  /// The similarity (template cm → photo px) two correspondences
  /// determine, or null when the template pair is degenerate.
  SheetSimilarity? _similarityFromPair(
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
    return SheetSimilarity(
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
    SheetSimilarity hypothesis,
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
    required SheetSimilarity hypothesis,
    required Map<int, RimCandidate> gated,
    required List<int> dropped,
  }) {
    final radiusCm = face.radiusCm;
    final kept = Map.of(assignment);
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
    SheetSimilarity hypothesis,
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

  // -- The refinement cascade ------------------------------------------------

  /// Re-measures each seen spot's rim with windowed ink-anchored
  /// rays seeded by the sheet fit ([_inkRayPairs]): refined spots
  /// get local photo → sheet fits from their own measured pairs,
  /// and the sheet transform re-merges over every measured pair
  /// (unrefined seen spots keep contributing their cardinal pairs,
  /// so their evidence is not lost). Returns the local fits and the
  /// re-merged sheet transform — null when no spot refined, leaving
  /// the caller on the unrefined merge.
  ({Map<int, Homography> localFits, Homography? reMergedSheet})
  _refineSeenSpots(
    img.Image photo,
    TargetFace face,
    Map<int, int> kept,
    Map<int, RimCandidate> gated,
    Homography sheetFromPhoto,
    SheetSimilarity hypothesis,
  ) {
    final radiusCm = face.radiusCm;
    final localFits = <int, Homography>{};
    final reMergePairs = <HomographyPointPair>[];
    for (final entry in kept.entries) {
      final spot = entry.key;
      final (cx, cy) = face.sheetSpotCentersCm[spot];
      // The prediction: the spot's center in photo pixels and the
      // local rim radius, both from the sheet fit.
      final (centerX, centerY) = sheetFromPhoto.inverse.apply(cx, cy);
      final (edgeX, edgeY) = sheetFromPhoto.inverse.apply(cx + radiusCm, cy);
      final seed = math.sqrt(
        (edgeX - centerX) * (edgeX - centerX) +
            (edgeY - centerY) * (edgeY - centerY),
      );
      var pairs = _inkRayPairs(
        photo,
        centerX,
        centerY,
        seed,
        cx,
        cy,
        radiusCm,
        hypothesis,
      );
      if (pairs == null && seed >= 4) {
        // One more chance at the ellipse's own scale — the sheet
        // fit can misplace the center enough on a bowed sheet that
        // the seeded rays miss; the rim candidate's measurement is
        // independent of the sheet fit.
        final candidate = gated[entry.value]!;
        final ellipseCenter = candidate.ellipse.center;
        pairs = _inkRayPairs(
          photo,
          ellipseCenter.x,
          ellipseCenter.y,
          candidate.meanRadius,
          cx,
          cy,
          radiusCm,
          hypothesis,
        );
      }
      if (pairs == null) {
        // Dim or occluded rim: keep the sheet fit's prediction and
        // its cardinal-pair evidence in the re-merge.
        reMergePairs.addAll(
          _cardinalPairs(gated[entry.value]!, (cx, cy), radiusCm, hypothesis),
        );
        continue;
      }
      try {
        localFits[spot] = Homography.fromPointPairsLeastSquares(pairs);
        reMergePairs.addAll(pairs);
      } on ArgumentError {
        // Degenerate measured geometry — keep the prediction.
        reMergePairs.addAll(
          _cardinalPairs(gated[entry.value]!, (cx, cy), radiusCm, hypothesis),
        );
      }
    }
    if (localFits.isEmpty) {
      return (localFits: localFits, reMergedSheet: null);
    }
    try {
      return (
        localFits: localFits,
        reMergedSheet: Homography.fromPointPairsLeastSquares(reMergePairs),
      );
    } on ArgumentError {
      return (localFits: localFits, reMergedSheet: null);
    }
  }

  /// Measures [refineDirections] rim points from ([centerX],
  /// [centerY]) and pairs each with the sheet point in the
  /// corresponding direction — the measured twin of
  /// [_cardinalPairs]' ellipse support points. Each direction's
  /// rim radius is where its wedge's ANGULAR INK SHARE collapses
  /// (the last radius with at least half the wedge inky): single
  /// rays stop at unclassified blotches inside a spot, but a
  /// patchy sector still holds 60-90% share inside the rim and
  /// ~0 outside — the same reason the 2026-12-18 round's radial
  /// profiles read these rims cleanly. Null when too few
  /// directions measured.
  List<HomographyPointPair>? _inkRayPairs(
    img.Image photo,
    double centerX,
    double centerY,
    double seedRadius,
    double spotX,
    double spotY,
    double radiusCm,
    SheetSimilarity hypothesis,
  ) {
    if (seedRadius < 4) return null; // too small to measure into
    final pairs = <HomographyPointPair>[];
    for (var i = 0; i < refineDirections; i++) {
      final sheetAngle = 2 * math.pi * i / refineDirections;
      final ux = math.cos(sheetAngle);
      final uy = math.sin(sheetAngle);
      // The photo direction this sheet direction maps to under the
      // winning hypothesis (a rotation — a camera cannot mirror).
      final dx = hypothesis.cos * ux - hypothesis.sin * uy;
      final dy = hypothesis.sin * ux + hypothesis.cos * uy;
      final photoAngle = math.atan2(dy, dx);
      var cliff = -1.0;
      for (
        var rho = seedRadius * refineWindowLow;
        rho <= seedRadius * refineWindowHigh;
        rho += 2
      ) {
        var inky = 0;
        const wedgeAngles = 9; // ±11.25° around the direction
        for (var w = 0; w < wedgeAngles; w++) {
          final wedge =
              photoAngle + (w - (wedgeAngles - 1) / 2) * 2 * math.pi / 64;
          final x = (centerX + rho * math.cos(wedge)).round();
          final y = (centerY + rho * math.sin(wedge)).round();
          if (x < 0 || y < 0 || x >= photo.width || y >= photo.height) {
            continue;
          }
          if (isColoredInk(photo, x, y)) inky++;
        }
        if (inky >= wedgeAngles / 2) cliff = rho;
      }
      if (cliff < 0) continue;
      pairs.add(
        HomographyPointPair(
          photoX: centerX + cliff * dx,
          photoY: centerY + cliff * dy,
          faceX: spotX + radiusCm * ux,
          faceY: spotY + radiusCm * uy,
        ),
      );
    }
    if (pairs.length < minRefinedDirections) return null;
    return pairs;
  }
}

/// Ink-blob rim candidates for the sheet fit: connected components
/// of classified WA ink ([isColoredInk]), each spot's colored disk
/// (or ring, on a washed-out face) forming one blob. The blob's
/// centroid seeds the center and its furthest ink pixel the rim
/// radius — wrapped as a circle-shaped [RimCandidate], so the
/// layout assignment and cardinal pairing treat it exactly like a
/// fitted rim (and the refinement cascade re-measures it with rays
/// regardless). Largest first.
///
/// This is the multi-spot twin of the zone-profile estimator's
/// color-first stance: contour ellipses need crisp rims, ink blobs
/// need only the colors — and on soft indoor photos the colors
/// survive when the edges do not.
List<RimCandidate> inkBlobCandidates(img.Image photo) {
  final width = photo.width;
  final height = photo.height;
  // Blob labeling at a working resolution: the blobs span tens of
  // pixels at full resolution already, and the walk is pure Dart.
  final scale = math.min(1.0, 768 / math.max(width, height));
  final workWidth = math.max(1, (width * scale).round());
  final workHeight = math.max(1, (height * scale).round());
  final ink = List<bool>.filled(workWidth * workHeight, false);
  for (var y = 0; y < workHeight; y++) {
    final photoY = (y / scale).round();
    for (var x = 0; x < workWidth; x++) {
      ink[y * workWidth + x] = isColoredInk(
        photo,
        (x / scale).round().clamp(0, width - 1),
        photoY.clamp(0, height - 1),
      );
    }
  }

  // Flood-fill components, collecting centroid and outer radius.
  // Pixels carry their blob's id: blobs' bounding boxes overlap
  // (the spots of a triangle do), so a shared visited flag would
  // let one blob's radius walk count a neighbor's pixels.
  final labels = List<int>.filled(workWidth * workHeight, -1);
  final stack = <int>[];
  final blobs = <({double x, double y, double radius, int pixels})>[];
  var blobId = 0;
  for (var start = 0; start < ink.length; start++) {
    if (labels[start] >= 0 || !ink[start]) continue;
    final id = blobId++;
    var count = 0;
    var sumX = 0.0;
    var sumY = 0.0;
    var minX = workWidth, maxX = 0, minY = workHeight, maxY = 0;
    labels[start] = id;
    stack.add(start);
    while (stack.isNotEmpty) {
      final i = stack.removeLast();
      final x = i % workWidth;
      final y = i ~/ workWidth;
      count++;
      sumX += x;
      sumY += y;
      if (x < minX) minX = x;
      if (x > maxX) maxX = x;
      if (y < minY) minY = y;
      if (y > maxY) maxY = y;
      void push(int neighbor) {
        if (neighbor >= 0 &&
            neighbor < ink.length &&
            labels[neighbor] < 0 &&
            ink[neighbor]) {
          labels[neighbor] = id;
          stack.add(neighbor);
        }
      }

      if (x > 0) push(i - 1);
      if (x < workWidth - 1) push(i + 1);
      if (y > 0) push(i - workWidth);
      if (y < workHeight - 1) push(i + workWidth);
    }
    final centerX = sumX / count;
    final centerY = sumY / count;
    if (maxX <= minX || maxY <= minY) continue; // Degenerate speck.
    // The seed radius from the blob's radial histogram: the
    // densest shell. A disk's pixel count per radius grows
    // linearly to the rim and collapses past it, so the
    // maximum-count bin sits just inside the rim — robust to
    // missing sectors, unlike a distance percentile.
    final maxDistance = math.sqrt(
      (maxX - minX) * (maxX - minX) + (maxY - minY) * (maxY - minY),
    );
    const bins = 64;
    final histogram = List<int>.filled(bins + 1, 0);
    for (var y = minY; y <= maxY; y++) {
      for (var x = minX; x <= maxX; x++) {
        final i = y * workWidth + x;
        if (labels[i] != id) continue;
        final dx = x - centerX;
        final dy = y - centerY;
        final bin = (math.sqrt(dx * dx + dy * dy) * bins / maxDistance)
            .floor()
            .clamp(0, bins);
        histogram[bin]++;
      }
    }
    var maxBin = 0;
    for (var bin = 1; bin <= bins; bin++) {
      if (histogram[bin] > histogram[maxBin]) maxBin = bin;
    }
    final seedRadius = (maxBin + 0.5) * maxDistance / bins;

    // The blob's centroid is biased wherever shading drops a
    // sector of the ink (the 2026-12-18 photos classify 60-90% of
    // a real spot's ink — centroids read 25-50% of a radius off),
    // and single rays stop at unclassified blotches INSIDE a spot.
    // What reads the rim through patchiness is the ANGULAR SHARE:
    // per radius, the fraction of a direction's wedge that is
    // inky — 60-90% inside the rim, ~0 outside, patches and all
    // (the technique behind the 2026-12-18 round's radial
    // profiles). Per direction, the share's cliff gives that
    // direction's rim radius; the harmonic ring fit (#21's
    // machinery, built for partial arcs) turns the cliff radii
    // into the center and radius the layout assignment needs.
    //
    // The measurement iterates: cliffs taken from a biased center
    // contract the fitted ring inward (the wedges facing the
    // unclassified sector read short), so each round re-measures
    // from the previous fit — the contraction shrinks
    // geometrically.
    var ringCenterX = centerX;
    var ringCenterY = centerY;
    var ringRadius = seedRadius;
    for (var iteration = 0; iteration < 3; iteration++) {
      final points = <RingPoint>[];
      const directions = 16;
      const wedgeAngles = 9; // ±11.25° around each direction
      // Windows always track the HISTOGRAM seed, never the
      // previous fit: one bad fit would otherwise move the next
      // window off the rim and the iteration diverges (measured:
      // a 155-px rim fit at 107 px steered round two off the
      // edge entirely).
      final windowLow = iteration == 0 ? 0.3 : 0.55;
      final windowHigh = iteration == 0 ? 1.4 : 1.3;
      final windowRadius = seedRadius;
      for (var d = 0; d < directions; d++) {
        final angle = 2 * math.pi * d / directions;
        final dx = math.cos(angle);
        final dy = math.sin(angle);
        var cliff = -1.0;
        for (
          var rho = windowLow * windowRadius;
          rho <= windowHigh * windowRadius;
          rho += 2
        ) {
          var inky = 0;
          for (var w = 0; w < wedgeAngles; w++) {
            final wedge =
                angle + (w - (wedgeAngles - 1) / 2) * 2 * math.pi / 64;
            final x = (ringCenterX + rho * math.cos(wedge)).round();
            final y = (ringCenterY + rho * math.sin(wedge)).round();
            if (x < 0 || y < 0 || x >= workWidth || y >= workHeight) {
              continue;
            }
            if (ink[y * workWidth + x]) inky++;
          }
          if (inky >= wedgeAngles / 2) cliff = rho;
        }
        if (cliff < 0) continue;
        points.add(RingPoint(cliff * dx, cliff * dy));
      }
      if (points.length < 6) break;
      var fit = fitRing(points);
      if (fit == null) break;
      var kept = points;
      for (var round = 0; round < 2 && fit != null; round++) {
        final (trimmed, _) = trimRing(fit, kept);
        if (trimmed.length < 6) break;
        kept = trimmed;
        fit = fitRing(kept);
      }
      if (fit == null) break;
      final nextCenterX = ringCenterX + fit.centerX;
      final nextCenterY = ringCenterY + fit.centerY;
      final nextRadius = (fit.semiMajor + fit.semiMinor) / 2;
      // Divergence guard: a fit outside the seed's neighborhood
      // is a bad round, not a better measurement.
      if (nextRadius < 0.7 * seedRadius || nextRadius > 1.3 * seedRadius) {
        break;
      }
      final moved = math.sqrt(
        (nextCenterX - ringCenterX) * (nextCenterX - ringCenterX) +
            (nextCenterY - ringCenterY) * (nextCenterY - ringCenterY),
      );
      ringCenterX = nextCenterX;
      ringCenterY = nextCenterY;
      ringRadius = nextRadius;
      if (moved < 1) break;
    }
    blobs.add((
      x: ringCenterX / scale,
      y: ringCenterY / scale,
      radius: ringRadius / scale,
      pixels: count,
    ));
  }

  // Wrap each blob as a circle candidate; the size floor matches
  // the estimator's rim gate (a blob that small cannot be a spot).
  final areaFloor = math.min(width, height) * math.min(width, height) / 100;
  final candidates = <RimCandidate>[];
  for (final blob in blobs) {
    final diameter = 2 * blob.radius;
    if (blob.pixels < areaFloor * scale * scale) continue;
    candidates.add(
      RimCandidate(
        ellipse: cv.RotatedRect(cv.Point2f(blob.x, blob.y), (
          diameter,
          diameter,
        ), 0),
        area: blob.pixels / (scale * scale),
      ),
    );
  }
  candidates.sort((a, b) => b.area.compareTo(a.area));
  return candidates;
}

/// The template transform mapping a spot's unit circle to its
/// printed circle in sheet centimeters — the bridge between
/// spot-local face space (what the engines and scoring consume) and
/// sheet space (what the layout fit produces). Public for the
/// photo-scoring flow's manual calibration and tap attribution.
Homography spotFromUnitCircle(TargetFace face, int spot) {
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
