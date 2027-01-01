/// Local Task A engine comparison on pre-rectified, annotated spots.
///
/// The pack is produced by the training-side annotation adapter: each
/// item is one 512×512 rectified spot plus its direct hole centers.
/// This harness runs Peak, the bundled AI (ai-current at CURRENT_THRESHOLD,
/// ai-production at the face policy), the candidate AI, and both
/// Hybrids on exactly those pixels, then scores candidates against the
/// same holes with the Python harness's greedy one-to-one match.
///
/// Usage:
/// ```
/// flutter test tool/hybrid_eval_test.dart \
///   --dart-define=PACK=debug_out/annotation/<pack>/manifest.json \
///   --dart-define=CANDIDATE=debug_out/<run>/student.litert
/// ```
///
/// Optional defines: TTA_THRESHOLDS (adds single-pass and 4-rotation
/// arms of the bundled model, e.g. 0.15,0.20,0.25),
/// CANDIDATE_THRESHOLDS (default 0.25,0.30,0.35),
/// CANDIDATE_INPUT (the candidate artifact's input side, default 512),
/// CURRENT_THRESHOLD (0.20), MATCH_PX (12), OUT (debug_out/hybrid-eval).
library;

// ignore_for_file: avoid_print

import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;

import 'package:upshot/domain/rounds.dart';
import 'package:upshot/domain/target_face.dart';
import 'package:upshot/recognition/engine.dart';
import 'package:upshot/recognition/hybrid_engine.dart';
import 'package:upshot/recognition/learned_engine.dart';
import 'package:upshot/recognition/learned_inference.dart';
import 'package:upshot/recognition/peak_engine.dart';

const _packArg = String.fromEnvironment('PACK');
const _candidateArg = String.fromEnvironment('CANDIDATE');
const _candidateInputArg = String.fromEnvironment(
  'CANDIDATE_INPUT',
  defaultValue: '512',
);
const _candidateThresholdsArg = String.fromEnvironment(
  'CANDIDATE_THRESHOLDS',
  defaultValue: '0.25,0.30,0.35',
);
const _currentThresholdArg = String.fromEnvironment(
  'CURRENT_THRESHOLD',
  defaultValue: '0.20',
);
const _policyFullArg = String.fromEnvironment(
  'POLICY_FULL',
  defaultValue: '0.25',
);
const _ttaThresholdsArg = String.fromEnvironment('TTA_THRESHOLDS');
const _policySpotArg = String.fromEnvironment(
  'POLICY_SPOT',
  defaultValue: '0.35',
);
const _matchPxArg = String.fromEnvironment('MATCH_PX', defaultValue: '12');
const _outArg = String.fromEnvironment(
  'OUT',
  defaultValue: 'debug_out/hybrid-eval',
);

class _Point {
  const _Point(this.x, this.y);
  final double x;
  final double y;
}

class _Counts {
  int tp = 0;
  int fp = 0;
  int fn = 0;
  final distances = <double>[];

  void add(_Counts other) {
    tp += other.tp;
    fp += other.fp;
    fn += other.fn;
    distances.addAll(other.distances);
  }

  double get precision => tp / math.max(tp + fp, 1);
  double get recall => tp / math.max(tp + fn, 1);
  double get f1 => 2 * precision * recall / math.max(precision + recall, 1e-8);
  double get localizationPx => distances.isEmpty
      ? 0
      : distances.reduce((a, b) => a + b) / distances.length;

  Map<String, Object?> toJson() => {
    'tp': tp,
    'fp': fp,
    'fn': fn,
    'precision': precision,
    'recall': recall,
    'f1': f1,
    'localization_px': distances.isEmpty ? null : localizationPx,
  };
}

_Point _holePoint(Object? raw, int width, int height) {
  final hole = (raw as List).cast<num>();
  return _Point(
    2 * hole[0].toDouble() / (width - 1) - 1,
    2 * hole[1].toDouble() / (height - 1) - 1,
  );
}

