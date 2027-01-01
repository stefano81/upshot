/// The learned hole-detection engine: task A's `ArrowHeatmapNet`
/// served on-device through LiteRT (docs/TRAINING.md, task A).
///
/// The bundled artifact is the real-photo fine-tuned student, not the
/// 353 MB research teacher. Every proposal still goes through the
/// confirmation UI, and the engine only reports geometry.
///
/// Same contract as the classical engines (see `engine.dart`): the
/// already-rectified face photo in, every hole out, geometry only.
/// The net runs on a fixed square regardless of the recognition
/// resolution, so the engine resizes before inference and maps
/// decoded centers back through the shared
/// `x_px = (u + 1) / 2 * (size - 1)` face-space convention. Full-size
/// faces run an upscaled 1024-px input (the zoom-trained net finds
/// the 4-6 px holes of thin shafts there); 20 cm five-ring spots,
/// whose holes are already large, run a 512-px artifact of the same
/// weights.
///
/// The decode is the port of the validated Python reference
/// (3×3 local maxima above the model's validation-selected
/// threshold, offset-refined, ×2 for the stride). It deliberately
/// decodes a plateau to one detection per plateau cell, matching the
/// reference exactly; [LearnedArrowEngine.detectArrows] then applies
/// the hybrid's 5 mm duplicate suppression, which on held-out packs
/// recovers the whole gain the Peak engine was credited with.
library;

import 'dart:typed_data';

import 'package:image/image.dart' as img;

import '../domain/target_face.dart';
import 'debug_event.dart';
import 'engine.dart';
import 'hybrid_engine.dart';

/// The inference seam: preprocessed pixels in, head tensors out.
///
/// Phase 2 implements this with `flutter_litert` against the
/// exported artifact (`training/arrow_engine/export.py`); tests
/// inject fakes. The contract, fixed by the export:
///
/// - [rgb]: row-major H×W×3 (NHWC) bytes, [size]·[size]·3 long,
///   0–255 per channel. The adapter normalizes to float32 /255 and
///   feeds the artifact's NHWC `[1, size, size, 3]` input.
/// - the returned heatmap: `(size / 2)²` floats, row-major cells,
///   sigmoid values 0–1 (the artifact's `[1, 1, size/2, size/2]`
///   output, flattened).
/// - the returned offset: `2 · (size / 2)²` floats, plane-major —
///   the first `(size / 2)²` values are the x (column) offsets in
///   cell units, the second half the y (row) offsets (the
///   artifact's `[1, 2, size/2, size/2]` output, flattened with
///   channel 0 = x, channel 1 = y — the Python reference's
///   `offset[b, 0]` / `offset[b, 1]` semantics).
typedef ArrowNetInference =
    Future<(Float32List heatmap, Float32List offset)> Function(
      Uint8List rgb,
      int size,
    );

/// One decoded detection: the sub-pixel impact center in input-pixel
/// coordinates plus the heatmap peak it was read from.
typedef HeatmapDetection = ({double x, double y, double confidence});

/// The learned engine: `ArrowHeatmapNet` behind [ArrowNetInference].
class LearnedArrowEngine implements ArrowRecognitionEngine, ReleasableEngine {
  LearnedArrowEngine({
    required this.inference,
    this.releaseInference,
    this.inputSize = 512,
    this.spotInference,
    this.releaseSpotInference,
    this.spotInputSize = 512,
    this.peakThreshold,
    this.rotations = 1,
  }) : assert(inputSize > 0 && inputSize % 2 == 0),
       assert(spotInputSize > 0 && spotInputSize % 2 == 0),
       assert(rotations == 1 || rotations == 4);

  /// The full-size-face default. Must match `decode.peak_threshold`
  /// in `assets/models/taska-zoom-1024.json`; 20 cm five-ring spots
  /// use [spotPeakThreshold] through [peakThresholdFor].
  /// Paired with [isFlatImage], which rejects uniform frames before
  /// inference.
  static const double defaultPeakThreshold = 0.25;

  /// The 20 cm five-ring spot operating point. 0.25 beat 0.35 on both
  /// spot packs: F1 0.82 → 0.84 on the 15 external spots and
  /// 0.72 → 0.78 on 20 labelled spots from the user's own camera.
  static const double spotPeakThreshold = 0.25;

  /// The full-size-face operating point with [rotations] = 4. Fusing
  /// four maps suppresses spurious peaks, so recall can be recovered
  /// at a lower threshold. Picked on the 33-face pack, so optimistic.
  static const double rotatedPeakThreshold = 0.20;

