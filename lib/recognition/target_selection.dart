/// #63's target selection: which candidate in a multi-target frame
/// is the face the user selected.
///
/// The chain's rim-contour stage locks the largest closed contour —
/// correct on single-target photos (the rim encloses every other
/// ring), confidently wrong on multi-target ones: a big spot beats
/// a smaller single, a close sheet beats a far single. This scorer
/// aims the chain before it locks: it takes the same candidate pool
/// the contour stage enumerates, scores each candidate's implied
/// calibration with #62's zone-layout measurement (type
/// consistency), and ranks the survivors lexicographically —
/// type-consistency eliminates, then the frame-center prior, then
/// prominence. Two human-legible ranking terms, no tuned weights.
///
/// The result is advisory: the selection constrains the chain,
/// never excludes it. An empty pool, an all-mismatch pool, or an
/// unresolved ambiguity relaxes to today's largest-contour
/// behavior, so the seam is never worse than frame-wide.
///
/// The candidate+score interface is where task B's learned detector
/// drops in later: selection becomes instance picking over its
/// detections instead of contour ellipses. This selector is built
/// to be replaced, not bypassed.
///
/// Pure data out (no `cv` types): the result crosses the
/// recognition isolate's port inside [AutoCalibrationResult].
library;

import 'dart:math' as math;

import 'package:image/image.dart' as img;

import '../domain/target_face.dart';
import '../photos/homography.dart';
import '../photos/rectify.dart';
import 'engine.dart' show recognitionResolution;
import 'layout_check.dart'
    show LayoutVerdict, checkLayout, layoutCheckStepsAside;
import 'ring_homography.dart'
    show RimCandidate, homographyFromEllipse, rimCandidates;

/// One scored candidate in the selection's pool: where it is, how
/// big, which enumerator produced it, and what #62's measurement
/// said about the face it would calibrate to.
class SelectionCandidate {
  const SelectionCandidate({
    required this.x,
    required this.y,
    required this.radius,
    required this.poolIndex,
    required this.source,
    required this.typeVerdict,
    required this.typeScore,
    required this.unclassifiableShare,
    required this.measured,
    this.homography,
  });

  /// Candidate center, photo pixels.
  final double x;

  /// Candidate center, photo pixels.
  final double y;

  /// Candidate radius estimate (the ellipse's mean semi-axis),
  /// photo pixels.
  final double radius;

  /// The candidate's index into the enumerator's raw pool — the
  /// ambiguity question's answer aims the chain through it.
  /// Recognition-internal; the record's translation omits it.
  final int poolIndex;

  /// Which enumerator produced it — `'rimContour'` today; task B's
  /// learned detector drops in as its own source.
  final String source;

  /// The measurement's verdict on this candidate's implied
  /// calibration. Mismatch means eliminated.
  final LayoutVerdict typeVerdict;

  /// The verdict as a number for telemetry: 1.0 pass, 0.5
  /// can't-verify, 0.0 mismatch.
  final double typeScore;

  /// The check's unclassifiable share (the field-dimness proxy).
  final double unclassifiableShare;

  /// The consensus boundary reading, face-radius positions.
  final Map<String, double> measured;

  /// The implied photo → face calibration, when the enumerator
  /// provides one (contour ellipses do).
  final Homography? homography;
}

/// The selection's outcome: the scored pool, the winner, and the
/// two honest failure modes.
class SelectionResult {
  const SelectionResult({
    required this.candidates,
    required this.winner,
    required this.winnerPoolIndex,
    required this.margin,
    required this.ambiguous,
    required this.relaxed,
  });

  /// The scored pool, enumerator order (largest area first for
  /// contour candidates), capped at the scored head — see
  /// [selectTarget]'s `maxScored`.
  final List<SelectionCandidate> candidates;

  /// Index into [candidates] of the selected target, or -1 when
  /// [relaxed].
  final int winner;

  /// The winner's index into the enumerator's raw pool — the seam's
  /// handle into the shared candidate list ([selectTarget] scores
  /// one candidate per target region, so this differs from
  /// [winner]). -1 when [relaxed].
  final int winnerPoolIndex;

  /// The winner's typeScore minus the runner-up's — the confidence
  /// telemetry. Same-tier pairs read 0: the type did not separate
  /// them (see [ambiguous]).
  final double margin;

  /// The top two survivors share a type tier and sit close in the
  /// frame: the one-tap question should fire — #63's exception
  /// path. Clear photos never ask.
  final bool ambiguous;