/// The Python harness's greedy one-to-one match: all pairs within the
/// tolerance, ascending distance, each truth and prediction used once.
_Counts _match(
  List<_Point> predictions,
  List<_Point> truth,
  double tolerance, {
  double distanceScale = 1,
}) {
  final pairs = <(int, int, double)>[];
  for (var pi = 0; pi < predictions.length; pi++) {
    for (var ti = 0; ti < truth.length; ti++) {
      final dx = predictions[pi].x - truth[ti].x;
      final dy = predictions[pi].y - truth[ti].y;
      final distance = math.sqrt(dx * dx + dy * dy);
      if (distance <= tolerance) pairs.add((pi, ti, distance));
    }
  }
  pairs.sort((a, b) => a.$3.compareTo(b.$3));
  final usedPredictions = List<bool>.filled(predictions.length, false);
  final usedTruth = List<bool>.filled(truth.length, false);
  final counts = _Counts();
  for (final (pi, ti, distance) in pairs) {
    if (usedPredictions[pi] || usedTruth[ti]) continue;
    usedPredictions[pi] = true;
    usedTruth[ti] = true;
    counts.tp++;
    counts.distances.add(distance * distanceScale);
  }
  counts.fp = predictions.length - counts.tp;
  counts.fn = truth.length - counts.tp;
  return counts;
}

/// The AI engine behind only the hybrid's duplicate suppression: the
/// hybrid merge with an empty Peak list. Historical arm name: since
/// [LearnedArrowEngine.detectArrows] applies the 5 mm suppression
/// itself, this wrapper is now a no-op pass-through and its counts
/// equal the plain AI arm by construction.
class _NmsEngine implements ArrowRecognitionEngine, ReleasableEngine {
  const _NmsEngine(this.inner);

  final ArrowRecognitionEngine inner;

  @override
  RecognitionEngineId get id => inner.id;

  @override
  void release() => releaseEngine(inner);

  @override
  Future<List<ArrowCandidate>> detectArrows(
    RecognitionImage recognition,
  ) async => mergeHybridCandidates(
    primary: await inner.detectArrows(recognition),
    secondary: const [],
    face: recognition.face,
  );
}

/// The candidate's face-dependent operating point: full-size faces
/// use one threshold, 20 cm five-ring spots another.
///
/// Both fixed-threshold engines and their inferences are built once:
/// rebuilding a [LearnedInference] per call stranded a compiled native
/// session after every face.
class _PolicyEngine implements ArrowRecognitionEngine, ReleasableEngine {
  _PolicyEngine({
    required Uint8List bytes,
    required double fullThreshold,
    required double spotThreshold,
    int inputSize = 512,
    this.hybrid = false,
  }) : _full = _policyNet(bytes, fullThreshold, inputSize),
       _spot = _policyNet(bytes, spotThreshold, inputSize);

  static LearnedArrowEngine _policyNet(
    Uint8List bytes,
    double threshold,
    int inputSize,
  ) {
    final inference = learnedInference(bytes);
    return LearnedArrowEngine(
      inference: inference.call,
      inputSize: inputSize,
      peakThreshold: threshold,
      releaseInference: inference.close,
    );
  }

  final LearnedArrowEngine _full;
  final LearnedArrowEngine _spot;
  final bool hybrid;

  @override
  RecognitionEngineId get id =>
      hybrid ? RecognitionEngineId.hybrid : RecognitionEngineId.learned;

  @override
  void release() {
    _full.release();
    _spot.release();
  }

  @override
  Future<List<ArrowCandidate>> detectArrows(RecognitionImage recognition) {
    final face = recognition.face;
    final isSpot = face.diameterCm == 20 && face.zoneCount == 5;
    final ai = isSpot ? _spot : _full;
    if (!hybrid) return ai.detectArrows(recognition);
    return HybridArrowEngine(
      primary: const PeakEngine(),
      secondary: ai,
    ).detectArrows(recognition);
  }
}

TargetFace _faceFor(String faceType) =>
    faceType.contains('single') ? face40Single : face40Triple;

