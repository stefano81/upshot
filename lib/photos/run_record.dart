/// The run record: one recognition run's full telemetry
/// (docs/DATA_SERVICE.md, "The run record" — the data contract).
///
/// M0 (corpus capture, ROADMAP Phase 3(a)) writes this exact object
/// as a PhotoStore sidecar, keyed by the photo's content hash and
/// appended per run — and only when the user opted in (the
/// "record recognition data" setting; recording is never silent,
/// even locally). The collection service (M1–M2) uploads the same
/// object verbatim later: there is no separate upload format.
///
/// Hand-written JSON (de)serialization, kept honest by fixture
/// round-trip tests against the contract (DATA_SERVICE's former
/// open question, resolved "probably hand-written" — these
/// classes are the "probably").
///
/// M0 scope notes:
/// - [RunRecord.deviceId] and [appVersion] are null until the
///   upload path fills them (M2);
/// - the photo's artifact fields are null until a 1024-px artifact
///   exists (M2) — pixel coordinates (taps, homography) refer to
///   the *stored* photo meanwhile;
/// - one addition to the contract's outcome taxonomy: `pending` —
///   a candidate whose outcome was never settled because the run
///   was replaced or the view left before the end completed. The
///   analysis side must not read it as implicit acceptance.
library;

import 'dart:math' as math;

import '../domain/holes.dart'
    show ArrowCandidate, CandidateMatch, holeTolerance;
import '../domain/session.dart' show ArrowSource, ScoredArrow;
import '../domain/target_face.dart' show TargetFace;

/// How the calibration was obtained for a run.
enum RunCalibrationMode { manual, automatic }

/// What the user (or the end's completion) decided about a
/// candidate. The contract's taxonomy plus M0's `pending`.
enum RunCandidateOutcome {
  /// Matched an already-counted hole, left dimmed.
  known,

  /// Known-hole match promoted to a new arrow.
  promoted,

  /// Explicitly confirmed as-is.
  accepted,

  /// Implicitly accepted at end completion.
  untouched,

  /// Confirmed after repositioning ([finalX]/[finalY] hold the
  /// correction).
  moved,

  /// Rejected by the user.
  dismissed,

  /// Outcome never settled — run replaced or view left early.
  /// M0-local; not in the service contract's table.
  pending,
}

/// The engine that ran, and which parameter generation it used.
class RunEngine {
  const RunEngine({required this.id, required this.paramsVersion});

  /// `RecognitionEngineId.name`.
  final String id;

  /// Bumped when an engine's algorithm parameters change meaning.
  final int paramsVersion;

  Map<String, Object?> toJson() => {'id': id, 'paramsVersion': paramsVersion};

  factory RunEngine.fromJson(Map<String, Object?> json) => RunEngine(
    id: _required<String>(json, 'id'),
    paramsVersion: _required<num>(json, 'paramsVersion').toInt(),
  );
}

/// The photo a run executed on. Artifact fields are M2's upload
/// re-encode; until then pixel coordinates refer to the stored
/// photo ([width] × [height]).
class RunPhoto {
  const RunPhoto({
    required this.contentHash,
    required this.width,
    required this.height,
    this.artifactHash,
    this.artifactWidth,
    this.artifactHeight,
    this.artifactBytes,
  });

  /// SHA-256 of the stored photo bytes (the PhotoStore key, and the
  /// sidecar's own key).
  final String contentHash;

  /// Stored photo dimensions, pixels.
  final int width;
  final int height;

  /// The uploaded artifact (M2): hash, dimensions and byte size of
  /// the 1024-px re-encode the pipeline regenerates crops from.
  final String? artifactHash;
  final int? artifactWidth;
  final int? artifactHeight;
  final int? artifactBytes;

  Map<String, Object?> toJson() => {
    'contentHash': contentHash,
    'width': width,
    'height': height,
    if (artifactHash != null) 'artifactHash': artifactHash,
    if (artifactWidth != null) 'artifactWidth': artifactWidth,
    if (artifactHeight != null) 'artifactHeight': artifactHeight,
    if (artifactBytes != null) 'artifactBytes': artifactBytes,
  };

  factory RunPhoto.fromJson(Map<String, Object?> json) => RunPhoto(
    contentHash: _required<String>(json, 'contentHash'),
    width: _required<num>(json, 'width').toInt(),
    height: _required<num>(json, 'height').toInt(),
    artifactHash: json['artifactHash'] as String?,
    artifactWidth: (json['artifactWidth'] as num?)?.toInt(),
    artifactHeight: (json['artifactHeight'] as num?)?.toInt(),
    artifactBytes: (json['artifactBytes'] as num?)?.toInt(),
  );
}

