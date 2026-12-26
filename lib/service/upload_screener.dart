/// Fail-closed upload screening (#121): the queue's last local gate
/// before a record or image leaves the device.
///
/// The screener combines two independent signals:
/// - the run record's calibration/layout evidence that a target was
///   actually in the photo;
/// - an on-device person detector over the exact 1024-px artifact.
///
/// This is an accident filter, not a security boundary — a modified
/// client can bypass it. The service's quarantine/review boundary is
/// the enforcement point for the corpus. No image is sent to a cloud
/// analysis service, and the result is never uploaded.
library;

import 'dart:async';
import 'dart:typed_data';

import 'package:object_detection/object_detection.dart';

import '../photos/run_record.dart';

/// The exact bytes and record a screening decision applies to.
class UploadScreenRequest {
  const UploadScreenRequest({
    required this.artifactBytes,
    required this.artifactHash,
    required this.record,
    required this.screenedAt,
  });

  final Uint8List artifactBytes;
  final String artifactHash;
  final RunRecord record;
  final DateTime screenedAt;
}

/// The queue's injected screening contract. Implementations must be
/// total: errors and uncertainty are results, never a reason to
/// upload.
abstract interface class UploadScreener {
  /// Identifies the detector, thresholds, and evidence rules. A
  /// change makes previously persisted results stale.
  String get version;

  /// Whether [screen] can be reused for exactly [artifactHash].
  bool covers(RunUploadScreen? screen, {required String artifactHash});

  Future<RunUploadScreen> screen(UploadScreenRequest request);

  /// Releases inference resources after a screening batch without
  /// making the screener unusable; the next screen may reload.
  Future<void> release();

  Future<void> dispose();
}

/// The person-presence half of the screener, isolated so the
/// fail-closed composition is testable without native inference.
abstract interface class PersonPresenceDetector {
  String get version;

  /// The highest person confidence in [artifactBytes], or 0 when the
  /// detector completed and found no person.
  Future<double> detectPersonScore(Uint8List artifactBytes);

  /// Releases the model after a batch; the next call may reload it.
  Future<void> release();

  Future<void> dispose();
}

/// EfficientDet-Lite0's COCO `person` class through the on-device
/// `object_detection` package (LiteRT). The model is bundled; no
/// image or inference request leaves the device.
class EfficientDetPersonPresenceDetector implements PersonPresenceDetector {
  EfficientDetPersonPresenceDetector();

  static const modelVersion =
      'efficientdet-lite0-object-detection-2.0.3+${ObjectDetector.modelVersion}';

  /// The queue screens a burst of backlog, then usually goes quiet.
  /// Keep the model for a short idle window so a second end does not
  /// pay the load again, then release its memory. Inference itself
  /// is the battery cost; residency is only RAM.
  static const idleReleaseAfter = Duration(seconds: 45);

  ObjectDetector? _detector;
  Future<ObjectDetector>? _opening;
  Timer? _idleTimer;
  int _inFlight = 0;

  @override
  String get version => modelVersion;

  Future<ObjectDetector> _open() async {
    final existing = _detector;
    if (existing != null) return existing;
    final opening = _opening;
    if (opening != null) return opening;
    final future = ObjectDetector.create();
    _opening = future;
    try {
      final detector = await future;
      _detector = detector;
      return detector;
    } finally {
      _opening = null;
    }
  }

  void _armIdleTimer() {
    _idleTimer?.cancel();
    _idleTimer = Timer(idleReleaseAfter, () {
      if (_inFlight > 0) {
        _armIdleTimer();
        return;
      }
      unawaited(_releaseDetector());
    });
  }

  Future<void> _releaseDetector() async {
    final detector = _detector;
    _detector = null;
    _opening = null;
    await detector?.dispose();
  }

  @override
  Future<double> detectPersonScore(Uint8List artifactBytes) async {
    _idleTimer?.cancel();
    _inFlight++;
    try {
      final detector = await _open();
      final people = await detector.detect(
        artifactBytes,
        options: const ObjectDetectorOptions(
          scoreThreshold: 0,
          maxResults: 1,
          categoryAllowlist: ['person'],
        ),
      );
      if (people.isEmpty) return 0;
      return people.first.score;
    } finally {
      _inFlight--;
      _armIdleTimer();
    }
  }

  @override
  Future<void> release() async {
    _idleTimer?.cancel();
    _idleTimer = null;
    await _releaseDetector();
  }