Future<void> main() async {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('Task A engine comparison on the annotated pack', () async {
    if (_packArg.isEmpty || _candidateArg.isEmpty) {
      throw ArgumentError('PACK and CANDIDATE are required');
    }
    if (!liteRtAvailable) {
      throw StateError('the LiteRT native library is unavailable');
    }
    final packFile = File(_packArg);
    final pack =
        json.decode(packFile.readAsStringSync()) as Map<String, dynamic>;
    final items = (pack['items'] as List).cast<Map<String, dynamic>>();
    final packDir = packFile.parent;
    final matchPx = double.parse(_matchPxArg);
    final currentThreshold = double.parse(_currentThresholdArg);
    final candidateThresholds = _candidateThresholdsArg
        .split(',')
        .map(double.parse)
        .toList();
    final policyFull = double.parse(_policyFullArg);
    final policySpot = double.parse(_policySpotArg);

    Future<Uint8List> asset(String name) async {
      final data = await rootBundle.load(name);
      return data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
    }

    final currentBytes = await asset(learnedModelAsset);
    final currentSpotBytes = await asset(learnedSpotModelAsset);
    // The bundled engine as the app builds it: full-size faces on the
    // 1024 artifact, 20 cm spots on the 512 one. Both inferences are
    // released when the run ends (releaseEngine in the finally below).
    LearnedArrowEngine bundled({double? threshold, int rotations = 1}) {
      final full = learnedInference(currentBytes);
      final spot = learnedInference(currentSpotBytes);
      return LearnedArrowEngine(
        inference: full.call,
        inputSize: learnedModelInputSize,
        spotInference: spot.call,
        spotInputSize: learnedSpotModelInputSize,
        peakThreshold: threshold,
        rotations: rotations,
        releaseInference: full.close,
        releaseSpotInference: spot.close,
      );
    }

    final candidateBytes = File(_candidateArg).readAsBytesSync();

    final candidateInput = int.parse(_candidateInputArg);
    ArrowRecognitionEngine ai(
      Uint8List bytes,
      double threshold, {
      int size = 512,
    }) {
      final inference = learnedInference(bytes);
      return LearnedArrowEngine(
        inference: inference.call,
        inputSize: size,
        peakThreshold: threshold,
        releaseInference: inference.close,
      );
    }

    ArrowRecognitionEngine hybrid(
      ArrowRecognitionEngine primary,
      ArrowRecognitionEngine secondary,
    ) => HybridArrowEngine(primary: primary, secondary: secondary);

    final currentAi = bundled(threshold: currentThreshold);
    final engines = <String, ArrowRecognitionEngine>{
      'peak': const PeakEngine(),
      'ai-current': currentAi,
      'ai-production': bundled(),
      'ai-nms-current': _NmsEngine(currentAi),
      'hybrid-current': hybrid(const PeakEngine(), currentAi),
      for (final threshold in candidateThresholds) ...{
        'ai-candidate-$threshold': ai(
          candidateBytes,
          threshold,
          size: candidateInput,
        ),
        'hybrid-candidate-$threshold': hybrid(
          const PeakEngine(),
          ai(candidateBytes, threshold, size: candidateInput),
        ),
      },
      'ai-candidate-policy': _PolicyEngine(
        bytes: candidateBytes,
        fullThreshold: policyFull,
        spotThreshold: policySpot,
        inputSize: candidateInput,
      ),
      'ai-nms-candidate-policy': _NmsEngine(
        _PolicyEngine(
          bytes: candidateBytes,
          fullThreshold: policyFull,
          spotThreshold: policySpot,
          inputSize: candidateInput,
        ),
      ),
      'hybrid-candidate-policy': _PolicyEngine(
        bytes: candidateBytes,
        fullThreshold: policyFull,
        spotThreshold: policySpot,
        inputSize: candidateInput,
        hybrid: true,
      ),
    };

    // Optional: the bundled model with and without 4-rotation TTA, both
    // behind the hybrid's 5 mm duplicate suppression, at each threshold.
    if (_ttaThresholdsArg.isNotEmpty) {
      for (final threshold in _ttaThresholdsArg.split(',').map(double.parse)) {
        for (final rotations in [1, 4]) {
          engines['ai-nms-rot$rotations-$threshold'] = _NmsEngine(
            bundled(threshold: threshold, rotations: rotations),
          );
        }
      }
    }
    // Every engine that compiled a native session releases it when the
    // run ends, including on a failed assertion. Release is idempotent,
    // so shared engines (currentAi is also hybrid-current's secondary)
    // are safe to release more than once.
    addTearDown(() {
      for (final engine in engines.values) {
        releaseEngine(engine);
      }
    });

    final overall = {for (final name in engines.keys) name: _Counts()};
    final byFaceType = <String, Map<String, _Counts>>{};
    final byGroup = <String, Map<String, _Counts>>{};

    for (final item in items) {
      final image = img.decodeImage(
        File('${packDir.path}/${item['image']}').readAsBytesSync(),
      )!;
      final faceType = item['face_type'] as String;
      final recognition = RecognitionImage(
        image: image,
        face: _faceFor(faceType),
      );
      final truth = [
        for (final hole in item['holes_px'] as List)
          _holePoint(hole, image.width, image.height),
      ];
      final group = item['group'] as String;
      byFaceType.putIfAbsent(
        faceType,
        () => {for (final name in engines.keys) name: _Counts()},
      );
      byGroup.putIfAbsent(
        group,
        () => {for (final name in engines.keys) name: _Counts()},
      );

      for (final entry in engines.entries) {
        final found = await entry.value.detectArrows(recognition);
        final predictions = [
          for (final candidate in found) _Point(candidate.x, candidate.y),
        ];
        final counts = _match(
          predictions,
          truth,
          2 * matchPx / (image.width - 1),
          distanceScale: (image.width - 1) / 2,
        );
        overall[entry.key]!.add(counts);
        byFaceType[faceType]![entry.key]!.add(counts);
        byGroup[group]![entry.key]!.add(counts);
      }
    }

    Map<String, Object?> summarize(Map<String, _Counts> counts) => {
      for (final entry in counts.entries) entry.key: entry.value.toJson(),
    };
    final report = {
      'config': {
        'pack': _packArg,
        'candidate': _candidateArg,
        'current_threshold': currentThreshold,
        'candidate_thresholds': candidateThresholds,
        'match_px': matchPx,
      },
      'overall': summarize(overall),
      'by_face_type': {
        for (final entry in byFaceType.entries)
          entry.key: summarize(entry.value),
      },
      'by_group': {
        for (final entry in byGroup.entries) entry.key: summarize(entry.value),
      },
    };
    final outDir = Directory(_outArg)..createSync(recursive: true);
    File('${outDir.path}/results.json').writeAsStringSync(
      '${const JsonEncoder.withIndent('  ').convert(report)}\n',
    );

    print(
      [
        'engine'.padRight(28),
        'TP'.padLeft(5),
        'FP'.padLeft(5),
        'FN'.padLeft(5),
        'P'.padLeft(7),
        'R'.padLeft(7),
        'F1'.padLeft(7),
        'loc_px'.padLeft(8),
      ].join(),
    );
    for (final entry in overall.entries) {
      final m = entry.value;
      print(
        [
          entry.key.padRight(28),
          '${m.tp}'.padLeft(5),
          '${m.fp}'.padLeft(5),
          '${m.fn}'.padLeft(5),
          m.precision.toStringAsFixed(3).padLeft(7),
          m.recall.toStringAsFixed(3).padLeft(7),
          m.f1.toStringAsFixed(3).padLeft(7),
          (m.distances.isEmpty ? 0 : m.localizationPx)
              .toStringAsFixed(2)
              .padLeft(8),
        ].join(),
      );
    }
    print('\nreport: ${outDir.path}/results.json');
  }, timeout: const Timeout(Duration(minutes: 20)));
}