/// The calibration a run used, in stored-photo pixels.
class RunCalibration {
  const RunCalibration({
    required this.mode,
    required this.taps,
    required this.homography,
    required this.autoAttempted,
    required this.autoFailed,
    this.failureReason,
    required this.redone,
    this.estimator,
    this.spotProvenance,
  });

  final RunCalibrationMode mode;

  /// The four ring-extreme taps (top, right, bottom, left) as
  /// (x, y) pairs — the manual flow's raw input, and the ground
  /// truth labels for a learned aligner. On multi-spot faces the
  /// taps span the sheet (the topmost spot's top, the rightmost
  /// spot's right, …) instead of one spot.
  final List<(double, double)> taps;

  /// Row-major 3×3 (`Homography.matrix`). Single-spot faces: photo
  /// pixels → face space. Multi-spot faces: photo pixels → sheet
  /// centimeters, with the per-spot transforms derivable from the
  /// face's template — [spotProvenance] marks which spots the fit
  /// actually saw.
  final List<double> homography;

  /// Whether automatic estimation was tried, and whether it failed
  /// (falling back to taps).
  final bool autoAttempted;
  final bool autoFailed;

  /// The developer-mode failure reason, when auto failed.
  final String? failureReason;

  /// The user redid the calibration after a first accepted one.
  final bool redone;

  /// Which auto-calibration chain stage produced the transform
  /// ('rimContour' | 'gradientVote' | 'zoneProfile' | 'sheetFit' |
  /// 'learnedRim'), when automatic succeeded — the field stats that
  /// decide the chain order (#32 step 3). Null for manual
  /// calibrations and pre-chain records.
  final String? estimator;

  /// Per spot (reading order), how the sheet fit obtained it:
  /// 'seenRefined' | 'seen' | 'derived'. Null on single-spot faces
  /// and pre-#24 records.
  final List<String>? spotProvenance;

  Map<String, Object?> toJson() => {
    'mode': mode.name,
    'taps': [
      for (final (x, y) in taps) [x, y],
    ],
    'homography': homography,
    'autoAttempted': autoAttempted,
    'autoFailed': autoFailed,
    if (failureReason != null) 'failureReason': failureReason,
    'redone': redone,
    if (estimator != null) 'estimator': estimator,
    if (spotProvenance != null) 'spotProvenance': spotProvenance,
  };

  factory RunCalibration.fromJson(Map<String, Object?> json) => RunCalibration(
    mode: _enum(RunCalibrationMode.values, _required<String>(json, 'mode')),
    taps: [
      for (final tap in _required<List>(json, 'taps'))
        (((tap as List)[0] as num).toDouble(), (tap[1] as num).toDouble()),
    ],
    homography: [
      for (final value in _required<List>(json, 'homography'))
        (value as num).toDouble(),
    ],
    autoAttempted: _required<bool>(json, 'autoAttempted'),
    autoFailed: _required<bool>(json, 'autoFailed'),
    failureReason: json['failureReason'] as String?,
    redone: _required<bool>(json, 'redone'),
    estimator: json['estimator'] as String?,
    spotProvenance: (json['spotProvenance'] as List?)
        ?.map((value) => value as String)
        .toList(),
  );
}

/// One proposed hole and what became of it.
class RunCandidate {
  const RunCandidate({
    required this.x,
    required this.y,
    required this.spot,
    required this.confidence,
    required this.outcome,
    this.finalX,
    this.finalY,
  });

  /// Face-normalized, spot-local.
  final double x;
  final double y;
  final int spot;

  /// Engine self-assessment, 0..1.
  final double confidence;

  final RunCandidateOutcome outcome;

  /// For [RunCandidateOutcome.moved]: where the user placed the
  /// arrow instead.
  final double? finalX;
  final double? finalY;

  Map<String, Object?> toJson() => {
    'x': x,
    'y': y,
    'spot': spot,
    'confidence': confidence,
    'outcome': outcome.name,
    if (finalX != null) 'finalX': finalX,
    if (finalY != null) 'finalY': finalY,
  };

  factory RunCandidate.fromJson(Map<String, Object?> json) => RunCandidate(
    x: _required<num>(json, 'x').toDouble(),
    y: _required<num>(json, 'y').toDouble(),
    spot: _required<num>(json, 'spot').toInt(),
    confidence: _required<num>(json, 'confidence').toDouble(),
    outcome: _enum(
      RunCandidateOutcome.values,
      _required<String>(json, 'outcome'),
    ),
    finalX: (json['finalX'] as num?)?.toDouble(),
    finalY: (json['finalY'] as num?)?.toDouble(),
  );
}

