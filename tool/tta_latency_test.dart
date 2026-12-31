/// Host latency of the Task A engine: the 512 spot artifact, the 1024
/// full-size artifact, and the 1024 artifact with 4-rotation TTA.
///
/// Times `detectArrows` on the pre-rectified spots of an annotated pack
/// and splits it into model inference and the rest (resize, rotation,
/// fusion, decode). Desktop numbers only: they show the ratio, not the
/// phone's absolute time.
///
/// ```
/// flutter test tool/tta_latency_test.dart \
///   --dart-define=PACK=debug_out/annotation/external/dart-pack/manifest.json
/// ```
///
/// Optional defines: RUNS (passes over the pack, default 3),
/// OUT (default debug_out/tta-latency/results.json).
library;

// ignore_for_file: avoid_print

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;

import 'package:upshot/domain/rounds.dart';
import 'package:upshot/recognition/engine.dart';
import 'package:upshot/recognition/learned_engine.dart';
import 'package:upshot/recognition/learned_inference.dart';

const _packArg = String.fromEnvironment('PACK');
const _runsArg = String.fromEnvironment('RUNS', defaultValue: '3');
const _outArg = String.fromEnvironment(
  'OUT',
  defaultValue: 'debug_out/tta-latency/results.json',
);

double _median(List<double> values) {
  final sorted = [...values]..sort();
  final mid = sorted.length ~/ 2;
  return sorted.length.isOdd
      ? sorted[mid]
      : (sorted[mid - 1] + sorted[mid]) / 2;
}

Future<void> main() async {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('Task A engine latency by input size and rotations', () async {
    if (_packArg.isEmpty) throw ArgumentError('PACK is required');
    if (!liteRtAvailable) {
      throw StateError('the LiteRT native library is unavailable');
    }
    final packFile = File(_packArg);
    final pack =
        json.decode(packFile.readAsStringSync()) as Map<String, dynamic>;
    final items = (pack['items'] as List).cast<Map<String, dynamic>>();
    final runs = int.parse(_runsArg);

    Future<Uint8List> asset(String name) async {
      final data = await rootBundle.load(name);
      return data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
    }

    // (label, artifact bytes, input side, rotations)
    final configs = [
      (
        's512',
        await asset(learnedSpotModelAsset),
        learnedSpotModelInputSize,
        1,
      ),
      ('s1024', await asset(learnedModelAsset), learnedModelInputSize, 1),
      ('s1024_rot4', await asset(learnedModelAsset), learnedModelInputSize, 4),
    ];

    final images = [
      for (final item in items)
        img.decodeImage(
          File('${packFile.parent.path}/${item['image']}').readAsBytesSync(),
        )!,
    ];
    final face = face40Triple;

    final results = <String, Map<String, double>>{};
    for (final (label, bytes, inputSize, rotations) in configs) {
      final net = learnedInference(bytes);
      var inferenceUs = 0;
      final engine = LearnedArrowEngine(
        inference: (rgb, size) async {
          final watch = Stopwatch()..start();
          final out = await net(rgb, size);
          inferenceUs += watch.elapsedMicroseconds;
          return out;
        },
        releaseInference: net.close,
        inputSize: inputSize,
        rotations: rotations,
      );
      // Warm-up: model load and first-run allocation stay out of the timing.
      await engine.detectArrows(RecognitionImage(image: images[0], face: face));

      final totalMs = <double>[];
      final inferenceMs = <double>[];
      for (var run = 0; run < runs; run++) {
        for (final image in images) {
          inferenceUs = 0;
          final watch = Stopwatch()..start();
          await engine.detectArrows(RecognitionImage(image: image, face: face));
          // One run per photo, as in production: the model is recompiled.
          engine.release();
          totalMs.add(watch.elapsedMicroseconds / 1000);
          inferenceMs.add(inferenceUs / 1000);
        }
      }
      final median = _median(totalMs);
      final inference = _median(inferenceMs);
      results[label] = {
        'median_total_ms': median,
        'median_inference_ms': inference,
        'median_other_ms': median - inference,
        'samples': totalMs.length.toDouble(),
      };
      print(
        '$label total=${median.toStringAsFixed(1)} ms '
        'inference=${inference.toStringAsFixed(1)} ms '
        'other=${(median - inference).toStringAsFixed(1)} ms '
        'n=${totalMs.length}',
      );
    }
    final ratio =
        results['s1024']!['median_total_ms']! /
        results['s512']!['median_total_ms']!;
    print('1024 / 512 = ${ratio.toStringAsFixed(2)}x');
    final out = File(_outArg)..createSync(recursive: true);
    out.writeAsStringSync(
      const JsonEncoder.withIndent(
        '  ',
      ).convert({'pack': _packArg, 'runs': runs, ...results, 'ratio': ratio}),
    );
  });
}
