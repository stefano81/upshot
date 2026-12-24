/// Task B's learned single-face aligner: a LiteRT regression head
/// behind the [RimEstimator] seam.
///
/// The artifact contract (assets/models/taskb-regression.litert):
/// NHWC float32 `[1, 512, 512, 3]` in, RGB bytes / 255; one
/// `[1, 4, 2]` float32 output — normalized (x, y) letterbox
/// coordinates for the photo-frame rim extremes in top/right/bottom/
/// left order. The estimator maps those points back through the
/// letterbox transform and builds the same four-point homography the
/// manual taps and the classical chain feed.
///
/// Like the task-A adapter, this is stateless: the model bytes are
/// loaded on the main isolate and the closure crosses the recognition
/// isolate boundary; the LiteRT session compiles per call and is
/// released in a `finally`.
library;

import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/services.dart' show rootBundle;
import 'package:image/image.dart' as img;

import '../photos/homography.dart';
import 'learned_inference.dart';
import 'rim_estimator.dart';

/// The bundled regression-head artifact. Provenance and the export
/// contract are in assets/models/README.md; the export itself is
/// `training/rim_estimator/export.py`.
const String learnedRimModelAsset = 'assets/models/taskb-regression.litert';

/// Loads [learnedRimModelAsset] on the main isolate (background
/// isolates have no asset messenger).
Future<Uint8List> loadLearnedRimModelAsset() async {
  final data = await rootBundle.load(learnedRimModelAsset);
  return data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
}

/// Synchronous inference: RGB HWC bytes + side → eight floats
/// (x, y per keypoint, normalized letterbox coordinates). Synchronous
/// because calibration runs inside the recognition work closure;
/// LiteRT's `run` is itself synchronous.
typedef RimKeypointInference = List<double> Function(Uint8List rgb, int size);

/// A declining inference — the app's fallback while the model asset
/// is unavailable. The estimator turns the throw into a decline and
/// the classical chain takes over.
RimKeypointInference decliningRimInference(String reason) =>
    (_, _) => throw StateError('the learned aligner declined: $reason');

/// The production inference over [modelBytes]: normalize the RGB
/// bytes, compile, validate the contract, run, and return the eight
/// keypoint floats.
RimKeypointInference learnedRimInference(
  Uint8List modelBytes, {
  LiteRtCompiler compile = compileLiteRt,
}) {
  return (rgb, size) {
    if (rgb.length != size * size * 3) {
      throw StateError(
        'the learned aligner fed $size×$size pixels but '
        '${rgb.length} bytes arrived (expected ${size * size * 3})',
      );
    }
    final input = Float32List(size * size * 3);
    for (var i = 0; i < rgb.length; i++) {
      input[i] = rgb[i] / 255;
    }
    final LiteRtSession session;
    try {
      session = compile(modelBytes);
    } on Object catch (error) {
      throw StateError(
        "the learned aligner's LiteRT model could not start: $error",
      );
    }
    try {
      _validateContract(session, size: size);
      final outputs = session.run([input]);
      if (outputs.length != 1 || outputs[0].length != 8) {
        throw StateError(
          'the learned aligner returned ${outputs.length} tensors '
          '(${outputs.map((o) => o.length).join(', ')} floats); '
          'expected one 8-float keypoint tensor',
        );
      }
      return [for (var i = 0; i < 8; i++) outputs[0][i]];
    } finally {
      session.close();
    }
  };
}

/// One float32 NHWC input of `size`²·3 and one float32 output of
/// eight keypoint coordinates.
void _validateContract(LiteRtSession session, {required int size}) {
  final expectedInput = size * size * 3 * 4;
  const expectedOutput = 4 * 2 * 4;
  if (session.inputByteSizes.length != 1 ||
      session.inputByteSizes[0] != expectedInput ||
      session.outputByteSizes.length != 1 ||
      session.outputByteSizes[0] != expectedOutput) {
    throw StateError(
      'the learned aligner artifact does not match its contract: '
      'inputs ${session.inputByteSizes}, outputs '
      '${session.outputByteSizes}; expected [$expectedInput] and '
      '[$expectedOutput]',
    );
  }
}

/// The letterboxed RGB bytes and the forward transform, so the
/// estimator can map normalized keypoints back to photo pixels.
class RimLetterbox {
  const RimLetterbox({
    required this.bytes,
    required this.scale,
    required this.padX,
    required this.padY,
  });