/// The layout check's verdict vocabulary as the record carries it
/// (#63's v2 telemetry): the check's three, plus `skipped` — the
/// check stepping aside for faces it cannot measure (non-metric
/// color families).
enum RunLayoutCheckVerdict { pass, mismatch, cantVerify, skipped }

/// One spot's layout-check telemetry (#63's run-record v2,
/// additive — absent on records written before it): what the
/// post-rectification layout check (#62) concluded on one spot.
/// The quantitative payload is [measured] — the consensus
/// reading's boundary positions the #63 scorer, the perspective
/// refinement and the precision work consume (docs/TRAINING.md,
/// "The measurement layer").
class RunLayoutCheck {
  const RunLayoutCheck({
    required this.spot,
    required this.verdict,
    required this.reason,
    required this.unclassifiableShare,
    required this.measured,
  });

  /// The spot this check judged (0 on single faces).
  final int spot;

  final RunLayoutCheckVerdict verdict;

  /// The check's one-line reason, verbatim.
  final String reason;

  /// Share of the check's samples that classified against no
  /// palette color — the field-dimness proxy.
  final double unclassifiableShare;

  /// The measured first-dominance radius per zone color ('R', 'B',
  /// 'K', 'W'), in face radii, where readable.
  final Map<String, double> measured;

  Map<String, Object?> toJson() => {
    'spot': spot,
    'verdict': verdict.name,
    'reason': reason,
    'unclassifiableShare': unclassifiableShare,
    'measured': measured,
  };

  factory RunLayoutCheck.fromJson(Map<String, Object?> json) => RunLayoutCheck(
    spot: _required<num>(json, 'spot').toInt(),
    verdict: _enum(
      RunLayoutCheckVerdict.values,
      _required<String>(json, 'verdict'),
    ),
    reason: _required<String>(json, 'reason'),
    unclassifiableShare: _required<num>(json, 'unclassifiableShare').toDouble(),
    measured: {
      for (final entry in _requiredMap(json, 'measured').entries)
        entry.key: (entry.value as num).toDouble(),
    },
  );
}

/// One candidate of #63's target-selection pool, in the record's
/// shape: where the enumerator saw a target, and what the layout
/// measurement said about the face it would calibrate to.
class RunSelectionCandidate {
  const RunSelectionCandidate({
    required this.x,
    required this.y,
    required this.radius,
    required this.source,
    required this.typeScore,
  });

  /// Candidate center, photo pixels.
  final double x;
  final double y;

  /// Radius estimate, photo pixels.
  final double radius;

  /// Which enumerator produced it — `'rimContour'` today; task B's
  /// learned detector will drop in as its own source.
  final String source;

  /// The type-consistency verdict as a number: 1.0 pass, 0.5
  /// can't-verify, 0.0 mismatch.
  final double typeScore;

  Map<String, Object?> toJson() => {
    'x': x,
    'y': y,
    'radius': radius,
    'source': source,
    'typeScore': typeScore,
  };

  factory RunSelectionCandidate.fromJson(Map<String, Object?> json) =>
      RunSelectionCandidate(
        x: _required<num>(json, 'x').toDouble(),
        y: _required<num>(json, 'y').toDouble(),
        radius: _required<num>(json, 'radius').toDouble(),
        source: _required<String>(json, 'source'),
        typeScore: _required<num>(json, 'typeScore').toDouble(),
      );
}

/// #63's target selection, in the record's shape: the scored
/// candidate pool, the winner, and the two honest failure modes.
/// Mapped from the recognition layer's result by the view (photos
/// cannot import recognition — the same translation pattern as the
/// layout checks).
class RunSelection {
  const RunSelection({
    required this.candidates,
    required this.winner,
    required this.margin,
    required this.ambiguous,
    required this.relaxed,
    this.userPick,
  });

  /// The scored pool, enumerator order, capped at the scored head.
  final List<RunSelectionCandidate> candidates;

  /// Index into [candidates] of the selected target, or -1 when
  /// [relaxed].
  final int winner;

  /// The winner's typeScore minus the runner-up's. Same-tier pairs
  /// read 0: the type did not separate them (see [ambiguous]).
  final double margin;

  /// The top two tied on type and close in the frame — the
  /// one-tap question's case.
  final bool ambiguous;

  /// No candidate survived scoring: the chain ran frame-wide,
  /// exactly as it would without the seam.
  final bool relaxed;

  /// The user's pick, pool-indexed, when the ambiguity question
  /// fired and was answered.
  final int? userPick;

  Map<String, Object?> toJson() => {
    'candidates': [for (final candidate in candidates) candidate.toJson()],
    'winner': winner,
    'margin': margin,
    'ambiguous': ambiguous,
    'relaxed': relaxed,
    if (userPick != null) 'userPick': userPick,
  };

