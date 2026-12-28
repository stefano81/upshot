/// The calibration convergence contract (#184): one result type
/// that verification, arbitration and rectification consume, as a
/// superset of what each calibration path already produces — the
/// single-face chains, the arbitrated dual-proposer flow, the
/// multi-spot sheet fit, and manual taps. Behavior-preserving by
/// construction: these are wrappers over the existing results,
/// not replacements; nothing in the production flow reads them
/// yet (adoption is #186's flow work).
///
/// The contract's shape is docs/CALIBRATION_GEOMETRY.md §3.5–3.6:
/// evidence observed vs derived (the sheet fit's joint structure
/// survives unflattened — per-spot provenance, the sheet-level
/// transform, matched and dropped candidates), uncertainty as
/// three separate quantities (v1 fills none: no producer reports
/// covariance yet, and fit residuals stay where the verify/refine
/// loop already records them), and provenance + versions so a
/// stored result names what produced it and under which
/// conventions. A stored result reproduces the full decision —
/// observations → fit → verdicts → arbitration outcome — through
/// [toJson]/[fromJson].
library;

import '../photos/homography.dart';
import 'auto_calibration.dart';
import 'isolate_work.dart';
import 'sheet_calibration.dart';

/// The observation/coordinate conventions this result's points and
/// transforms follow. Bumped when a convention changes; a consumer
/// that does not understand the version must not reinterpret the
/// fields.
const String kCalibrationConventionVersion = 'rim-keypoints-v1';

/// The verification dimensions (#186): what a calibration is
/// judged on, each with its owner in today's code. The vocabulary
/// #180's false-accept categories report against — a wrong answer
/// is refused by a dimension, and the dimension names the fix.
///
/// The constraint sets stay separate by design, each in its own
/// module: face-level ring constraints (boundary_refine's uniform
/// scale), sheet-level layout constraints (the sheet fit's joint
/// hypotheses), per-spot local constraints (the sheet fit's
/// refinement cascade). Observed-vs-derived evidence is preserved
/// throughout — a derived spot is never independent evidence
/// (recognitionWork's requireLayoutPass gate: a spot placed by
/// geometry alone must earn a pass, a rim-seen or hand-tapped spot
/// tolerates can't-verify).
enum CalibrationDimension {
  /// The ring geometry lands where the face paints it — the layout
  /// check's boundary-displacement measurement (#62).
  geometry,

  /// The face is the color family the checks can measure — the
  /// layout check's step-aside, the appearance profile's
  /// metricColorFamily.
  faceType,

  /// The right physical target and the right spot — the selection
  /// (#63/#102) and the sheet fit's candidate-to-layout matching.
  spotIdentity,

  /// The spots index in the printed reading order — the sheet
  /// fit's layout hypotheses.
  ordering,

  /// The zone table the scoring rules imply — the expected
  /// boundaries derived from the face contracts' geometry.
  scoringLayout,
}

/// One point observation a producer emitted before any fit
/// (docs/CALIBRATION_GEOMETRY.md §3.5). V1 producers: manual taps
/// (unconstrained points); ring-anchored observations join as the
/// paths expose them (#183's integration).
class CalibrationObservation {
  const CalibrationObservation({
    required this.producer,
    required this.x,
    required this.y,
    this.ring,
    this.derived = false,
    this.varianceX,
    this.varianceY,
    this.tangentAxis,
  });

  /// Who emitted the point ('manualTaps', a stage name, …).
  final String producer;

  /// Photo pixels.
  final double x;
  final double y;

  /// The canonical radius of the ring the point lies on, in face
  /// units (1 = rim). Null: an unconstrained point (a tap).
  final double? ring;

  /// Whether the point was placed by geometry rather than measured
  /// (a layout-predicted spot). Derived observations can never
  /// become independent ground truth downstream.
  final bool derived;

  /// Diagonal localization covariance, photo pixels². Null:
  /// unreported (no producer measures one yet — the contract is
  /// 2×2-capable, the first implementation diagonal).
  final double? varianceX;
  final double? varianceY;

