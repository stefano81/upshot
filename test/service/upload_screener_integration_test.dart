/// On-device measurement for #121 over non-private fixtures only.
/// The model and the person/unrelated images never leave the test
/// process; no debug photos are used here.
library;

import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:upshot/photos/photo_processing.dart';
import 'package:upshot/photos/run_record.dart';
import 'package:upshot/service/upload_screener.dart';

RunRecord _record({
  List<(double, double)> taps = const [
    (100, 0),
    (200, 100),
    (100, 200),
    (0, 100),
  ],
}) => RunRecord(
  runId: 'fixture-run',
  recordedAt: DateTime.utc(2026, 12, 26),
  engine: const RunEngine(id: 'peak', paramsVersion: 1),
  photo: const RunPhoto(contentHash: 'fixture', width: 1024, height: 1024),
  calibration: RunCalibration(
    mode: RunCalibrationMode.manual,
    taps: taps,
    homography: const [1, 0, 0, 0, 1, 0, 0, 0, 1],
    autoAttempted: false,
    autoFailed: false,
    redone: false,
  ),
  candidates: const [],
  arrows: const [],
  context: const RunContext(
    faceId: 'wa-40',
    discipline: 'indoor',
    distanceM: 18,
    lineBreaker: true,
    knownHoleCoverage: 0,
    degradedToManual: false,
  ),
);

/// A synthetic WA-style face: non-private by construction.
img.Image _target() {
  final image = img.Image(width: 1024, height: 1024);
  img.fill(image, color: img.ColorRgb8(210, 210, 205));
  const center = 512;
  final rings = <(int, List<int>)>[
    (430, [245, 245, 240]),
    (350, [30, 30, 30]),
    (270, [60, 140, 200]),
    (190, [210, 50, 50]),
    (110, [245, 210, 40]),
    (38, [245, 210, 40]),
  ];
  for (final (radius, color) in rings) {
    img.fillCircle(
      image,
      x: center,
      y: center,
      radius: radius,
      color: img.ColorRgb8(color[0], color[1], color[2]),
    );
  }
  for (var i = 0; i < 12; i++) {
    final angle = i * math.pi / 6;
    img.fillCircle(
      image,
      x: (center + math.cos(angle) * 230).round(),
      y: (center + math.sin(angle) * 230).round(),
      radius: 7,
      color: img.ColorRgb8(15, 15, 15),
    );
  }
  return image;
}

Future<List<int>> _artifact(List<int> source) async =>
    processArtifact(Uint8List.fromList(source), maxDimension: 1024).bytes;

Future<RunUploadScreen> _screen(
  UploadScreener screener,
  List<int> source,
  RunRecord record,
) async {
  final artifact = await _artifact(source);
  return screener.screen(
    UploadScreenRequest(
      artifactBytes: Uint8List.fromList(artifact),
      artifactHash: 'fixture-artifact',
      record: record,
      screenedAt: DateTime.utc(2026, 12, 26),
    ),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late EvidenceUploadScreener screener;

  setUpAll(() {
    screener = EvidenceUploadScreener(
      people: EfficientDetPersonPresenceDetector(),
    );
  });
  tearDownAll(() => screener.dispose());

  test('target-only fixture passes with a low person score', () async {
    final result = await _screen(
      screener,
      img.encodeJpg(_target(), quality: 90),
      _record(),
    );
    stdout.writeln(
      'target-only: ${result.verdict.name} '
      'person=${result.personScore?.toStringAsFixed(4)}',
    );
    expect(result.verdict, RunUploadScreenVerdict.pass);
    expect(result.personScore, lessThan(0.05));
  });

  test('person-present fixture blocks', () async {
    final source = await File('test/fixtures/screening/person.jpg')
        .readAsBytes();
    final result = await _screen(screener, source, _record());
    stdout.writeln(
      'person-present: ${result.verdict.name} '
      'person=${result.personScore?.toStringAsFixed(4)}',
    );
    expect(result.verdict, RunUploadScreenVerdict.block);
    expect(result.reasons, contains(RunUploadScreenReason.personDetected));
  });

  test('a valid target and a bystander in one photo blocks', () async {
    final target = _target();
    final person = img.decodeImage(
      await File('test/fixtures/screening/person.jpg').readAsBytes(),
    )!;
    final composite = img.Image(width: 1024, height: 1024);
    img.fill(composite, color: img.ColorRgb8(220, 220, 220));
    img.compositeImage(
      composite,
      target,
      dstX: 0,
      dstY: 128,
      dstW: 620,
      dstH: 768,
    );
    img.compositeImage(
      composite,
      person,
      dstX: 600,
      dstY: 100,
      dstW: 424,
      dstH: 824,
    );
    final result = await _screen(
      screener,
      img.encodeJpg(composite, quality: 90),
      _record(),
    );
    stdout.writeln(
      'target+person: ${result.verdict.name} '
      'person=${result.personScore?.toStringAsFixed(4)}',
    );
    expect(result.verdict, RunUploadScreenVerdict.block);
    expect(result.reasons, contains(RunUploadScreenReason.personDetected));
  });

  test('an unrelated image without target evidence is not a pass', () async {
    final source = await File('test/fixtures/screening/unrelated.jpg')
        .readAsBytes();
    final result = await _screen(screener, source, _record(taps: const []));
    stdout.writeln(
      'unrelated: ${result.verdict.name} '
      'person=${result.personScore?.toStringAsFixed(4)}',
    );
    expect(result.verdict, RunUploadScreenVerdict.uncertain);
    expect(
      result.reasons,
      contains(RunUploadScreenReason.targetEvidenceMissing),
    );
  });
}