  factory RunSelection.fromJson(Map<String, Object?> json) => RunSelection(
    candidates: [
      for (final candidate in _required<List>(json, 'candidates'))
        RunSelectionCandidate.fromJson(candidate),
    ],
    winner: _required<num>(json, 'winner').toInt(),
    margin: _required<num>(json, 'margin').toDouble(),
    ambiguous: _required<bool>(json, 'ambiguous'),
    relaxed: _required<bool>(json, 'relaxed'),
    userPick: (json['userPick'] as num?)?.toInt(),
  );
}

/// One arrow of the end the run belongs to, linked back to the
/// candidate it consumed (null when the engine never proposed it —
/// the miss signal).
class RunArrow {
  const RunArrow({
    required this.x,
    required this.y,
    required this.spot,
    required this.value,
    required this.isX,
    required this.source,
    this.candidateIndex,
  });

  /// Face-normalized, spot-local.
  final double x;
  final double y;
  final int spot;

  /// The recorded score (line-breaker makes value session state,
  /// not a pure function of position — so it is stored raw).
  final int value;
  final bool isX;

  final ArrowSource source;

  /// Index into the record's candidates, when the arrow consumed
  /// one.
  final int? candidateIndex;

  Map<String, Object?> toJson() => {
    'x': x,
    'y': y,
    'spot': spot,
    'value': value,
    'isX': isX,
    'source': source.name,
    if (candidateIndex != null) 'candidateIndex': candidateIndex,
  };

  factory RunArrow.fromJson(Map<String, Object?> json) => RunArrow(
    x: _required<num>(json, 'x').toDouble(),
    y: _required<num>(json, 'y').toDouble(),
    spot: _required<num>(json, 'spot').toInt(),
    value: _required<num>(json, 'value').toInt(),
    isX: _required<bool>(json, 'isX'),
    source: _enum(ArrowSource.values, _required<String>(json, 'source')),
    candidateIndex: (json['candidateIndex'] as num?)?.toInt(),
  );
}

/// The session context around a run.
class RunContext {
  const RunContext({
    required this.faceId,
    required this.discipline,
    required this.distanceM,
    this.arrowsPerEnd,
    required this.lineBreaker,
    this.sessionId,
    this.endId,
    this.isPractice = false,
    this.isNewFace = false,
    required this.knownHoleCoverage,
    required this.degradedToManual,
  });

  /// `TargetFace.id`.
  final String faceId;

  /// Session discipline name (indoor / outdoor / field / free).
  final String discipline;

  final int distanceM;

  /// The session's configured end size; null for free practice
  /// (#106) — its ends are user-declared, so no count exists to
  /// record. Pre-#106 records always carry a number.
  final int? arrowsPerEnd;

  /// The line-breaker rule in force for the session — without it,
  /// value cannot be re-derived from position.
  final bool lineBreaker;

  final String? sessionId;
  final String? endId;

  final bool isPractice;

  /// Fresh paper was mounted before this end — resets hole
  /// tracking, and with it the meaning of `knownHoleCoverage`.
  final bool isNewFace;

  /// Fraction of candidates matching the known-hole set: high →
  /// solo face, fully labeled; low → club-shared face, dismissed ≠
  /// false positive (detection and attribution are different
  /// labels).
  final double knownHoleCoverage;

  /// The flow degraded to plain tap-to-score (recognition never
  /// succeeded).
  final bool degradedToManual;

  Map<String, Object?> toJson() => {
    'faceId': faceId,
    'discipline': discipline,
    'distanceM': distanceM,
    if (arrowsPerEnd != null) 'arrowsPerEnd': arrowsPerEnd,
    'lineBreaker': lineBreaker,
    if (sessionId != null) 'sessionId': sessionId,
    if (endId != null) 'endId': endId,
    'isPractice': isPractice,
    'isNewFace': isNewFace,
    'knownHoleCoverage': knownHoleCoverage,
    'degradedToManual': degradedToManual,
  };

  factory RunContext.fromJson(Map<String, Object?> json) => RunContext(
    faceId: _required<String>(json, 'faceId'),
    discipline: _required<String>(json, 'discipline'),
    distanceM: _required<num>(json, 'distanceM').toInt(),
    arrowsPerEnd: (json['arrowsPerEnd'] as num?)?.toInt(),
    lineBreaker: _required<bool>(json, 'lineBreaker'),
    sessionId: json['sessionId'] as String?,
    endId: json['endId'] as String?,
    isPractice: json['isPractice'] as bool? ?? false,
    isNewFace: json['isNewFace'] as bool? ?? false,
    knownHoleCoverage: _required<num>(json, 'knownHoleCoverage').toDouble(),
    degradedToManual: _required<bool>(json, 'degradedToManual'),
  );
}