  final Uint8List bytes;
  final double scale;
  final int padX;
  final int padY;
}

/// Aspect-preserving resize into a mid-gray square — the same
/// convention as the training adapter's `letterbox` (0.5 fill,
/// top-left padding).
RimLetterbox letterboxRim(img.Image photo, int size) {
  final scale = size / math.max(photo.width, photo.height);
  final newWidth = (photo.width * scale).round();
  final newHeight = (photo.height * scale).round();
  final resized = img.copyResize(
    photo,
    width: newWidth,
    height: newHeight,
    interpolation: img.Interpolation.linear,
  );
  final canvas = img.Image(width: size, height: size, numChannels: 3);
  img.fill(canvas, color: img.ColorRgb8(128, 128, 128));
  final padX = (size - newWidth) ~/ 2;
  final padY = (size - newHeight) ~/ 2;
  img.compositeImage(canvas, resized, dstX: padX, dstY: padY);
  return RimLetterbox(
    bytes: canvas.getBytes(order: img.ChannelOrder.rgb),
    scale: scale,
    padX: padX,
    padY: padY,
  );
}

/// The learned single-face estimator. It always produces a candidate
/// or declines with a reason; the classical chain remains the
/// fallback and the layout check remains the accept gate.
class LearnedRimEstimator implements RimEstimator {
  const LearnedRimEstimator({required this.inference, this.inputSize = 512});

  final RimKeypointInference inference;
  final int inputSize;

  @override
  RimEstimate estimate(img.Image photo) {
    final boxed = letterboxRim(photo, inputSize);
    final List<double> values;
    try {
      values = inference(boxed.bytes, inputSize);
    } on Object catch (error) {
      return RimEstimate(failureReason: '$error');
    }
    if (values.length != 8) {
      return RimEstimate(
        failureReason:
            'the learned aligner returned ${values.length} values, '
            'expected 8',
      );
    }
    final points = <(double, double)>[];
    for (var i = 0; i < 4; i++) {
      final x = values[2 * i];
      final y = values[2 * i + 1];
      if (!x.isFinite || !y.isFinite) {
        return const RimEstimate(
          failureReason: 'the learned aligner returned a non-finite point',
        );
      }
      points.add((
        (x * (inputSize - 1) - boxed.padX) / boxed.scale,
        (y * (inputSize - 1) - boxed.padY) / boxed.scale,
      ));
    }
    if (!_plausible(points, photo.width, photo.height)) {
      return const RimEstimate(
        failureReason: 'the learned aligner returned an implausible quad',
      );
    }
    try {
      final homography = Homography.fromPointPairs([
        for (var i = 0; i < 4; i++)
          HomographyPointPair(
            photoX: points[i].$1,
            photoY: points[i].$2,
            faceX: _cardinal[i].$1,
            faceY: _cardinal[i].$2,
          ),
      ]);
      return RimEstimate(homography: homography);
    } on Object catch (error) {
      return RimEstimate(
        failureReason: 'the learned quad is degenerate: $error',
      );
    }
  }
}

const _cardinal = [(0.0, -1.0), (1.0, 0.0), (0.0, 1.0), (-1.0, 0.0)];

/// A cheap independent sanity check before the homography is built:
/// ordered extremes, a plausible aspect and a non-trivial area.
bool _plausible(List<(double, double)> points, int width, int height) {
  final top = points[0];
  final right = points[1];
  final bottom = points[2];
  final left = points[3];
  if (top.$2 >= bottom.$2 || left.$1 >= right.$1) return false;
  final xs = [for (final point in points) point.$1];
  final ys = [for (final point in points) point.$2];
  final minX = xs.reduce(math.min);
  final maxX = xs.reduce(math.max);
  final minY = ys.reduce(math.min);
  final maxY = ys.reduce(math.max);
  final boxWidth = maxX - minX;
  final boxHeight = maxY - minY;
  if (boxWidth <= 0 || boxHeight <= 0) return false;
  final aspect = boxWidth / boxHeight;
  if (aspect < 0.25 || aspect > 4.0) return false;
  if (boxWidth * boxHeight < 0.005 * width * height) return false;
  for (final point in points) {
    if (point.$1 < -0.05 * width ||
        point.$1 > 1.05 * width ||
        point.$2 < -0.05 * height ||
        point.$2 > 1.05 * height) {
      return false;
    }
  }
  return true;
}