  /// No candidate survived scoring: the chain must run frame-wide —
  /// exactly today's behavior, so the seam is never worse.
  final bool relaxed;
}

/// How many target regions get scored. A target beaten by eight
/// larger regions is not findable by this chain anyway (the contour
/// stage locks within the same head), and the bound keeps busy
/// photos cheap: each scored region is one rectification plus one
/// layout check.
const int defaultMaxScored = 8;

/// Scores [pool] (or enumerates it from [photo]) and picks the
/// target for [face].
///
/// One candidate per target region: the pool walks largest-first
/// and suppresses a candidate whose center sits inside a kept
/// candidate's inner half — a target's own inner rings share its
/// center, so the rim (the region's largest contour) speaks for it
/// and the rings never crowd a smaller true target out of the
/// scored head. Distinct targets — sheet spots, neighbouring
/// faces — sit far outside each other's suppression radius.
///
/// The ranking is lexicographic with no tuned weights: mismatch
/// eliminates; pass outranks can't-verify (a passing candidate is
/// type-correct by construction — a spot's layout cannot match the
/// 10-zone table); within a tier the frame-center prior ranks
/// (closer to the photo's center wins — the capture reticle will
/// make it true by construction), with prominence (radius) as the
/// tiebreak. Faces the layout check steps aside for (non-metric
/// color families) score every candidate can't-verify: the prior
/// alone aims, which is the design — type scoring is the
/// single-vs-spot fix, the prior handles the rest.
SelectionResult selectTarget(
  img.Image photo,
  TargetFace face, {
  List<RimCandidate>? pool,
  int maxScored = defaultMaxScored,
  double ambiguityRadius = 0.10,
}) {
  final candidates = pool ?? rimCandidates(photo);
  final metric = !layoutCheckStepsAside(face);
  final resolution = recognitionResolution(face);

  final kept = <int>[];
  outer:
  for (var i = 0; i < candidates.length && kept.length < maxScored; i++) {
    final center = candidates[i].ellipse.center;
    for (final k in kept) {
      final keptCenter = candidates[k].ellipse.center;
      final dx = center.x - keptCenter.x;
      final dy = center.y - keptCenter.y;
      if (math.sqrt(dx * dx + dy * dy) < 0.5 * candidates[k].meanRadius) {
        continue outer;
      }
    }
    kept.add(i);
  }

  final scored = <SelectionCandidate>[];
  for (final i in kept) {
    final candidate = candidates[i];
    final homography = homographyFromEllipse(candidate.ellipse);
    final layout = metric
        ? checkLayout(
            rectifyToFace(photo, homography, resolution: resolution),
            face,
          )
        : null;
    final verdict = layout?.verdict ?? LayoutVerdict.cantVerify;
    scored.add(
      SelectionCandidate(
        x: candidate.ellipse.center.x,
        y: candidate.ellipse.center.y,
        radius: candidate.meanRadius,
        poolIndex: i,
        source: 'rimContour',
        typeVerdict: verdict,
        typeScore: switch (verdict) {
          LayoutVerdict.pass => 1.0,
          LayoutVerdict.cantVerify => 0.5,
          LayoutVerdict.mismatch => 0.0,
        },
        unclassifiableShare: layout?.unclassifiableShare ?? 0,
        measured: layout == null ? const {} : Map.of(layout.measured),
        homography: homography,
      ),
    );
  }

  // Lexicographic: type tier, then the center prior, then
  // prominence. Mismatch never survives.
  final centerDistance = _centerDistanceFn(photo);
  final survivors =
      [
        for (final candidate in scored)
          if (candidate.typeVerdict != LayoutVerdict.mismatch) candidate,
      ]..sort((a, b) {
        final tier = b.typeScore.compareTo(a.typeScore);
        if (tier != 0) return tier;
        final prior = centerDistance(a).compareTo(centerDistance(b));
        if (prior != 0) return prior;
        return b.radius.compareTo(a.radius);
      });

  if (survivors.isEmpty) {
    return SelectionResult(
      candidates: scored,
      winner: -1,
      winnerPoolIndex: -1,
      margin: 0,
      ambiguous: false,
      relaxed: true,
    );
  }
  final winner = scored.indexOf(survivors.first);
  final runnerUp = survivors.length > 1 ? survivors[1] : null;
  final margin = runnerUp == null
      ? survivors.first.typeScore
      : survivors.first.typeScore - runnerUp.typeScore;
  final ambiguous =
      runnerUp != null &&
      runnerUp.typeScore == survivors.first.typeScore &&
      (centerDistance(runnerUp) - centerDistance(survivors.first)).abs() <
          ambiguityRadius;
  return SelectionResult(
    candidates: scored,
    winner: winner,
    winnerPoolIndex: kept[winner],
    margin: margin,
    ambiguous: ambiguous,
    relaxed: false,
  );
}