  /// The known conic tangent at a photo-frame extreme ('horizontal'
  /// for top/bottom, 'vertical' for left/right) — evidence, not
  /// decoration, when extremes are the observation.
  final String? tangentAxis;

  Map<String, Object?> toJson() => {
    'producer': producer,
    'x': x,
    'y': y,
    if (ring != null) 'ring': ring,
    if (derived) 'derived': true,
    if (varianceX != null) 'varianceX': varianceX,
    if (varianceY != null) 'varianceY': varianceY,
    if (tangentAxis != null) 'tangentAxis': tangentAxis,
  };

  factory CalibrationObservation.fromJson(Map<String, Object?> json) =>
      CalibrationObservation(
        producer: json['producer'] as String,
        x: (json['x'] as num).toDouble(),
        y: (json['y'] as num).toDouble(),
        ring: (json['ring'] as num?)?.toDouble(),
        derived: json['derived'] as bool? ?? false,
        varianceX: (json['varianceX'] as num?)?.toDouble(),
        varianceY: (json['varianceY'] as num?)?.toDouble(),
        tangentAxis: json['tangentAxis'] as String?,
      );
}

/// One spot's calibration inside a multi-spot result, with its
/// provenance — the sheet fit's per-spot evidence, unflattened.
class CalibrationSpotResult {
  const CalibrationSpotResult({
    required this.homography,
    required this.provenance,
    this.matchedCandidateIndex,
  });

  /// Photo pixels → this spot's face space (unit circle).
  final Homography homography;

  /// How the spot was obtained ('seen' | 'seenRefined' |
  /// 'derived'), the sheet fit's vocabulary.
  final String provenance;

  /// The rim-candidate index that matched this spot, -1 when
  /// derived, null when the path does not track candidates.
  final int? matchedCandidateIndex;

  Map<String, Object?> toJson() => {
    'homography': homography.matrix,
    'provenance': provenance,
    if (matchedCandidateIndex != null)
      'matchedCandidateIndex': matchedCandidateIndex,
  };

  factory CalibrationSpotResult.fromJson(Map<String, Object?> json) =>
      CalibrationSpotResult(
        homography: Homography.fromMatrix([
          for (final value in json['homography'] as List)
            (value as num).toDouble(),
        ]),
        provenance: json['provenance'] as String,
        matchedCandidateIndex: json['matchedCandidateIndex'] as int?,
      );
}

/// One candidate's trip through verification, as the arbitrated
/// flow recorded it — the decision record's verdict layer.
class CalibrationCandidateRecord {
  const CalibrationCandidateRecord({
    required this.producer,
    required this.accepted,
    this.verdict,
    this.refinementScaleError,
    this.failureReason,
    this.homography,
  });

  final String producer;

  /// The verify/refine gate's accept (any verdict but mismatch).
  final bool accepted;

  /// The post-refinement layout verdict ('pass' | 'cantVerify' |
  /// 'skipped' | 'mismatch'), null when no calibration existed.
  final String? verdict;

  /// |s − 1| of the refinement kept, 0 when none.
  final double? refinementScaleError;

  final String? failureReason;

  final Homography? homography;

  Map<String, Object?> toJson() => {
    'producer': producer,
    'accepted': accepted,
    if (verdict != null) 'verdict': verdict,
    if (refinementScaleError != null)
      'refinementScaleError': refinementScaleError,
    if (failureReason != null) 'failureReason': failureReason,
    if (homography != null) 'homography': homography!.matrix,
  };

  factory CalibrationCandidateRecord.fromJson(Map<String, Object?> json) =>
      CalibrationCandidateRecord(
        producer: json['producer'] as String,
        accepted: json['accepted'] as bool,
        verdict: json['verdict'] as String?,
        refinementScaleError: (json['refinementScaleError'] as num?)
            ?.toDouble(),
        failureReason: json['failureReason'] as String?,
        homography: json['homography'] == null
            ? null
            : Homography.fromMatrix([
                for (final value in json['homography'] as List)
                  (value as num).toDouble(),
              ]),
      );
}