  /// The 20 cm five-ring spot operating point with [rotations] = 4.
  static const double rotatedSpotPeakThreshold = 0.25;

  static bool _isFiveRingSpot(TargetFace face) =>
      face.diameterCm == 20 && face.zoneCount == 5;

  /// The validated operating point for [face]. With [rotations] = 4
  /// it is the lower, rotated one.
  static double peakThresholdFor(TargetFace face, {int rotations = 1}) {
    final spot = _isFiveRingSpot(face);
    if (rotations == 1) return spot ? spotPeakThreshold : defaultPeakThreshold;
    return spot ? rotatedSpotPeakThreshold : rotatedPeakThreshold;
  }

  @override
  RecognitionEngineId get id => RecognitionEngineId.learned;

  /// The seam phase 2 points at flutter_litert (tests: a fake).
  final ArrowNetInference inference;

  /// The exported artifact's fixed input side — must match the
  /// sidecar's `input.shape` (1024 for the bundled full-face export).
  final int inputSize;

  /// The inference for 20 cm five-ring spots, whose artifact has its
  /// own input side [spotInputSize]. Null: spots use [inference] at
  /// [inputSize] like every other face.
  final ArrowNetInference? spotInference;

  /// The spot artifact's fixed input side (512 for the current export).
  final int spotInputSize;

  /// Optional explicit heatmap peak threshold. When null, the
  /// face-dependent policy in [peakThresholdFor] applies.
  final double? peakThreshold;

  /// Test-time augmentation: 1 runs the net once; 4 also runs it on
  /// the 90°, 180° and 270° turns of the photo and averages the maps
  /// in the original frame (see [fuseRotatedMaps]). Costs that many
  /// inference passes.
  final int rotations;

  /// Called when a recognition run ends: releases what [inference]
  /// kept between calls. Null for inferences that keep nothing.
  ///
  /// Pass a method tear-off (`net.close`), never an inline closure: the
  /// engine crosses an isolate port, and a closure drags its whole
  /// enclosing scope (Riverpod's `ref`) into the message.
  final void Function()? releaseInference;

  /// [releaseInference] for [spotInference].
  final void Function()? releaseSpotInference;

  @override
  void release() {
    releaseInference?.call();
    releaseSpotInference?.call();
  }

  @override
  Future<List<ArrowCandidate>> detectArrows(
    RecognitionImage recognition,
  ) async {
    final watch = Stopwatch()..start();
    final spotNet = _isFiveRingSpot(recognition.face) ? spotInference : null;
    final run = spotNet ?? inference;
    final size = spotNet == null ? inputSize : spotInputSize;
    final rgb = rgbBytesForInference(recognition.image, size: size);
    if (isFlatImage(rgb)) return const [];
    final prepMs = watch.elapsedMilliseconds;
    final (heatmap, offset) = rotations == 1
        ? await run(rgb, size)
        : fuseRotatedMaps([
            for (var turns = 0; turns < rotations; turns++)
              await run(rotateRgbQuarterTurns(rgb, size, turns), size),
          ], size);
    final inferMs = watch.elapsedMilliseconds - prepMs;
    final threshold =
        peakThreshold ??
        peakThresholdFor(recognition.face, rotations: rotations);
    final detections = decodeHeatmapPeaks(
      heatmap: heatmap,
      offset: offset,
      inputSize: size,
      peakThreshold: threshold,
    );
    final decodeMs = watch.elapsedMilliseconds - prepMs - inferMs;
    // Input-pixel → face space, the shared corner-to-corner mapping
    // (a resize maps the recognition image onto the net's input side
    // exactly, so the (size − 1) denominator is the resized frame's).
    final candidates = [
      for (final d in detections)
        ArrowCandidate(
          spot: 0,
          x: 2 * d.x / (size - 1) - 1,
          y: 2 * d.y / (size - 1) - 1,
          confidence: d.confidence,
        ),
    ];
    final merged = mergeHybridCandidates(
      primary: candidates,
      secondary: const [],
      face: recognition.face,
    );
    debugEvent('learned_engine', {
      'face': recognition.face.id,
      'source_px': recognition.image.width,
      'input': size,
      'rotations': rotations,
      'threshold': threshold,
      'prep_ms': prepMs,
      'infer_ms': inferMs,
      'decode_ms': decodeMs,
      'total_ms': watch.elapsedMilliseconds,
      'peaks': detections.length,
      'candidates': merged.length,
    });
    return merged;
  }
}