/// The candidate's distance from the photo's center as a fraction
/// of the half-diagonal — the frame-center prior's term.
double Function(SelectionCandidate) _centerDistanceFn(img.Image photo) {
  final cx = photo.width / 2;
  final cy = photo.height / 2;
  final halfDiagonal =
      math.sqrt(photo.width * photo.width + photo.height * photo.height) / 2;
  return (candidate) =>
      math.sqrt(
        (candidate.x - cx) * (candidate.x - cx) +
            (candidate.y - cy) * (candidate.y - cy),
      ) /
      halfDiagonal;
}

// ---- #102: the same scorer, pointed at sheet hypotheses ----------

/// The similarity (template centimeters → photo pixels) two rim
/// correspondences determine: rotation, scale, translation. Pure
/// math, shared with the sheet fit (sheet_calibration.dart), which
/// enumerates hypotheses under it and pairs cardinal support
/// points along its rotation.
class SheetSimilarity {
  const SheetSimilarity(this.cos, this.sin, this.scale, this.tx, this.ty);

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

/// One layout hypothesis over the rim pool: which rim candidate
/// (by index into the gated pool) matched which template spot,
/// under which [SheetSimilarity]. Enumerated by the sheet fit;
/// scored here as a unit.
class SheetHypothesis {
  const SheetHypothesis({
    required this.assignment,
    required this.similarity,
    required this.residual,
  });

  /// Template spot index → gated rim-candidate index.
  final Map<int, int> assignment;

  final SheetSimilarity similarity;

  /// The assignment's claiming residual, radii — the enumeration's
  /// own geometric goodness, kept for tiebreaks and telemetry.
  final double residual;