/// The consent receipt (#43's decision, riding since #44): the
/// consent text's material version and the timestamp of the consent
/// act. The upload queue fills it at upload time — the legally
/// relevant moment for the transfer is when the data leaves the
/// device — and it rides inside the signed body, so the stored
/// record itself is the controller's proof. The service requires it
/// on ingress; local sidecars carry it null until upload.
class RunConsentReceipt {
  const RunConsentReceipt({required this.version, required this.consentedAt});

  /// [AppSettings.consentTextVersion] at upload time.
  final int version;

  final DateTime consentedAt;

  Map<String, Object?> toJson() => {
    'version': version,
    'consentedAt': consentedAt.toIso8601String(),
  };

  factory RunConsentReceipt.fromJson(Map<String, Object?> json) =>
      RunConsentReceipt(
        version: _required<num>(json, 'version').toInt(),
        consentedAt: DateTime.parse(_required<String>(json, 'consentedAt')),
      );
}

/// Queue-local screening outcome for one record's exact upload
/// artifact (#121). It is deliberately part of the sidecar, not the
/// uploaded contract: the Worker must never trust a client-asserted
/// safety field.
enum RunUploadScreenVerdict { pass, block, uncertain }

/// Why a non-pass screening verdict was reached. The queue needs
/// only the verdict; developer diagnostics may show the score.
enum RunUploadScreenReason {
  personDetected,
  personUncertain,
  targetMismatch,
  targetEvidenceMissing,
  screenerError,
}

/// The result of screening the exact 1024-px artifact before either
/// `uploadRun` or `uploadImage`. [screenerVersion] changes when the
/// detector, thresholds, or target-evidence rules change, so an
/// upgrade can re-assess old records instead of trusting stale
/// verdicts.
class RunUploadScreen {
  const RunUploadScreen({
    required this.schemaVersion,
    required this.screenerVersion,
    required this.artifactHash,
    required this.verdict,
    required this.reasons,
    required this.screenedAt,
    this.personScore,
  });

  static const currentSchemaVersion = 1;

  final int schemaVersion;
  final String screenerVersion;
  final String artifactHash;
  final RunUploadScreenVerdict verdict;
  final List<RunUploadScreenReason> reasons;
  final DateTime screenedAt;

  /// The detector's highest person score, when inference completed.
  /// Queue-local only — a diagnostic, never an uploaded assertion.
  final double? personScore;

  bool get isPass => verdict == RunUploadScreenVerdict.pass;

  Map<String, Object?> toJson() => {
    'schemaVersion': schemaVersion,
    'screenerVersion': screenerVersion,
    'artifactHash': artifactHash,
    'verdict': verdict.name,
    'reasons': [for (final reason in reasons) reason.name],
    'screenedAt': screenedAt.toIso8601String(),
    if (personScore != null) 'personScore': personScore,
  };

  factory RunUploadScreen.fromJson(Map<String, Object?> json) {
    final version = _required<num>(json, 'schemaVersion').toInt();
    if (version != currentSchemaVersion) {
      throw FormatException('unsupported upload-screen schema $version');
    }
    return RunUploadScreen(
      schemaVersion: version,
      screenerVersion: _required<String>(json, 'screenerVersion'),
      artifactHash: _required<String>(json, 'artifactHash'),
      verdict: _enum(
        RunUploadScreenVerdict.values,
        _required<String>(json, 'verdict'),
      ),
      reasons: [
        for (final reason in _required<List>(json, 'reasons'))
          _enum(RunUploadScreenReason.values, reason as String),
      ],
      screenedAt: DateTime.parse(_required<String>(json, 'screenedAt')),
      personScore: (json['personScore'] as num?)?.toDouble(),
    );
  }
}

/// One recognition run on one photo. The M0 sidecar stores a list
/// of these; the M2 upload sends them verbatim — minus the
/// queue-local [uploadedAt]/[uploadAttempts]/[uploadNotBefore]/
/// [uploadScreen], which never leave the device (the queue builds
/// the upload copy without them so retries are byte-identical and
/// idempotency holds).
class RunRecord {
  const RunRecord({
    required this.runId,
    required this.recordedAt,
    required this.engine,
    required this.photo,
    required this.calibration,
    required this.candidates,
    required this.arrows,
    required this.context,
    this.layoutChecks,
    this.selection,
    this.deviceId,
    this.appVersion,
    this.consent,
    this.uploadedAt,
    this.uploadAttempts = 0,
    this.uploadNotBefore,
    this.uploadFailedPermanently = false,
    this.uploadScreen,
  });

