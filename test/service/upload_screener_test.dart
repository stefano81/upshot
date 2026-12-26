/// The fail-closed composition in #121: target evidence plus a
/// person detector. Native inference is covered separately; here
/// the person detector is a fake so every branch is deterministic.
library;

import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:upshot/photos/run_record.dart';
import 'package:upshot/service/upload_screener.dart';

class _FakePeople implements PersonPresenceDetector {
  _FakePeople();

  double score = 0;
  Object? error;
  void Function()? onDispose;
  int calls = 0;
  int releases = 0;

  @override
  String get version => 'fake-people-v1';

  @override
  Future<double> detectPersonScore(Uint8List artifactBytes) {
    calls++;
    if (error != null) return Future.error(error!);
    return Future.value(score);
  }

  @override
  Future<void> release() async {
    releases++;
  }

  @override
  Future<void> dispose() async => onDispose?.call();
}

RunRecord _record({
  RunCalibrationMode mode = RunCalibrationMode.manual,
  List<(double, double)> taps = const [
    (100, 0),
    (200, 100),
    (100, 200),
    (0, 100),
  ],
  List<double> homography = const [1, 0, 0, 0, 1, 0, 0, 0, 1],
  bool autoFailed = false,
  List<RunLayoutCheck>? layoutChecks,
}) => RunRecord(
  runId: 'run-1',
  recordedAt: DateTime.utc(2026, 12, 26),
  engine: const RunEngine(id: 'peak', paramsVersion: 1),
  photo: const RunPhoto(contentHash: 'hash', width: 1024, height: 768),
  calibration: RunCalibration(
    mode: mode,
    taps: taps,
    homography: homography,
    autoAttempted: mode == RunCalibrationMode.automatic,
    autoFailed: autoFailed,
    redone: false,
  ),
  candidates: const [],
  arrows: const [],
  layoutChecks: layoutChecks,
  context: const RunContext(
    faceId: 'wa-40',
    discipline: 'indoor',
    distanceM: 18,
    lineBreaker: true,
    knownHoleCoverage: 0,
    degradedToManual: false,
  ),
);

UploadScreenRequest _request(RunRecord record) => UploadScreenRequest(
  artifactBytes: Uint8List(0),
  artifactHash: 'artifact-hash',
  record: record,
  screenedAt: DateTime.utc(2026, 12, 26, 12),
);

void main() {
  late _FakePeople people;
  late EvidenceUploadScreener screener;

  setUp(() {
    people = _FakePeople();
    screener = EvidenceUploadScreener(people: people);
  });

  test('target evidence and no person passes', () async {
    final result = await screener.screen(_request(_record()));
    expect(result.verdict, RunUploadScreenVerdict.pass);
    expect(result.reasons, isEmpty);
    expect(result.personScore, 0);
    expect(people.calls, 1);
  });

  test('a person blocks with the detector score', () async {
    people.score = 0.91;
    final result = await screener.screen(_request(_record()));
    expect(result.verdict, RunUploadScreenVerdict.block);
    expect(result.reasons, [RunUploadScreenReason.personDetected]);
    expect(result.personScore, 0.91);
  });

  test('an ambiguous person score is uncertain, never a pass', () async {
    people.score = 0.10;
    final result = await screener.screen(_request(_record()));
    expect(result.verdict, RunUploadScreenVerdict.uncertain);
    expect(result.reasons, [RunUploadScreenReason.personUncertain]);
  });

  test('a layout contradiction blocks even without a person', () async {
    final result = await screener.screen(
      _request(
        _record(
          layoutChecks: const [
            RunLayoutCheck(
              spot: 0,
              verdict: RunLayoutCheckVerdict.mismatch,
              reason: 'not the selected target',
              unclassifiableShare: 0,
              measured: {},
            ),
          ],
        ),
      ),
    );
    expect(result.verdict, RunUploadScreenVerdict.block);
    expect(result.reasons, [RunUploadScreenReason.targetMismatch]);
  });

  test('missing target evidence is uncertain', () async {
    final result = await screener.screen(_request(_record(taps: const [])));
    expect(result.verdict, RunUploadScreenVerdict.uncertain);
    expect(result.reasons, [RunUploadScreenReason.targetEvidenceMissing]);
  });

  test('detector errors and malformed scores fail closed', () async {
    people.error = StateError('model unavailable');
    var result = await screener.screen(_request(_record()));
    expect(result.verdict, RunUploadScreenVerdict.uncertain);
    expect(result.reasons, [RunUploadScreenReason.screenerError]);
    expect(result.personScore, isNull);

    people.error = null;
    people.score = double.nan;
    result = await screener.screen(_request(_record()));
    expect(result.verdict, RunUploadScreenVerdict.uncertain);
    expect(result.reasons, [RunUploadScreenReason.screenerError]);
  });

  test('covers is tied to schema, screener version, and artifact', () async {
    final result = await screener.screen(_request(_record()));
    expect(screener.covers(result, artifactHash: 'artifact-hash'), isTrue);
    expect(screener.covers(result, artifactHash: 'other'), isFalse);
    expect(screener.covers(null, artifactHash: 'artifact-hash'), isFalse);

    final stale = RunUploadScreen(
      schemaVersion: RunUploadScreen.currentSchemaVersion,
      screenerVersion: 'old-model',
      artifactHash: 'artifact-hash',
      verdict: RunUploadScreenVerdict.pass,
      reasons: const [],
      screenedAt: DateTime.utc(2026, 12, 26),
    );
    expect(screener.covers(stale, artifactHash: 'artifact-hash'), isFalse);
  });

  test('release and dispose free the detector', () async {
    var disposed = false;
    people.onDispose = () => disposed = true;
    await screener.release();
    expect(people.releases, 1);
    await screener.dispose();
    expect(disposed, isTrue);
  });
}