  int get assignedCount => assignment.length;
}

/// Scores the sheet fit's layout hypotheses (#102) and picks the
/// sheet the user is scoring — the multi-spot half of #63.
///
/// The composition is strict-min, decided up front: a hypothesis
/// scores as its WORST assigned rim's type verdict, and any
/// mismatched rim eliminates it. That is exactly the mixed-frame
/// discriminator — the true sheet's rims all pass the zone-layout
/// measurement, a pool-mixing hypothesis (two sheets, or a sheet
/// beside a single) fails at least one — and the strictness is
/// visible downstream: eliminated hypotheses carry typeScore 0.0
/// into the run record's selection telemetry, so the consented
/// corpus sees the rule at work. A softer composition (mean, or
/// tolerate-one) can replace it if field data shows good sheets
/// eliminated — the corpus will say.
///
/// Ranking mirrors [selectTarget]: type tier, then the frame-center
/// prior (the hypothesis's assigned-rim centroid), then prominence
/// (assigned count — a fuller sheet is more prominent — then
/// radius). The ambiguity question inherits #63's one-tap UI: two
/// same-tier hypotheses with close-enough centroids ask. Relax
/// (no survivor, or nothing to enumerate) is the caller's signal
/// to fall back to the unconstrained sheet fit — today's behavior.
SelectionResult selectSheetTarget(
  img.Image photo,
  TargetFace face, {
  required List<SheetHypothesis> hypotheses,
  required Map<int, RimCandidate> candidates,
  double ambiguityRadius = 0.10,
}) {
  final metric = !layoutCheckStepsAside(face);
  final resolution = recognitionResolution(face);

  // Pool hygiene, the sheet analog of [selectTarget]'s per-region
  // suppression: the enumeration admits several readings of the
  // SAME sheet — symmetric layouts assign the same rims to
  // permuted spots (the 180° column reading, the 120° triangle
  // one), and fragments read a subset of a full assignment's rims.
  // Same rims, same sheet: the best reading speaks for it. The
  // enumeration is count-descending, so the fullest reading of a
  // sheet always precedes its fragments — one pass, dropping any
  // hypothesis whose rim set a kept hypothesis already contains,
  // leaves one candidate per distinct sheet. Without this, every
  // single-sheet photo would ask the question (its own rotational
  // equivalents share a tier and a centroid).
  final distinct = <SheetHypothesis>[];
  final distinctIndex = <int>[];
  final keptRimSets = <Set<int>>[];
  for (var h = 0; h < hypotheses.length; h++) {
    final rims = hypotheses[h].assignment.values.toSet();
    var sameSheet = false;
    for (final kept in keptRimSets) {
      if (rims.every(kept.contains)) {
        sameSheet = true;
        break;
      }
    }
    if (sameSheet) continue;
    keptRimSets.add(rims);
    distinct.add(hypotheses[h]);
    distinctIndex.add(h);
  }

  // Per-rim verdicts, memoized: a rim's type measurement is
  // hypothesis-independent (rectify through its own ellipse, run
  // the zone-layout check) — the cost stays one rectification and
  // one check per distinct rim, exactly the single-spot profile.
  final verdicts = <int, LayoutVerdict>{};
  LayoutVerdict verdictFor(int candidateIndex) {
    return verdicts.putIfAbsent(candidateIndex, () {
      if (!metric) return LayoutVerdict.cantVerify;
      final candidate = candidates[candidateIndex];
      if (candidate == null) return LayoutVerdict.mismatch;
      final layout = checkLayout(
        rectifyToFace(
          photo,
          homographyFromEllipse(candidate.ellipse),
          resolution: resolution,
        ),
        face,
      );
      return layout.verdict;
    });
  }

  final scored = <SelectionCandidate>[];
  for (var d = 0; d < distinct.length; d++) {
    final hypothesis = distinct[d];
    var worst = LayoutVerdict.pass;
    var centroidX = 0.0;
    var centroidY = 0.0;
    var radiusSum = 0.0;
    for (final candidateIndex in hypothesis.assignment.values) {
      final verdict = verdictFor(candidateIndex);
      if (verdict == LayoutVerdict.mismatch ||
          worst == LayoutVerdict.mismatch) {
        worst = LayoutVerdict.mismatch;
      } else if (verdict == LayoutVerdict.cantVerify) {
        worst = LayoutVerdict.cantVerify;
      }
      final candidate = candidates[candidateIndex];
      centroidX += candidate?.ellipse.center.x ?? 0;
      centroidY += candidate?.ellipse.center.y ?? 0;
      radiusSum += candidate?.meanRadius ?? 0;
    }
    final count = hypothesis.assignedCount;
    scored.add(
      SelectionCandidate(
        x: centroidX / count,
        y: centroidY / count,
        radius: radiusSum / count,
        poolIndex: distinctIndex[d],
        source: 'sheetHypothesis',
        typeVerdict: worst,
        typeScore: switch (worst) {
          LayoutVerdict.pass => 1.0,
          LayoutVerdict.cantVerify => 0.5,
          LayoutVerdict.mismatch => 0.0,
        },
        unclassifiableShare: 0,
        measured: const {},
      ),
    );
  }

  final centerDistance = _centerDistanceFn(photo);
  final survivors =
      [
        for (final candidate in scored)
          if (candidate.typeVerdict != LayoutVerdict.mismatch) candidate,
      ]..sort((a, b) {
        final tier = b.typeScore.compareTo(a.typeScore);
        if (tier != 0) return tier;
        final prior = centerDistance(a).compareTo(centerDistance(b));
        if (prior != 0) return prior;
        final fullness = distinct[b.poolIndex].assignedCount.compareTo(
          distinct[a.poolIndex].assignedCount,
        );
        if (fullness != 0) return fullness;
        return b.radius.compareTo(a.radius);
      });

  if (survivors.isEmpty) {
    return SelectionResult(
      candidates: scored,
      winner: -1,
      winnerPoolIndex: -1,
      margin: 0,
      ambiguous: false,
      relaxed: true,
    );
  }
  final winner = scored.indexOf(survivors.first);
  final runnerUp = survivors.length > 1 ? survivors[1] : null;
  final margin = runnerUp == null
      ? survivors.first.typeScore
      : survivors.first.typeScore - runnerUp.typeScore;
  final ambiguous =
      runnerUp != null &&
      runnerUp.typeScore == survivors.first.typeScore &&
      (centerDistance(runnerUp) - centerDistance(survivors.first)).abs() <
          ambiguityRadius;
  return SelectionResult(
    candidates: scored,
    winner: winner,
    winnerPoolIndex: survivors.first.poolIndex,
    margin: margin,
    ambiguous: ambiguous,
    relaxed: false,
  );
}