  static const schemaVersion = 1;

  /// UUID per run (matches the service's idempotent upload key).
  final String runId;

  final DateTime recordedAt;

  /// Device fingerprint and app version — filled by the upload
  /// path (M2); null in local sidecars.
  final String? deviceId;
  final String? appVersion;

  /// The consent receipt — filled by the upload queue (#44); null
  /// in fresh sidecars.
  final RunConsentReceipt? consent;

  /// Queue-local (#44): when this record's record+image both
  /// reached the service. A set marker never resets — a later
  /// delete-my-data on the service does not license re-upload.
  final DateTime? uploadedAt;

  /// Queue-local: failed upload attempts, the backoff exponent.
  final int uploadAttempts;

  /// Queue-local: earliest next attempt (backoff or a 429's
  /// Retry-After); null = immediately eligible.
  final DateTime? uploadNotBefore;

  /// Queue-local: a deterministic 4xx (or a missing photo) made this
  /// record unuploadable. It is never selected again, so one bad
  /// record cannot stall the rest of the backlog. Never leaves the
  /// device.
  final bool uploadFailedPermanently;

  /// Queue-local (#121): the verdict for this record's exact 1024-px
  /// artifact. Null means unassessed — the queue must screen before
  /// any upload. Never leaves the device.
  final RunUploadScreen? uploadScreen;

  final RunEngine engine;
  final RunPhoto photo;
  final RunCalibration calibration;
  final List<RunCandidate> candidates;
  final List<RunArrow> arrows;
  final RunContext context;

  /// The run's per-spot layout-check telemetry (#63's v2, v1-
  /// additive): null on records written before the field and on
  /// runs that never produced checks (engine failures, manual
  /// scoring without recognition).
  final List<RunLayoutCheck>? layoutChecks;

  /// #63's target selection, when it ran (single-spot faces,
  /// automatic calibration): the scored pool and the aim it gave
  /// the contour stage. Null on manual calibrations, multi-spot
  /// faces, and records written before the field.
  final RunSelection? selection;

  Map<String, Object?> toJson() => {
    'schemaVersion': schemaVersion,
    'runId': runId,
    'recordedAt': recordedAt.toIso8601String(),
    if (deviceId != null) 'deviceId': deviceId,
    if (appVersion != null) 'appVersion': appVersion,
    if (consent != null) 'consent': consent!.toJson(),
    if (uploadedAt != null) 'uploadedAt': uploadedAt!.toIso8601String(),
    if (uploadAttempts > 0) 'uploadAttempts': uploadAttempts,
    if (uploadNotBefore != null)
      'uploadNotBefore': uploadNotBefore!.toIso8601String(),
    if (uploadFailedPermanently) 'uploadFailedPermanently': true,
    if (uploadScreen != null) 'uploadScreen': uploadScreen!.toJson(),
    'engine': engine.toJson(),
    'photo': photo.toJson(),
    'calibration': calibration.toJson(),
    'candidates': [for (final candidate in candidates) candidate.toJson()],
    'arrows': [for (final arrow in arrows) arrow.toJson()],
    if (layoutChecks != null)
      'layoutChecks': [for (final check in layoutChecks!) check.toJson()],
    if (selection != null) 'selection': selection!.toJson(),
    'context': context.toJson(),
  };

  factory RunRecord.fromJson(Map<String, Object?> json) {
    final version = _required<num>(json, 'schemaVersion').toInt();
    if (version != schemaVersion) {
      throw FormatException('unsupported run-record schema $version');
    }
    return RunRecord(
      runId: _required<String>(json, 'runId'),
      recordedAt: DateTime.parse(_required<String>(json, 'recordedAt')),
      deviceId: json['deviceId'] as String?,
      appVersion: json['appVersion'] as String?,
      consent: json['consent'] == null
          ? null
          : RunConsentReceipt.fromJson(
              Map<String, Object?>.from(json['consent']! as Map),
            ),
      uploadedAt: json['uploadedAt'] == null
          ? null
          : DateTime.parse(json['uploadedAt']! as String),
      uploadAttempts: (json['uploadAttempts'] as num?)?.toInt() ?? 0,
      uploadNotBefore: json['uploadNotBefore'] == null
          ? null
          : DateTime.parse(json['uploadNotBefore']! as String),
      uploadFailedPermanently:
          json['uploadFailedPermanently'] as bool? ?? false,
      uploadScreen: json['uploadScreen'] == null
          ? null
          : RunUploadScreen.fromJson(_requiredMap(json, 'uploadScreen')),
      engine: RunEngine.fromJson(_requiredMap(json, 'engine')),
      photo: RunPhoto.fromJson(_requiredMap(json, 'photo')),
      calibration: RunCalibration.fromJson(_requiredMap(json, 'calibration')),
      candidates: [
        for (final candidate in _required<List>(json, 'candidates'))
          RunCandidate.fromJson(candidate),
      ],
      arrows: [
        for (final arrow in _required<List>(json, 'arrows'))
          RunArrow.fromJson(arrow),
      ],
      layoutChecks: json['layoutChecks'] == null
          ? null
          : [
              for (final check in json['layoutChecks']! as List)
                RunLayoutCheck.fromJson(
                  Map<String, Object?>.from(check! as Map),
                ),
            ],
      selection: json['selection'] == null
          ? null
          : RunSelection.fromJson(
              Map<String, Object?>.from(json['selection']! as Map),
            ),
      context: RunContext.fromJson(_requiredMap(json, 'context')),
    );
  }
}