/// Whether [rgb] is a uniform/near-uniform frame (every channel within
/// [tolerance] of the global min/max). A blank sensor frame, a lens
/// cap, or a flat test image carries no impact evidence; rejecting it
/// before inference also keeps the low operating threshold from
/// manufacturing peaks on black.
bool isFlatImage(Uint8List rgb, {int tolerance = 2}) {
  if (rgb.isEmpty) return true;
  var low = 255;
  var high = 0;
  for (final value in rgb) {
    if (value < low) low = value;
    if (value > high) high = value;
  }
  return high - low <= tolerance;
}

/// Preprocesses a rectified face for inference: resize to the
/// artifact's `size` and take row-major RGB bytes. Downscaling is
/// bilinear; upscaling (a 1024 artifact fed a 512 face) is cubic, the
/// interpolation the upscaled-input training was evaluated with.
Uint8List rgbBytesForInference(img.Image image, {required int size}) {
  if (size == 2 * image.width &&
      size == 2 * image.height &&
      image.format == img.Format.uint8) {
    return upscaleRgbTwice(
      image.getBytes(order: img.ChannelOrder.rgb),
      image.width,
      image.height,
    );
  }
  img.Image source = image;
  if (image.width != size || image.height != size) {
    source = img.copyResize(
      image,
      width: size,
      height: size,
      interpolation: size > image.width
          ? img.Interpolation.cubic
          : img.Interpolation.linear,
    );
  }
  final rgb = Uint8List(size * size * 3);
  var i = 0;
  final gray = source.numChannels == 1;
  for (final p in source) {
    final r = p.r.toInt();
    rgb[i++] = r;
    rgb[i++] = gray ? r : p.g.toInt();
    rgb[i++] = gray ? r : p.b.toInt();
  }
  return rgb;
}

/// Doubles row-major RGB [rgb] ([width] × [height], 8 bits per channel)
/// with the cubic that `img.copyResize(..., Interpolation.cubic)` applies
/// at exactly 2×: even output samples copy the source, odd ones weigh
/// four neighbours by −1, 9, 9, −1 over 16, horizontally then
/// vertically, truncating the result. The generic resize builds a pixel
/// object per tap and takes about 150 ms for 512 → 1024; this takes
/// about 4 ms. Inside the outer 4-output-sample frame the bytes are
/// identical to the package's. At the border the package substitutes the
/// centre pixel for an out-of-image tap where this repeats the edge
/// pixel; on a painted 40 cm face at 512→1024 the worst border channel
/// differs by at most 8 of 255 (`learned_engine_test.dart`). Faces
/// rectified at exactly 512 (40 cm) put the printed rim in those outer
/// samples, so border behaviour depends slightly on face size; the
/// shipped evaluation showed no F1 change at the operating point.
Uint8List upscaleRgbTwice(Uint8List rgb, int width, int height) {
  final wide = 2 * width;
  final stride = wide * 3;
  // Horizontal pass at 16× scale: the odd-column sum reaches 18 · 255
  // and dips to −2 · 255, inside Int16.
  final rows = Int16List(height * stride);
  for (var y = 0; y < height; y++) {
    final src = y * width * 3;
    final dst = y * stride;
    for (var x = 0; x < width; x++) {
      final previous = (x == 0 ? 0 : x - 1) * 3;
      final next = (x + 1 < width ? x + 1 : width - 1) * 3;
      final after = (x + 2 < width ? x + 2 : width - 1) * 3;
      for (var c = 0; c < 3; c++) {
        final current = rgb[src + x * 3 + c];
        rows[dst + 2 * x * 3 + c] = 16 * current;
        rows[dst + (2 * x + 1) * 3 + c] =
            9 * (current + rgb[src + next + c]) -
            rgb[src + previous + c] -
            rgb[src + after + c];
      }
    }
  }
  final out = Uint8List(2 * height * stride);
  for (var y = 0; y < height; y++) {
    final previous = (y == 0 ? 0 : y - 1) * stride;
    final current = y * stride;
    final next = (y + 1 < height ? y + 1 : height - 1) * stride;
    final after = (y + 2 < height ? y + 2 : height - 1) * stride;
    final even = 2 * y * stride;
    final odd = even + stride;
    for (var i = 0; i < stride; i++) {
      out[even + i] = _clampByte((16 * rows[current + i]) >> 8);
      out[odd + i] = _clampByte(
        (9 * (rows[current + i] + rows[next + i]) -
                rows[previous + i] -
                rows[after + i]) >>
            8,
      );
    }
  }
  return out;
}

int _clampByte(int value) => value < 0 ? 0 : (value > 255 ? 255 : value);

