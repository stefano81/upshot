import 'package:flutter_test/flutter_test.dart';

import 'package:upshot/domain/holes.dart'
    show ArrowCandidate, ArrowHole, CandidateMatch;
import 'package:upshot/domain/rounds.dart' show face40Single;
import 'package:upshot/domain/session.dart' show ArrowSource, ScoredArrow;
import 'package:upshot/photos/run_record.dart';

void main() {
  test('free-practice context omits arrowsPerEnd and round-trips', () {
    const context = RunContext(
      faceId: 'wa-40cm-10zone',
      discipline: 'free',
      distanceM: 18,
      arrowsPerEnd: null,
      lineBreaker: true,
      knownHoleCoverage: 0,
      degradedToManual: false,
    );

    final json = context.toJson();
    expect(json.containsKey('arrowsPerEnd'), isFalse);
    expect(RunContext.fromJson(json).arrowsPerEnd, isNull);
  });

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
    expect(json.containsKey('consent'), isFalse);
    expect(json.containsKey('uploadedAt'), isFalse);
  });

  test('parses the DATA_SERVICE contract example', () {
    // The example record from docs/DATA_SERVICE.md — the fixture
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
      'layoutChecks': [
        {
          'spot': 0,
          'verdict': 'pass',
          'reason': 'all 4 boundaries within tolerance',
          'unclassifiableShare': 0.02,
          'measured': {'R': 0.2, 'B': 0.4, 'K': 0.6, 'W': 0.8},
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
      'consent': {'version': 1, 'consentedAt': '2026-12-16T18:00:00Z'},
    });

    expect(record.deviceId, '9a8b7c6d5e4f3a2b1c0d9e9f7a6b5c4d');
    expect(record.appVersion, '0.4.0+42');
    expect(record.consent!.version, 1);
    expect(record.consent!.consentedAt, DateTime.parse('2026-12-16T18:00:00Z'));
    expect(record.photo.artifactBytes, 283114);
    expect(record.calibration.mode, RunCalibrationMode.automatic);
    expect(record.calibration.taps, isEmpty);
    expect(record.layoutChecks, hasLength(1));
    expect(record.layoutChecks!.single.verdict, RunLayoutCheckVerdict.pass);
    expect(record.layoutChecks!.single.measured['K'], closeTo(0.6, 1e-9));
    expect(record.candidates.length, 4);
    expect(record.candidates.last.outcome, RunCandidateOutcome.dismissed);
    expect(record.arrows.first.candidateIndex, 1);
    expect(record.context.knownHoleCoverage, closeTo(0.33, 1e-9));

    // And it survives its own round trip.
    expect(RunRecord.fromJson(record.toJson()).toJson(), record.toJson());
  });

  test('the queue-local upload state round-trips but stays local', () {
    // The consent receipt and the queue markers ride the sidecar —
    // and the markers must round-trip so the queue resumes across
    // restarts.
    final record = RunRecord.fromJson(const {
      'schemaVersion': 1,
      'runId': '0f1e2d3c-4b5a-6978-8796-a5b4c3d2e1f0',
      'recordedAt': '2026-12-16T18:03:11Z',
      'engine': {'id': 'peak', 'paramsVersion': 1},
      'photo': {
        'contentHash':
            'a3f5d1e0b2c445f6789a0123456789abcdef0123456789abcdef0123456789ab',
        'width': 2048,
        'height': 1536,
      },
      'calibration': {
        'mode': 'manual',
        'taps': [],
        'homography': [1, 0, 0, 0, 1, 0, 0, 0, 1],
        'autoAttempted': false,
        'autoFailed': false,
        'failureReason': null,
        'redone': false,
      },
      'candidates': [],
      'arrows': [],
      'context': {
        'faceId': 'wa-40cm-10zone',
        'discipline': 'indoor',
        'distanceM': 18,
        'arrowsPerEnd': 3,
        'lineBreaker': true,
        'knownHoleCoverage': 0,
        'degradedToManual': false,
      },
      'uploadAttempts': 2,
      'uploadedAt': '2026-12-16T19:00:00Z',
      'uploadNotBefore': '2026-12-16T19:05:00Z',
    });
    expect(record.uploadAttempts, 2);
    expect(record.uploadedAt, DateTime.parse('2026-12-16T19:00:00Z'));
    expect(record.uploadNotBefore, DateTime.parse('2026-12-16T19:05:00Z'));
    final json = record.toJson();
    expect(json['uploadAttempts'], 2);
    expect(RunRecord.fromJson(Map<String, Object?>.from(json)).toJson(), json);
  });

  test('upload-screen state round-trips and stays optional', () {
    final json = _minimalJson()
      ..['uploadScreen'] = {
        'schemaVersion': 1,
        'screenerVersion': 'test-v1',
        'artifactHash': 'artifact-hash',
        'verdict': 'block',
        'reasons': ['personDetected'],
        'screenedAt': '2026-12-26T10:00:00.000Z',
        'personScore': 0.91,
      };
    final record = RunRecord.fromJson(json);
    expect(record.uploadScreen?.verdict, RunUploadScreenVerdict.block);
    expect(record.uploadScreen?.reasons, [
      RunUploadScreenReason.personDetected,
    ]);
    expect(record.toJson()['uploadScreen'], json['uploadScreen']);

    // Pre-#121 sidecars have no such field and stay valid.
    final old = RunRecord.fromJson(_minimalJson());
    expect(old.uploadScreen, isNull);
  });

  test('rejects an unknown upload-screen schema', () {
    final json = _minimalJson()
      ..['uploadScreen'] = {
        'schemaVersion': 99,
        'screenerVersion': 'test-v1',
        'artifactHash': 'artifact-hash',
        'verdict': 'pass',
        'reasons': [],
        'screenedAt': '2026-12-26T10:00:00.000Z',
      };
    expect(() => RunRecord.fromJson(json), throwsFormatException);
  });

  test('rejects unknown schema versions', () {
    final minimal = _minimalJson()..['schemaVersion'] = 2;
    expect(() => RunRecord.fromJson(minimal), throwsFormatException);
  });

  test('rejects unknown outcome names', () {
    final minimal = _minimalJson();
    ((minimal['candidates'] as List).first as Map)['outcome'] = 'vibes';
    expect(() => RunRecord.fromJson(minimal), throwsFormatException);
  });

  test('layout checks round-trip, and stay absent on old records', () {
    final record = _build(
      const [],
      layoutChecks: [
        const RunLayoutCheck(
          spot: 0,
          verdict: RunLayoutCheckVerdict.pass,
          reason: 'all 4 boundaries within tolerance',
          unclassifiableShare: 0.02,
          measured: {'R': 0.2, 'B': 0.4, 'K': 0.6, 'W': 0.8},
        ),
        const RunLayoutCheck(
          spot: 2,
          verdict: RunLayoutCheckVerdict.skipped,
          reason: 'not the metric color family (maxValue 6)',
          unclassifiableShare: 0,
          measured: {},
        ),
      ],
    );
    final json = record.toJson();
    expect(json.containsKey('layoutChecks'), isTrue);
    expect(RunRecord.fromJson(json).toJson(), json);

    final reparsed = RunRecord.fromJson(json).layoutChecks!;
    expect(reparsed, hasLength(2));
    expect(reparsed[0].spot, 0);
    expect(reparsed[0].verdict, RunLayoutCheckVerdict.pass);
    expect(reparsed[0].measured.keys, unorderedEquals(['R', 'B', 'K', 'W']));
    expect(reparsed[0].measured['R'], closeTo(0.2, 1e-9));
    expect(reparsed[0].unclassifiableShare, closeTo(0.02, 1e-9));
    expect(reparsed[1].spot, 2);
    expect(reparsed[1].verdict, RunLayoutCheckVerdict.skipped);
    expect(reparsed[1].measured, isEmpty);

    // The v1 compatibility half: a record written before the field
    // parses unchanged, with the checks reading null — and a run
    // that produced no checks serializes no field.
    expect(RunRecord.fromJson(_minimalJson()).layoutChecks, isNull);
    expect(_build(const []).toJson().containsKey('layoutChecks'), isFalse);
  });

  test('rejects unknown layout-check verdicts', () {
    final json = _minimalJson();
    json['layoutChecks'] = [
      {
        'spot': 0,
        'verdict': 'vibes',
        'reason': 'r',
        'unclassifiableShare': 0,
        'measured': const <String, Object?>{},
      },
    ];
    expect(() => RunRecord.fromJson(json), throwsFormatException);
  });

  test('the target selection round-trips, and stays absent on old records', () {
    final record = _build(
      const [],
      selection: const RunSelection(
        candidates: [
          RunSelectionCandidate(
            x: 250,
            y: 329,
            radius: 163.4,
            source: 'rimContour',
            typeScore: 0.0,
          ),
          RunSelectionCandidate(
            x: 924,
            y: 399,
            radius: 75,
            source: 'rimContour',
            typeScore: 1.0,
          ),
        ],
        winner: 1,
        margin: 1.0,
        ambiguous: false,
        relaxed: false,
      ),
    );
    final json = record.toJson();
    expect(json.containsKey('selection'), isTrue);
    expect(RunRecord.fromJson(json).toJson(), json);

    final reparsed = RunRecord.fromJson(json).selection!;
    expect(reparsed.candidates, hasLength(2));
    expect(reparsed.candidates.first.typeScore, closeTo(0.0, 1e-9));
    expect(reparsed.candidates.last.source, 'rimContour');
    expect(reparsed.winner, 1);
    expect(reparsed.margin, closeTo(1.0, 1e-9));
    expect(reparsed.relaxed, isFalse);
    expect(reparsed.userPick, isNull);

    // The user's pick rides when the ambiguity question answered.
    final picked = RunRecord.fromJson(
      Map<String, Object?>.from(
        _build(
          const [],
          selection: const RunSelection(
            candidates: [
              RunSelectionCandidate(
                x: 430,
                y: 400,
                radius: 75,
                source: 'rimContour',
                typeScore: 1.0,
              ),
              RunSelectionCandidate(
                x: 870,
                y: 400,
                radius: 75,
                source: 'rimContour',
                typeScore: 1.0,
              ),
            ],
            winner: 0,
            margin: 0,
            ambiguous: true,
            relaxed: false,
            userPick: 1,
          ),
        ).toJson(),
      ),
    );
    expect(picked.selection!.ambiguous, isTrue);
    expect(picked.selection!.userPick, 1);

    // The v1 compatibility half: a record written before the field
    // parses unchanged, the selection reading null — and a run
    // without one serializes no field.
    expect(RunRecord.fromJson(_minimalJson()).selection, isNull);
    expect(_build(const []).toJson().containsKey('selection'), isFalse);
  });

  group('buildRunRecord outcome derivation', () {
    test('an arrow on a new candidate accepts it and links back', () {
      final record = _build([_match(0.3, -0.2)], arrows: [_arrow(0.3, -0.2)]);
      expect(record.candidates.single.outcome, RunCandidateOutcome.accepted);
      expect(record.arrows.single.candidateIndex, 0);
    });

    test('an arrow on a known-hole match promotes it', () {
      final record = _build(
        [
          _match(
            0.3,
            -0.2,
            knownHole: const ArrowHole(spot: 0, x: 0.3, y: -0.2, value: 9),
          ),
        ],
        arrows: [_arrow(0.3, -0.2)],
      );
      expect(record.candidates.single.outcome, RunCandidateOutcome.promoted);
      expect(record.arrows.single.candidateIndex, 0);
    });

    test('a known-hole match left dimmed is known', () {
      final record = _build([
        _match(
          0.3,
          -0.2,
          knownHole: const ArrowHole(spot: 0, x: 0.3, y: -0.2, value: 9),
        ),
      ]);
      expect(record.candidates.single.outcome, RunCandidateOutcome.known);
    });

    test(
      'an arrow correcting a candidate marks it moved with the final position',
      () {
        final record = _build(
          [_match(0.3, -0.2)],
          arrows: [_arrow(0.3 + 1.5 * _tolerance, -0.2)],
        );
        final candidate = record.candidates.single;
        expect(candidate.outcome, RunCandidateOutcome.moved);
        expect(candidate.finalX, closeTo(0.3 + 1.5 * _tolerance, 1e-9));
        expect(candidate.finalY, closeTo(-0.2, 1e-9));
        // The correcting arrow still links to the candidate it fixed.
        expect(record.arrows.single.candidateIndex, 0);
      },
    );

    test('a dismissed candidate stays dismissed', () {
      final match = _match(0.3, -0.2);
      final record = _build(
        [match],
        dismissed: {match.candidate},
        arrows: [_arrow(0.3, -0.2)],
      );
      expect(record.candidates.single.outcome, RunCandidateOutcome.dismissed);
    });

    test(
      'an unconsumed candidate is untouched at completion, pending early',
      () {
        final untouched = _build([_match(0.3, -0.2)], endCompleted: true);
        expect(
          untouched.candidates.single.outcome,
          RunCandidateOutcome.untouched,
        );

        final pending = _build([_match(0.3, -0.2)], endCompleted: false);
        expect(pending.candidates.single.outcome, RunCandidateOutcome.pending);
      },
    );

    test('an arrow far from every candidate is a miss', () {
      final record = _build(
        [_match(0.3, -0.2)],
        arrows: [_arrow(0.3 + 5 * _tolerance, -0.2)],
      );
      expect(record.candidates.single.outcome, RunCandidateOutcome.untouched);
      expect(record.arrows.single.candidateIndex, isNull);
    });

    test('known-hole coverage is the matched fraction', () {
      final record = _build([
        _match(0.1, 0),
        _match(
          0.2,
          0,
          knownHole: const ArrowHole(spot: 0, x: 0.2, y: 0, value: 9),
        ),
      ]);
      expect(record.context.knownHoleCoverage, closeTo(0.5, 1e-9));
    });

    test('arrows on another spot do not consume candidates', () {
      final record = _build(
        [_match(0.3, -0.2)],
        arrows: [_arrow(0.3, -0.2, spot: 1)],
      );
      expect(record.candidates.single.outcome, RunCandidateOutcome.untouched);
      expect(record.arrows.single.candidateIndex, isNull);
    });

    test('two arrows on one hole both link to the candidate', () {
      final record = _build(
        [_match(0.3, -0.2)],
        arrows: [_arrow(0.3, -0.2), _arrow(0.3 + 0.5 * _tolerance, -0.2)],
      );
      expect(record.candidates.single.outcome, RunCandidateOutcome.accepted);
      expect(record.arrows[0].candidateIndex, 0);
      expect(record.arrows[1].candidateIndex, 0);
    });

    test('unpositioned arrows are not recorded as geometry', () {
      final record = _build(
        [_match(0.3, -0.2)],
        arrows: [const ScoredArrow(value: 7, source: ArrowSource.manual)],
      );
      expect(record.arrows, isEmpty);
      expect(record.candidates.single.outcome, RunCandidateOutcome.untouched);
    });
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

/// Shared scaffolding for the outcome-derivation tests: the face's
/// hole tolerance is 0.0465 face units, so "near" and "corrected"
/// distances are expressed in multiples of it.
const _tolerance = 0.0465;

const _calibration = RunCalibration(
  mode: RunCalibrationMode.manual,
  taps: [],
  homography: [1, 0, 0, 0, 1, 0, 0, 0, 1],
  autoAttempted: false,
  autoFailed: false,
  redone: false,
);

CandidateMatch _match(
  double x,
  double y, {
  ArrowHole? knownHole,
  double confidence = 0.8,
}) => CandidateMatch(
  candidate: ArrowCandidate(spot: 0, x: x, y: y, confidence: confidence),
  knownHole: knownHole,
);

ScoredArrow _arrow(double x, double y, {int spot = 0}) => ScoredArrow(
  value: 9,
  spot: spot,
  x: x,
  y: y,
  source: ArrowSource.recognized,
);

RunRecord _build(
  List<CandidateMatch> matches, {
  Set<ArrowCandidate> dismissed = const {},
  List<ScoredArrow> arrows = const [],
  bool endCompleted = true,
  List<RunLayoutCheck>? layoutChecks,
  RunSelection? selection,
}) => buildRunRecord(
  runId: 'r',
  recordedAt: DateTime.utc(2026, 12, 17),
  engineId: 'peak',
  engineParamsVersion: 1,
  photoContentHash: 'h',
  photoWidth: 100,
  photoHeight: 100,
  calibration: _calibration,
  matches: matches,
  dismissed: dismissed,
  arrows: arrows,
  endCompleted: endCompleted,
  degradedToManual: false,
  layoutChecks: layoutChecks,
  selection: selection,
  face: face40Single,
  discipline: 'indoor',
  distanceM: 18,
  arrowsPerEnd: 3,
  lineBreaker: true,
);