  @override
  Future<void> dispose() => release();
}

enum _TargetState { present, absent, uncertain }

/// The queue's production screener: target evidence first, then the
/// person detector, combined fail-closed.
class EvidenceUploadScreener implements UploadScreener {
  EvidenceUploadScreener({
    required this.people,
    this.personBlockThreshold = 0.50,
    this.personUncertainThreshold = 0.05,
  }) : assert(personUncertainThreshold <= personBlockThreshold);

  final PersonPresenceDetector people;

  /// At or above this score a person is present: block. There is no
  /// user-facing override or notice — the photo is silently excluded.
  final double personBlockThreshold;

  /// Below the block threshold but at/above this floor, the image
  /// is ambiguous and must not upload.
  final double personUncertainThreshold;

  static const _rulesVersion = 'target-evidence-v1';

  @override
  String get version =>
      '$_rulesVersion/${people.version}'
      '/block=$personBlockThreshold'
      '/uncertain=$personUncertainThreshold';

  @override
  bool covers(RunUploadScreen? screen, {required String artifactHash}) =>
      screen != null &&
      screen.schemaVersion == RunUploadScreen.currentSchemaVersion &&
      screen.screenerVersion == version &&
      screen.artifactHash == artifactHash;

  @override
  Future<RunUploadScreen> screen(UploadScreenRequest request) async {
    final target = _targetEvidence(request.record);
    final reasons = <RunUploadScreenReason>[];
    var verdict = RunUploadScreenVerdict.pass;

    if (target == _TargetState.absent) {
      verdict = RunUploadScreenVerdict.block;
      reasons.add(RunUploadScreenReason.targetMismatch);
    } else if (target == _TargetState.uncertain) {
      verdict = RunUploadScreenVerdict.uncertain;
      reasons.add(RunUploadScreenReason.targetEvidenceMissing);
    }

    double? score;
    try {
      score = await people.detectPersonScore(request.artifactBytes);
      if (!score.isFinite || score < 0 || score > 1) {
        return _screenerError(request, targetReasons: reasons);
      }
    } on Object {
      return _screenerError(request, targetReasons: reasons);
    }

    if (score >= personBlockThreshold) {
      verdict = RunUploadScreenVerdict.block;
      reasons.insert(0, RunUploadScreenReason.personDetected);
    } else if (score >= personUncertainThreshold) {
      if (verdict == RunUploadScreenVerdict.pass) {
        verdict = RunUploadScreenVerdict.uncertain;
      }
      reasons.add(RunUploadScreenReason.personUncertain);
    }

    return RunUploadScreen(
      schemaVersion: RunUploadScreen.currentSchemaVersion,
      screenerVersion: version,
      artifactHash: request.artifactHash,
      verdict: verdict,
      reasons: reasons,
      screenedAt: request.screenedAt,
      personScore: score,
    );
  }

  RunUploadScreen _screenerError(
    UploadScreenRequest request, {
    required List<RunUploadScreenReason> targetReasons,
  }) => RunUploadScreen(
    schemaVersion: RunUploadScreen.currentSchemaVersion,
    screenerVersion: version,
    artifactHash: request.artifactHash,
    verdict: RunUploadScreenVerdict.uncertain,
    reasons: [...targetReasons, RunUploadScreenReason.screenerError],
    screenedAt: request.screenedAt,
  );

  /// Calibration is evidence a person deliberately aligned a target;
  /// the post-rectification layout check can contradict it. Missing
  /// or internally inconsistent evidence is uncertain, never a pass.
  static _TargetState _targetEvidence(RunRecord record) {
    final calibration = record.calibration;
    final homography =
        calibration.homography.length == 9 &&
        calibration.homography.every((value) => value.isFinite);
    if (!homography) return _TargetState.uncertain;

    final calibrated = switch (calibration.mode) {
      RunCalibrationMode.automatic => !calibration.autoFailed,
      RunCalibrationMode.manual =>
        calibration.taps.length == 4 &&
            calibration.taps.every((tap) => tap.$1.isFinite && tap.$2.isFinite),
    };
    if (!calibrated) return _TargetState.uncertain;

    if (record.layoutChecks?.any(
          (check) => check.verdict == RunLayoutCheckVerdict.mismatch,
        ) ??
        false) {
      return _TargetState.absent;
    }
    return _TargetState.present;
  }

  @override
  Future<void> release() => people.release();

  @override
  Future<void> dispose() => people.dispose();
}
