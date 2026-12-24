import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:upshot/domain/rounds.dart';
import 'package:upshot/photos/homography.dart';
import 'package:upshot/recognition/auto_calibration.dart';
import 'package:upshot/recognition/learned_inference.dart';
import 'package:upshot/recognition/learned_rim.dart';
import 'package:upshot/recognition/rim_estimator.dart';

class _FakeSession implements LiteRtSession {
  _FakeSession({
    required this.inputByteSizes,
    required this.outputByteSizes,
    required this.values,
  });

  @override
  final List<int> inputByteSizes;
  @override
  final List<int> outputByteSizes;
  final List<double> values;
  bool closed = false;

  @override
  List<Float32List> run(List<Float32List> inputs) => [
    Float32List.fromList(values),
  ];

  @override
  void close() => closed = true;
}

class _FakeRimEstimator implements RimEstimator {
  _FakeRimEstimator(this.result);

  final RimEstimate result;

  @override
  RimEstimate estimate(img.Image photo) => result;
}

void main() {
  test('letterboxRim preserves aspect and pads mid-gray', () {
    final photo = img.Image(width: 200, height: 100);
    img.fill(photo, color: img.ColorRgb8(255, 0, 0));
    final boxed = letterboxRim(photo, 512);
    expect(boxed.scale, closeTo(2.56, 1e-9));
    expect(boxed.padX, 0);
    expect(boxed.padY, 128);
    expect(boxed.bytes.length, 512 * 512 * 3);
    // Top-left is padding; the center is the photo.
    expect(boxed.bytes[0], 128);
    final center = (256 * 512 + 256) * 3;
    expect(boxed.bytes[center], 255);
    expect(boxed.bytes[center + 1], 0);
    expect(boxed.bytes[center + 2], 0);
  });

  test('learnedRimInference validates the contract and returns keypoints', () {
    final values = [0.1, 0.2, 0.3, 0.4, 0.5, 0.6, 0.7, 0.8];
    final session = _FakeSession(
      inputByteSizes: [4 * 4 * 3 * 4],
      outputByteSizes: [4 * 2 * 4],
      values: values,
    );
    final inference = learnedRimInference(
      Uint8List(0),
      compile: (_) => session,
    );
    final actual = inference(Uint8List(4 * 4 * 3), 4);
    expect(actual.length, values.length);
    for (var i = 0; i < values.length; i++) {
      expect(actual[i], closeTo(values[i], 1e-6));
    }
    expect(session.closed, isTrue);
  });

  test('learnedRimInference rejects a wrong output contract', () {
    final session = _FakeSession(
      inputByteSizes: [4 * 4 * 3 * 4],
      outputByteSizes: [16],
      values: List.filled(4, 0),
    );
    final inference = learnedRimInference(
      Uint8List(0),
      compile: (_) => session,
    );
    expect(() => inference(Uint8List(4 * 4 * 3), 4), throwsStateError);
    expect(session.closed, isTrue);
  });

  test('LearnedRimEstimator maps letterbox keypoints to photo space', () {
    // Photo 200×100 → letterbox scale 2.56, padY 128. These are the
    // rim extremes of the inset rectangle (100,10)/(180,50)/(100,90)/
    // (20,50) in photo pixels, expressed in normalized letterbox
    // coordinates.
    final normalized = [
      256 / 511, 153.6 / 511, // top
      460.8 / 511, 256 / 511, // right
      256 / 511, 358.4 / 511, // bottom
      51.2 / 511, 256 / 511, // left
    ];
    final estimator = LearnedRimEstimator(inference: (_, _) => normalized);
    final result = estimator.estimate(img.Image(width: 200, height: 100));
    final homography = result.homography;
    expect(homography, isNotNull);
    final top = homography!.apply(100, 10);
    final right = homography.apply(180, 50);
    final bottom = homography.apply(100, 90);
    final left = homography.apply(20, 50);
    expect(top.$1, closeTo(0, 1e-6));
    expect(top.$2, closeTo(-1, 1e-6));
    expect(right.$1, closeTo(1, 1e-6));
    expect(right.$2, closeTo(0, 1e-6));
    expect(bottom.$1, closeTo(0, 1e-6));
    expect(bottom.$2, closeTo(1, 1e-6));
    expect(left.$1, closeTo(-1, 1e-6));
    expect(left.$2, closeTo(0, 1e-6));
  });

  test('LearnedRimEstimator declines an implausible quad', () {
    final estimator = LearnedRimEstimator(
      // Top/bottom swapped: not a valid photo-frame ordering.
      inference: (_, _) => [
        0.5, 0.8, // top
        0.8, 0.5, // right
        0.5, 0.2, // bottom
        0.2, 0.5, // left
      ],
    );
    final result = estimator.estimate(img.Image(width: 200, height: 100));
    expect(result.homography, isNull);
    expect(result.failureReason, contains('implausible'));
  });

  test('LearnedRimEstimator turns an inference failure into a decline', () {
    final estimator = LearnedRimEstimator(
      inference: decliningRimInference('model missing'),
    );
    final result = estimator.estimate(img.Image(width: 32, height: 32));
    expect(result.homography, isNull);
    expect(result.failureReason, contains('model missing'));
  });

  test('the bundled regression artifact answers the contract', () {
    if (!liteRtAvailable) {
      // The native library is not loadable on this host.
      return;
    }
    final bytes = File('assets/models/taskb-regression.litert')
        .readAsBytesSync();
    final inference = learnedRimInference(bytes);
    final values = inference(Uint8List(512 * 512 * 3), 512);
    expect(values.length, 8);
    expect(values.every((v) => v.isFinite && v >= 0 && v <= 1), isTrue);
  });

  test('AutoCalibration uses the learned proposal for a single face', () {
    final homography = Homography.fromPointPairs([
      const HomographyPointPair(photoX: 100, photoY: 10, faceX: 0, faceY: -1),
      const HomographyPointPair(photoX: 180, photoY: 50, faceX: 1, faceY: 0),
      const HomographyPointPair(photoX: 100, photoY: 90, faceX: 0, faceY: 1),
      const HomographyPointPair(photoX: 20, photoY: 50, faceX: -1, faceY: 0),
    ]);
    final result = AutoCalibration(
      learned: _FakeRimEstimator(RimEstimate(homography: homography)),
    ).estimate(img.Image(width: 200, height: 100), face40Single);
    expect(result.stage, AutoCalibrationStage.learnedRim);
    expect(result.homography, isNotNull);
  });
}