T _required<T>(Map<String, Object?> json, String key) {
  final value = json[key];
  if (value == null) {
    throw FormatException('run record: missing "$key"');
  }
  return value as T;
}

Map<String, Object?> _requiredMap(Map<String, Object?> json, String key) {
  final value = json[key];
  if (value is! Map) {
    throw FormatException('run record: missing "$key"');
  }
  return Map<String, Object?>.from(value);
}

T _enum<T extends Enum>(List<T> values, String name) {
  for (final value in values) {
    if (value.name == name) return value;
  }
  throw FormatException('run record: unknown ${T.toString()} "$name"');
}

/// A recognition run's own facts at finalization — everything the
/// photo-scoring view knows. The scoring screen completes these into
/// a [RunRecord] via [buildRunRecord], adding the session context
/// and photo identity the view does not hold.
class RunSnapshot {
  const RunSnapshot({
    required this.engineId,
    required this.photoWidth,
    required this.photoHeight,
    required this.calibration,
    required this.matches,
    required this.dismissed,
    required this.arrows,
    required this.endCompleted,
    required this.degradedToManual,
    this.layoutChecks,
    this.selection,
  });

  /// `RecognitionEngineId.name`.
  final String engineId;

  /// Stored photo dimensions, pixels (the record's pixel space).
  final int photoWidth;
  final int photoHeight;

  /// The calibration this run executed under, snapshotted at start.
  final RunCalibration calibration;

  /// The run's candidates matched against the known holes, and the
  /// dismissals.
  final List<CandidateMatch> matches;
  final Set<ArrowCandidate> dismissed;

  /// The end's arrows at finalization — what the user actually did.
  final List<ScoredArrow> arrows;

  /// Whether the end completed around this run (leftover proposals
  /// are implicit acceptances); false when the run was replaced or
  /// abandoned (leftovers are pending).
  final bool endCompleted;

  /// Recognition failed and the flow degraded to plain tap-to-score.
  final bool degradedToManual;

  /// The run's per-spot layout-check verdicts (#63's v2 record),
  /// mapped from the recognition work result's summaries by the
  /// view — null when the run produced none.
  final List<RunLayoutCheck>? layoutChecks;

  /// #63's target selection, mapped from the calibration result's
  /// by the view — null when it never ran.
  final RunSelection? selection;
}