/// Turns row-major RGB [rgb] (side [size]) by [turns] quarter turns.
/// One turn moves pixel (x, y) to (y, size − 1 − x), the convention
/// of the training augmentation (`dihedral_arrow`).
Uint8List rotateRgbQuarterTurns(Uint8List rgb, int size, int turns) {
  var current = rgb;
  for (var t = 0; t < turns % 4; t++) {
    final next = Uint8List(rgb.length);
    for (var y = 0; y < size; y++) {
      for (var x = 0; x < size; x++) {
        final from = (y * size + x) * 3;
        final to = ((size - 1 - x) * size + y) * 3;
        next[to] = current[from];
        next[to + 1] = current[from + 1];
        next[to + 2] = current[from + 2];
      }
    }
    current = next;
  }
  return current;
}

/// Averages head outputs of the net run on [rotateRgbQuarterTurns]
/// turns 0, 1, … of one photo, in the original frame. Pass `k` is the
/// photo turned `k` times. Offsets are vectors in the pass frame, so
/// each is converted to an absolute point, turned back with the exact
/// point map and re-expressed against the original cell centre.
(Float32List heatmap, Float32List offset) fuseRotatedMaps(
  List<(Float32List heatmap, Float32List offset)> passes,
  int size,
) {
  const stride = 2;
  final grid = size ~/ stride;
  final cells = grid * grid;
  final heat = Float32List(cells);
  final offset = Float32List(2 * cells);
  for (var turns = 0; turns < passes.length; turns++) {
    final (passHeat, passOffset) = passes[turns];
    for (var cy = 0; cy < grid; cy++) {
      for (var cx = 0; cx < grid; cx++) {
        // The original cell as seen in the turned frame.
        var px = cx;
        var py = cy;
        for (var t = 0; t < turns; t++) {
          (px, py) = (py, grid - 1 - px);
        }
        final from = py * grid + px;
        var x = (px + 0.5 + passOffset[from]) * stride;
        var y = (py + 0.5 + passOffset[cells + from]) * stride;
        for (var t = 0; t < turns; t++) {
          (x, y) = (size - 1 - y, x);
        }
        final to = cy * grid + cx;
        heat[to] += passHeat[from];
        offset[to] += x / stride - (cx + 0.5);
        offset[cells + to] += y / stride - (cy + 0.5);
      }
    }
  }
  final n = passes.length;
  for (var i = 0; i < heat.length; i++) {
    heat[i] /= n;
  }
  for (var i = 0; i < offset.length; i++) {
    offset[i] /= n;
  }
  return (heat, offset);
}

/// Decodes heatmap and offset tensors into impact centers, the port
/// of the validated Python decode (training reference: eval harness
/// `decode()`): a cell fires when its heatmap value is a 3×3 local
/// maximum (ties included — every cell of a plateau qualifies, the
/// reference's `heat >= pooled`) and strictly above
/// [peakThreshold]; the center is the cell center plus the offset
/// head's sub-pixel refinement, ×[stride] to input pixels.
List<HeatmapDetection> decodeHeatmapPeaks({
  required Float32List heatmap,
  required Float32List offset,
  required int inputSize,
  double peakThreshold = 0.5,
}) {
  const stride = 2;
  final grid = inputSize ~/ stride;
  final cells = grid * grid;
  assert(heatmap.length >= cells, 'heatmap too small for $inputSize');
  assert(offset.length >= 2 * cells, 'offset too small for $inputSize');

  final detections = <HeatmapDetection>[];
  for (var row = 0; row < grid; row++) {
    for (var col = 0; col < grid; col++) {
      final i = row * grid + col;
      final value = heatmap[i];
      if (!value.isFinite || value <= peakThreshold) continue;

      // 3×3 local maximum, borders clamp (the reference max-pools
      // with -inf padding). No strictly-greater neighbor ⇒ peak.
      var isPeak = true;
      for (var dy = -1; dy <= 1 && isPeak; dy++) {
        final y = row + dy;
        if (y < 0 || y >= grid) continue;
        for (var dx = -1; dx <= 1; dx++) {
          final x = col + dx;
          if (x < 0 || x >= grid) continue;
          if (heatmap[y * grid + x] > value) {
            isPeak = false;
            break;
          }
        }
      }
      if (!isPeak) continue;

      detections.add((
        x: (col + 0.5 + offset[i]) * stride,
        y: (row + 0.5 + offset[cells + i]) * stride,
        confidence: value.clamp(0.0, 1.0),
      ));
    }
  }
  return detections;
}