/// The convergence contract: what every calibration path's outcome
/// becomes before verification, arbitration and rectification
/// consume it. A superset — single-face paths fill [transform] and
/// [producer]; the arbitrated flow fills [candidates] and
/// [winnerIndex]; the sheet fit fills the per-spot and sheet-level
/// evidence; manual taps fill [observations].
class CalibrationResult {
  const CalibrationResult({
    required this.producer,
    this.transform,
    this.observations = const [],
    this.spots = const [],
    this.sheetHomography,
    this.matchedCandidateIndices,
    this.droppedCandidates,
    this.candidateCount,
    this.candidates = const [],
    this.winnerIndex,
    this.failureReason,
    this.conventionVersion = kCalibrationConventionVersion,
    this.producerVersion,
  });

  /// Who produced the winning transform ('manualTaps', a chain
  /// stage, 'sheetFit', …).
  final String producer;

  /// The winning transform, photo pixels → face space (single-spot
  /// faces; null on failure).
  final Homography? transform;

  /// The point observations that fed the fit, when the path
  /// exposes them (manual taps today).
  final List<CalibrationObservation> observations;

  /// Per-spot calibrations with provenance (multi-spot faces) —
  /// the sheet fit's evidence, unflattened.
  final List<CalibrationSpotResult> spots;

  /// The sheet-level joint transform (photo → sheet centimeters),
  /// when a joint fit produced this result.
  final Homography? sheetHomography;

  /// Per spot: the matched rim-candidate index, -1 when derived.
  final List<int>? matchedCandidateIndices;

  /// Candidate indices the layout fit rejected.
  final List<int>? droppedCandidates;

  /// How many plausible rim candidates the extraction found.
  final int? candidateCount;

  /// The arbitrated flow's every verified candidate, and which
  /// won ([winnerIndex] into [candidates], null when none did).
  final List<CalibrationCandidateRecord> candidates;
  final int? winnerIndex;

  /// Why no calibration came out, when it did not.
  final String? failureReason;

  /// The conventions this result's points and transforms follow
  /// ([kCalibrationConventionVersion]); a consumer that does not
  /// recognize it must not reinterpret the fields.
  final String conventionVersion;

  /// The producing model's asset hash, when a learned producer
  /// made the transform. Null for classical and manual paths.
  final String? producerVersion;

  /// Manual taps: the four ring extremes (or sheet-spanning taps)
  /// as observations, with the transform they determined.
  factory CalibrationResult.fromTaps(
    List<(double, double)> taps,
    Homography transform,
  ) => CalibrationResult(
    producer: 'manualTaps',
    transform: transform,
    observations: [
      for (final (x, y) in taps)
        CalibrationObservation(
          producer: 'manualTaps',
          x: x,
          y: y,
          tangentAxis: switch (taps.indexOf((x, y))) {
            0 || 2 => 'horizontal',
            1 || 3 => 'vertical',
            _ => null,
          },
        ),
    ],
  );

  /// The single-face classical chain's outcome.
  factory CalibrationResult.fromAuto(AutoCalibrationResult result) =>
      CalibrationResult(
        producer: result.stage.name,
        transform: result.homography,
        failureReason: result.failureReason,
      );

  /// The arbitrated dual-proposer outcome: every verified
  /// candidate, the winner, and the composite failure detail.
  factory CalibrationResult.fromArbitrated(ArbitratedCalibrationResult r) {
    final winnerIndex = r.winner == null
        ? null
        : r.candidates.indexOf(r.winner!);
    return CalibrationResult(
      producer: r.winner?.stage.name ?? 'arbitration',
      transform: r.homography,
      candidates: [
        for (final candidate in r.candidates)
          CalibrationCandidateRecord(
            producer: candidate.stage.name,
            accepted: candidate.accepted,
            verdict: candidate.verdict?.name,
            refinementScaleError: candidate.refinementScaleError,
            failureReason: candidate.failureReason,
            homography: candidate.homography,
          ),
      ],
      winnerIndex: winnerIndex,
      failureReason: r.failureReason,
    );
  }

