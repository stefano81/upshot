import 'package:flutter_test/flutter_test.dart';

import 'package:archery_scorer/domain/session.dart' show ArrowSource;
import 'package:archery_scorer/photos/run_record.dart';

void main() {
  test('round-trips a full record through JSON', () {
    final record = RunRecord(
      runId: '0f1e2d3c-4b5a-6978-8796-a5b4c3d2e1f0',
      recordedAt: DateTime.utc(2026, 12, 17, 18, 3, 11),
      engine: const RunEngine(id: 'peak', paramsVersion: 1),
      photo: const RunPhoto(contentHash: 'abc', width: 1600, height: 1200),
      calibration: RunCalibration(
        mode: RunCalibrationMode.manual,
        taps: const [(100.5, 20.25), (300, 150), (100, 280), (-40, 150)],
        homography: const [1.02, 0.01, -12.4, -0.02, 0.98, 8.1, 0, 0, 1],
        autoAttempted: true,
        autoFailed: true,
        failureReason: 'Automatic calibration failed',
        redone: true,
      ),
      candidates: const [
        RunCandidate(
          x: 0.12,
          y: -0.31,
          spot: 0,
          confidence: 0.91,
          outcome: RunCandidateOutcome.known,
        ),
        RunCandidate(
          x: 0.44,
          y: 0.02,
          spot: 0,
          confidence: 0.88,
          outcome: RunCandidateOutcome.accepted,
        ),
        RunCandidate(
          x: -0.22,
          y: 0.15,
          spot: 0,
          confidence: 0.74,
          outcome: RunCandidateOutcome.moved,
          finalX: -0.24,
          finalY: 0.18,
        ),
        RunCandidate(
          x: 0.83,
          y: -0.9,
          spot: 0,
          confidence: 0.31,
          outcome: RunCandidateOutcome.dismissed,
        ),
        RunCandidate(
          x: -0.5,
          y: 0.5,
          spot: 0,
          confidence: 0.6,
          outcome: RunCandidateOutcome.promoted,
        ),
        RunCandidate(
          x: 0.05,
          y: -0.4,
          spot: 0,
          confidence: 0.55,
          outcome: RunCandidateOutcome.untouched,
        ),
        RunCandidate(
          x: -0.05,
          y: 0.4,
          spot: 0,
          confidence: 0.5,
          outcome: RunCandidateOutcome.pending,
        ),
      ],
      arrows: const [
        RunArrow(
          x: 0.44,
          y: 0.02,
          spot: 0,
          value: 9,
          isX: false,
          source: ArrowSource.recognized,
          candidateIndex: 1,
        ),
        RunArrow(
          x: -0.24,
          y: 0.18,
          spot: 0,
          value: 7,
          isX: false,
          source: ArrowSource.corrected,
          candidateIndex: 2,
        ),
        RunArrow(
          x: 0.05,
          y: 0.51,
          spot: 0,
          value: 5,
          isX: false,
          source: ArrowSource.corrected,
        ),
      ],
      context: const RunContext(
        faceId: 'wa-40cm-10zone',
        discipline: 'indoor',
        distanceM: 18,
        arrowsPerEnd: 6,
        lineBreaker: true,
        sessionId: 'session-1',
        endId: 'end-1',
        isPractice: false,
        isNewFace: true,
        knownHoleCoverage: 0.33,
        degradedToManual: false,
      ),
    );

    final json = record.toJson();
    final reparsed = RunRecord.fromJson(json);

    expect(reparsed.toJson(), json);
    expect(reparsed.candidates[2].outcome, RunCandidateOutcome.moved);
    expect(reparsed.candidates[2].finalX, closeTo(-0.24, 1e-9));
    expect(reparsed.arrows[2].candidateIndex, isNull);
    expect(reparsed.context.isNewFace, isTrue);
    // M0 locals stay out of the JSON until the upload path fills
    // them.
    expect(json.containsKey('deviceId'), isFalse);
    expect(json.containsKey('appVersion'), isFalse);
  });

  test('parses the WORKER_DESIGN contract example', () {
    // The example record from docs/WORKER_DESIGN.md — the fixture
    // that keeps this model and the future zod schema honest.
    final record = RunRecord.fromJson(const {
      'schemaVersion': 1,
      'runId': '0f1e2d3c-4b5a-6978-8796-a5b4c3d2e1f0',
      'recordedAt': '2026-12-16T18:03:11Z',
      'deviceId': '9a8b7c6d5e4f3a2b1c0d9e9f7a6b5c4d',
      'appVersion': '0.4.0+42',
      'engine': {'id': 'openCv', 'paramsVersion': 3},
      'photo': {
        'contentHash': 'sha256 of the stored photo (sidecar key)',
        'width': 2048,
        'height': 1536,
        'artifactHash': 'sha256 of the uploaded jpg',
        'artifactWidth': 1024,
        'artifactHeight': 768,
        'artifactBytes': 283114,
      },
      'calibration': {
        'mode': 'automatic',
        'taps': [],
        'homography': [1.02, 0.01, -12.4, -0.02, 0.98, 8.1, 0.0, 0.0, 1.0],
        'autoAttempted': true,
        'autoFailed': false,
        'failureReason': null,
        'redone': false,
      },
      'candidates': [
        {
          'x': 0.12,
          'y': -0.31,
          'spot': 0,
          'confidence': 0.91,
          'outcome': 'known',
        },
        {
          'x': 0.44,
          'y': 0.02,
          'spot': 0,
          'confidence': 0.88,
          'outcome': 'untouched',
        },
        {
          'x': -0.22,
          'y': 0.15,
          'spot': 0,
          'confidence': 0.74,
          'outcome': 'moved',
          'finalX': -0.24,
          'finalY': 0.18,
        },
        {
          'x': 0.83,
          'y': -0.9,
          'spot': 0,
          'confidence': 0.31,
          'outcome': 'dismissed',
        },
      ],
      'arrows': [
        {
          'x': 0.44,
          'y': 0.02,
          'spot': 0,
          'value': 9,
          'isX': false,
          'source': 'recognized',
          'candidateIndex': 1,
        },
        {
          'x': -0.24,
          'y': 0.18,
          'spot': 0,
          'value': 7,
          'isX': false,
          'source': 'corrected',
          'candidateIndex': 2,
        },
        {
          'x': 0.05,
          'y': 0.51,
          'spot': 0,
          'value': 5,
          'isX': false,
          'source': 'corrected',
          'candidateIndex': null,
        },
      ],
      'context': {
        'faceId': 'wa-40cm-10zone',
        'discipline': 'indoor',
        'distanceM': 18,
        'arrowsPerEnd': 6,
        'lineBreaker': true,
        'sessionId': '…',
        'endId': '…',
        'isPractice': false,
        'isNewFace': false,
        'knownHoleCoverage': 0.33,
        'degradedToManual': false,
      },
    });

    expect(record.deviceId, '9a8b7c6d5e4f3a2b1c0d9e9f7a6b5c4d');
    expect(record.appVersion, '0.4.0+42');
    expect(record.photo.artifactBytes, 283114);
    expect(record.calibration.mode, RunCalibrationMode.automatic);
    expect(record.calibration.taps, isEmpty);
    expect(record.candidates.length, 4);
    expect(record.candidates.last.outcome, RunCandidateOutcome.dismissed);
    expect(record.arrows.first.candidateIndex, 1);
    expect(record.context.knownHoleCoverage, closeTo(0.33, 1e-9));

    // And it survives its own round trip.
    expect(RunRecord.fromJson(record.toJson()).toJson(), record.toJson());
  });

  test('rejects unknown schema versions', () {
    final minimal = _minimalJson()..['schemaVersion'] = 2;
    expect(() => RunRecord.fromJson(minimal), throwsFormatException);
  });

  test('rejects unknown outcome names', () {
    final minimal = _minimalJson();
    (minimal['candidates'] as List).first['outcome'] = 'vibes';
    expect(() => RunRecord.fromJson(minimal), throwsFormatException);
  });
}

Map<String, Object?> _minimalJson() => {
  'schemaVersion': 1,
  'runId': 'r',
  'recordedAt': '2026-12-17T00:00:00Z',
  'engine': {'id': 'peak', 'paramsVersion': 1},
  'photo': {'contentHash': 'h', 'width': 10, 'height': 10},
  'calibration': {
    'mode': 'manual',
    'taps': [],
    'homography': [1, 0, 0, 0, 1, 0, 0, 0, 1],
    'autoAttempted': false,
    'autoFailed': false,
    'redone': false,
  },
  'candidates': [
    {'x': 0, 'y': 0, 'spot': 0, 'confidence': 1, 'outcome': 'pending'},
  ],
  'arrows': [],
  'context': {
    'faceId': 'f',
    'discipline': 'indoor',
    'distanceM': 18,
    'arrowsPerEnd': 3,
    'lineBreaker': true,
    'knownHoleCoverage': 0,
    'degradedToManual': false,
  },
};