/// Assembles the run record for one recognition run at the moment
/// it is finalized (end completed, run replaced, or view left —
/// [endCompleted] distinguishes the first from the last two).
///
/// The outcome taxonomy is *derived* from the same state the
/// confirmation UI derives its paints from — the candidate matches,
/// the dismissed set, and the end's final arrows — so recording
/// cannot drift from what the user actually saw:
///
/// - an arrow within one [holeTolerance] of a candidate consumed it
///   in place: `promoted` when the candidate matched an
///   already-counted hole, `accepted` otherwise;
/// - an arrow within *two* tolerances (but not one) corrected it:
///   `moved`, with `finalX`/`finalY` holding the arrow's position;
/// - otherwise `dismissed` when the user long-pressed it away,
///   `known` when it matched an already-counted hole, and
///   `untouched` when the end completed around it (implicit
///   acceptance) — or `pending` when the record was finalized
///   early, which the analysis side must not read as acceptance;
/// - each positioned arrow links back to its nearest candidate
///   within two tolerances (`candidateIndex`); an arrow linked to
///   nothing is the miss signal.
///
/// Only positioned arrows are recorded: value-picker arrows carry
/// no geometry and no label value for either task.
RunRecord buildRunRecord({
  required String runId,
  required DateTime recordedAt,
  required String engineId,
  required int engineParamsVersion,
  required String photoContentHash,
  required int photoWidth,
  required int photoHeight,
  required RunCalibration calibration,
  required List<CandidateMatch> matches,
  required Set<ArrowCandidate> dismissed,
  required List<ScoredArrow> arrows,
  required bool endCompleted,
  required bool degradedToManual,
  List<RunLayoutCheck>? layoutChecks,
  RunSelection? selection,
  required TargetFace face,
  required String discipline,
  required int distanceM,
  int? arrowsPerEnd,
  required bool lineBreaker,
  String? sessionId,
  String? endId,
  bool isPractice = false,
  bool isNewFace = false,
}) {
  final tolerance = holeTolerance(face);

  double distance(int ai, int ci) {
    final arrow = arrows[ai];
    final candidate = matches[ci].candidate;
    return math.sqrt(
      (arrow.x! - candidate.x) * (arrow.x! - candidate.x) +
          (arrow.y! - candidate.y) * (arrow.y! - candidate.y),
    );
  }

  // Each positioned arrow links to its nearest candidate on the
  // same spot within two tolerances.
  final arrowCandidate = List<int?>.filled(arrows.length, null);
  for (var ai = 0; ai < arrows.length; ai++) {
    if (!arrows[ai].hasPosition) continue;
    var best = 2 * tolerance;
    int? bestCi;
    for (var ci = 0; ci < matches.length; ci++) {
      if (matches[ci].candidate.spot != arrows[ai].spot) continue;
      final d = distance(ai, ci);
      if (d <= best) {
        best = d;
        bestCi = ci;
      }
    }
    arrowCandidate[ai] = bestCi;
  }

  // The nearest positioned arrow on the candidate's spot, and its
  // distance — the outcome's deciding input.
  (int, double)? nearestArrow(int ci) {
    var best = double.infinity;
    int? bestAi;
    for (var ai = 0; ai < arrows.length; ai++) {
      if (!arrows[ai].hasPosition) continue;
      if (arrows[ai].spot != matches[ci].candidate.spot) continue;
      final d = distance(ai, ci);
      if (d < best) {
        best = d;
        bestAi = ai;
      }
    }
    return bestAi == null ? null : (bestAi, best);
  }

  final candidates = <RunCandidate>[];
  var knownMatches = 0;
  for (var ci = 0; ci < matches.length; ci++) {
    final match = matches[ci];
    if (match.knownHole != null) knownMatches++;

    RunCandidateOutcome outcome;
    double? finalX;
    double? finalY;
    if (dismissed.contains(match.candidate)) {
      outcome = RunCandidateOutcome.dismissed;
    } else {
      final nearest = nearestArrow(ci);
      if (nearest != null && nearest.$2 <= tolerance) {
        outcome = match.knownHole != null
            ? RunCandidateOutcome.promoted
            : RunCandidateOutcome.accepted;
      } else if (nearest != null && nearest.$2 <= 2 * tolerance) {
        outcome = RunCandidateOutcome.moved;
        finalX = arrows[nearest.$1].x;
        finalY = arrows[nearest.$1].y;
      } else if (match.knownHole != null) {
        outcome = RunCandidateOutcome.known;
      } else {
        outcome = endCompleted
            ? RunCandidateOutcome.untouched
            : RunCandidateOutcome.pending;
      }
    }
    candidates.add(
      RunCandidate(
        x: match.candidate.x,
        y: match.candidate.y,
        spot: match.candidate.spot,
        confidence: match.candidate.confidence,
        outcome: outcome,
        finalX: finalX,
        finalY: finalY,
      ),
    );
  }

  return RunRecord(
    runId: runId,
    recordedAt: recordedAt,
    engine: RunEngine(id: engineId, paramsVersion: engineParamsVersion),
    photo: RunPhoto(
      contentHash: photoContentHash,
      width: photoWidth,
      height: photoHeight,
    ),
    calibration: calibration,
    candidates: candidates,
    arrows: [
      for (var ai = 0; ai < arrows.length; ai++)
        if (arrows[ai].hasPosition)
          RunArrow(
            x: arrows[ai].x!,
            y: arrows[ai].y!,
            spot: arrows[ai].spot,
            value: arrows[ai].value,
            isX: arrows[ai].isX,
            source: arrows[ai].source,
            candidateIndex: arrowCandidate[ai],
          ),
    ],
    layoutChecks: layoutChecks,
    selection: selection,
    context: RunContext(
      faceId: face.id,
      discipline: discipline,
      distanceM: distanceM,
      arrowsPerEnd: arrowsPerEnd,
      lineBreaker: lineBreaker,
      sessionId: sessionId,
      endId: endId,
      isPractice: isPractice,
      isNewFace: isNewFace,
      knownHoleCoverage: matches.isEmpty ? 0 : knownMatches / matches.length,
      degradedToManual: degradedToManual,
    ),
  );
}