  /// The sheet-level joint fit's outcome — the multi-spot
  /// evidence carried whole: per-spot homographies and
  /// provenance, the sheet transform, the matched and dropped
  /// candidates.
  factory CalibrationResult.fromSheet(SheetEstimateResult result) =>
      CalibrationResult(
        producer: 'sheetFit',
        // [transform] is the single-spot convenience; a sheet
        // result's calibrations live in [spots] (per-spot, with
        // provenance) — exposing one spot's transform as *the*
        // transform would invite misuse.
        transform: result.spots.length == 1
            ? result.spots.single.homography
            : null,
        spots: [
          for (final spot in result.spots)
            CalibrationSpotResult(
              homography: spot.homography,
              provenance: spot.provenance.name,
            ),
        ],
        sheetHomography: result.sheetHomography,
        matchedCandidateIndices: result.matchedCandidateIndices.isEmpty
            ? null
            : result.matchedCandidateIndices,
        droppedCandidates: result.droppedCandidates.isEmpty
            ? null
            : result.droppedCandidates,
        candidateCount: result.candidateCount,
        failureReason: result.rejection,
      );

  Map<String, Object?> toJson() => {
    'conventionVersion': conventionVersion,
    'producer': producer,
    if (transform != null) 'transform': transform!.matrix,
    if (observations.isNotEmpty)
      'observations': [for (final o in observations) o.toJson()],
    if (spots.isNotEmpty) 'spots': [for (final s in spots) s.toJson()],
    if (sheetHomography != null) 'sheetHomography': sheetHomography!.matrix,
    if (matchedCandidateIndices != null)
      'matchedCandidateIndices': matchedCandidateIndices,
    if (droppedCandidates != null) 'droppedCandidates': droppedCandidates,
    if (candidateCount != null) 'candidateCount': candidateCount,
    if (candidates.isNotEmpty)
      'candidates': [for (final c in candidates) c.toJson()],
    if (winnerIndex != null) 'winnerIndex': winnerIndex,
    if (failureReason != null) 'failureReason': failureReason,
    if (producerVersion != null) 'producerVersion': producerVersion,
  };

  factory CalibrationResult.fromJson(Map<String, Object?> json) =>
      CalibrationResult(
        conventionVersion: json['conventionVersion'] as String,
        producer: json['producer'] as String,
        transform: json['transform'] == null
            ? null
            : Homography.fromMatrix([
                for (final value in json['transform'] as List)
                  (value as num).toDouble(),
              ]),
        observations: [
          for (final o in json['observations'] as List? ?? const [])
            CalibrationObservation.fromJson(o as Map<String, Object?>),
        ],
        spots: [
          for (final s in json['spots'] as List? ?? const [])
            CalibrationSpotResult.fromJson(s as Map<String, Object?>),
        ],
        sheetHomography: json['sheetHomography'] == null
            ? null
            : Homography.fromMatrix([
                for (final value in json['sheetHomography'] as List)
                  (value as num).toDouble(),
              ]),
        matchedCandidateIndices: [
          for (final i in json['matchedCandidateIndices'] as List? ?? const [])
            i as int,
        ],
        droppedCandidates: [
          for (final i in json['droppedCandidates'] as List? ?? const [])
            i as int,
        ],
        candidateCount: json['candidateCount'] as int?,
        candidates: [
          for (final c in json['candidates'] as List? ?? const [])
            CalibrationCandidateRecord.fromJson(c as Map<String, Object?>),
        ],
        winnerIndex: json['winnerIndex'] as int?,
        failureReason: json['failureReason'] as String?,
        producerVersion: json['producerVersion'] as String?,
      );
}
