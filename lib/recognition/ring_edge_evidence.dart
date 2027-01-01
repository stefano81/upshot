/// Ring-edge evidence for the learned conic calibration (Task B): the
/// LiteRT ring-edge net, and the geometry that turns its edge maps
/// into the per-ring points the two-conic bootstrap fits.
///
/// A port of `Evidence` in `training/experiments/task_b_ring_edge_head.py`.
/// The net (`training/experiments/task_b_ring_edge_export.py`) takes a
/// square letterboxed RGB image and returns five soft edge maps at half
/// resolution, one per printed ring at 0.2, 0.4, 0.6, 0.8 and 1.0 of the
/// face radius. The photo pass finds the common ring centre by Hessian
/// ridge voting and reads each ring's edge off 48 rays; the layout pass
/// repeats the ray reading on the face rectified by a candidate
/// transform, so the bootstrap can check the transform against the
/// printed layout.
///
/// Artifact contract (assets/models, one fixed-size export per input):
/// NHWC float32 `[1, S, S, 3]` in, RGB / 255; NHWC float32
/// `[1, S/2, S/2, 5]` out, sigmoid applied. S is 640 for photos and 384
/// for rectified faces.
library;

import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/services.dart' show rootBundle;
import 'package:image/image.dart' as img;

import '../photos/homography.dart';
import 'conic_bootstrap.dart';
import 'conic_geometry.dart';
import 'learned_inference.dart';

/// The input side of the photo-pass export.
const int ringEdgePhotoSize = 640;

/// The input side of the rectified-face export.
const int ringEdgeFaceSize = 384;

/// The bundled artifacts (provenance in assets/models/README.md).
const String ringEdgePhotoAsset = 'assets/models/ring_edge_640.litert';
const String ringEdgeFaceAsset = 'assets/models/ring_edge_384.litert';

/// Loads both ring-edge artifacts, photo-size first — main isolate
/// only (background isolates cannot read assets).
Future<(Uint8List, Uint8List)> loadRingEdgeModelAssets() async {
  Uint8List bytes(ByteData data) =>
      data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
  return (
    bytes(await rootBundle.load(ringEdgePhotoAsset)),
    bytes(await rootBundle.load(ringEdgeFaceAsset)),
  );
}

/// Synchronous inference: `size`²·3 RGB floats in [0, 1] (row-major
/// HWC) → `(size/2)²·5` edge probabilities (row-major HWC).
typedef RingEdgeInference = Float32List Function(Float32List rgb, int size);

/// A declining inference — what the app hands the evidence while the
/// model asset is unavailable.
RingEdgeInference decliningRingEdgeInference(String reason) =>
    (_, _) => throw StateError('the ring-edge net declined: $reason');

/// The production inference over [modelBytes], compiled per call and
/// released in a `finally` (the recognition isolates are short-lived;
/// see `learnedInference`).
RingEdgeInference ringEdgeInference(
  Uint8List modelBytes, {
  LiteRtCompiler compile = compileLiteRt,
}) {
  return (rgb, size) {
    final LiteRtSession session;
    try {
      session = compile(modelBytes);
    } on Object catch (error) {
      throw StateError('the ring-edge net could not start: $error');
    }
    try {
      final grid = size ~/ 2;
      final expectedInput = size * size * 3 * 4;
      final expectedOutput = grid * grid * 5 * 4;
      if (session.inputByteSizes.length != 1 ||
          session.inputByteSizes[0] != expectedInput ||
          session.outputByteSizes.length != 1 ||
          session.outputByteSizes[0] != expectedOutput) {
        throw StateError(
          'the ring-edge artifact does not match its contract: inputs '
          '${session.inputByteSizes}, outputs ${session.outputByteSizes}; '
          'expected [$expectedInput] and [$expectedOutput]',
        );
      }
      return session.run([rgb])[0];
    } finally {
      session.close();
    }
  };
}

/// One net pass: [prob] holds `height × width × 5` probabilities
/// (row-major HWC) on the half-resolution grid, and [scaleX]/[scaleY]
/// are the source-to-letterbox resize factors.
class EdgeMaps {
  const EdgeMaps({
    required this.prob,
    required this.width,
    required this.height,
    required this.scaleX,
    required this.scaleY,
  });

  final Float32List prob;
  final int width;
  final int height;
  final double scaleX;
  final double scaleY;

  /// Source-image point → grid point.
  Point2 toGrid(Point2 p) =>
      (((p.$1 + 0.5) * scaleX - 1.0) / 2, ((p.$2 + 0.5) * scaleY - 1.0) / 2);

  /// Grid point → source-image point.
  Point2 toSource(Point2 p) =>
      ((2 * p.$1 + 1.0) / scaleX - 0.5, (2 * p.$2 + 1.0) / scaleY - 0.5);
}

/// The learned ring-edge evidence behind the two-conic bootstrap.
class RingEdgeEvidence {
  const RingEdgeEvidence({
    required this.photoInference,
    required this.faceInference,
    this.threshold = 0.5,
  });

  /// The 640-input net, run on the photo.
  final RingEdgeInference photoInference;

  /// The 384-input net, run on the rectified face.
  final RingEdgeInference faceInference;

  /// The edge probability a ray peak needs to count.
  final double threshold;

  /// The learned conic calibration of [photo]: the photo-pass points
  /// through the two-conic bootstrap, with the layout pass as its
  /// final gate. Null when the evidence supports no transform.
  ConicBootstrapResult? calibrate(img.Image photo) {
    final points = photoPoints(photo);
    if (points == null) return null;
    return conicBootstrap(
      points.rings,
      (estimate) => layoutDisplacements(photo, estimate),
    );
  }

  /// The photo pass: the ring centre and the points per ring, in photo
  /// pixels, or null when the maps carry no ring structure.
  RingEdgePoints? photoPoints(img.Image photo) {
    final rgb = photo.getBytes(order: img.ChannelOrder.rgb);
    final maps = _predict(
      rgb,
      photo.width,
      photo.height,
      ringEdgePhotoSize,
      photoInference,
    );
    final vote = voteCentre(maps);
    if (vote == null) return null;
    final centre = maps.toSource(vote);
    var (cx, cy) = maps.toGrid(centre);
    for (var pass = 0; pass < 2; pass++) {
      final peaks = rayPeaks(maps, cx, cy, 48, threshold);
      final inner = [...peaks[0], ...peaks[1]];
      if (inner.length >= 12) {
        cx = inner.fold<double>(0, (s, p) => s + p.$1) / inner.length;
        cy = inner.fold<double>(0, (s, p) => s + p.$2) / inner.length;
      }
    }
    final peaks = rayPeaks(maps, cx, cy, 48, threshold);
    return RingEdgePoints(
      centre: centre,
      rings: {
        for (var c = 0; c < 4; c++)
          conicRingRadii.keys.elementAt(c): [
            for (final p in peaks[c]) maps.toSource(p),
          ],
      },
    );
  }

  /// The layout pass: rectify [photo] by [estimate] (photo → face),
  /// read the rings on that face, and report each ray's displacement
  /// from its printed radius, in face radii.
  LayoutDisplacements layoutDisplacements(img.Image photo, Matrix3 estimate) {
    const size = 512;
    final rect = rectifyFace(
      photo.getBytes(order: img.ChannelOrder.rgb),
      photo.width,
      photo.height,
      estimate,
      size,
    );
    final maps = _predict(rect, size, size, ringEdgeFaceSize, faceInference);
    const centre = size / 2;
    final (cx, cy) = maps.toGrid((centre, centre));
    final peaks = rayPeaks(maps, cx, cy, 48, threshold);
    final out = <(double, String)>[];
    for (var c = 0; c < 4; c++) {
      final name = conicRingRadii.keys.elementAt(c);
      if (peaks[c].length < 8) continue;
      for (final grid in peaks[c]) {
        final (x, y) = maps.toSource(grid);
        out.add((
          math.sqrt((x - centre) * (x - centre) + (y - centre) * (y - centre)) /
                  centre -
              conicRingRadii[name]!,
          name,
        ));
      }
    }
    return out;
  }

  EdgeMaps _predict(
    Uint8List rgb,
    int width,
    int height,
    int size,
    RingEdgeInference inference,
  ) {
    final scale = size / math.max(width, height);
    // Mirror the export's letterbox (`task_b_ring_edge_export.py`):
    // at least one pixel on each axis, even for extreme aspect ratios.
    final newWidth = math.max(1, (width * scale).round());
    final newHeight = math.max(1, (height * scale).round());
    final resized = resizeBilinear(rgb, width, height, newWidth, newHeight);
    final input = letterboxEdgeReplicate(resized, newWidth, newHeight, size);
    final prob = inference(input, size);
    final grid = size ~/ 2;
    if (prob.length != grid * grid * 5) {
      throw StateError(
        'the ring-edge net returned ${prob.length} values, '
        'expected ${grid * grid * 5}',
      );
    }
    return EdgeMaps(
      prob: prob,
      width: grid,
      height: grid,
      scaleX: newWidth / width,
      scaleY: newHeight / height,
    );
  }
}

/// The photo-pass result: the centre and the edge points per ring.
class RingEdgePoints {
  const RingEdgePoints({required this.centre, required this.rings});

  final Point2 centre;

  /// Keyed by [conicRingRadii] names.
  final Map<String, List<Point2>> rings;
}

/// Pillow-compatible bilinear resize of an RGB image: a triangle
/// filter whose support widens with the reduction (so a downscale
/// averages instead of aliasing), horizontal pass then vertical pass
/// with 8-bit rounding in between.
Uint8List resizeBilinear(
  Uint8List rgb,
  int width,
  int height,
  int newWidth,
  int newHeight,
) {
  final horizontal = _resamplePass(
    rgb,
    width,
    height,
    newWidth,
    horizontal: true,
  );
  return _resamplePass(
    horizontal,
    newWidth,
    height,
    newHeight,
    horizontal: false,
  );
}

Uint8List _resamplePass(
  Uint8List source,
  int width,
  int height,
  int outLength, {
  required bool horizontal,
}) {
  final inLength = horizontal ? width : height;
  final scale = inLength / outLength;
  final filterScale = math.max(scale, 1.0);
  final support = filterScale;
  final starts = List<int>.filled(outLength, 0);
  final weights = <Float64List>[];
  for (var out = 0; out < outLength; out++) {
    final centre = (out + 0.5) * scale;
    final start = math.max((centre - support + 0.5).toInt(), 0);
    final end = math.min((centre + support + 0.5).toInt(), inLength);
    final w = Float64List(end - start);
    var total = 0.0;
    for (var x = start; x < end; x++) {
      final distance = ((x - centre + 0.5) / filterScale).abs();
      final weight = distance < 1 ? 1 - distance : 0.0;
      w[x - start] = weight;
      total += weight;
    }
    for (var i = 0; i < w.length; i++) {
      w[i] /= total;
    }
    starts[out] = start;
    weights.add(w);
  }
  final outWidth = horizontal ? outLength : width;
  final outHeight = horizontal ? height : outLength;
  final out = Uint8List(outWidth * outHeight * 3);
  for (var y = 0; y < outHeight; y++) {
    for (var x = 0; x < outWidth; x++) {
      final index = horizontal ? x : y;
      final w = weights[index];
      final start = starts[index];
      for (var c = 0; c < 3; c++) {
        var sum = 0.0;
        for (var k = 0; k < w.length; k++) {
          final sx = horizontal ? start + k : x;
          final sy = horizontal ? y : start + k;
          sum += w[k] * source[(sy * width + sx) * 3 + c];
        }
        out[(y * outWidth + x) * 3 + c] = (sum + 0.5).floor().clamp(0, 255);
      }
    }
  }
  return out;
}

/// Puts [rgb] at the top-left of a [size]² canvas, replicating the
/// last column and row into the padding, as RGB floats in [0, 1].
Float32List letterboxEdgeReplicate(
  Uint8List rgb,
  int width,
  int height,
  int size,
) {
  final out = Float32List(size * size * 3);
  for (var y = 0; y < size; y++) {
    final sy = math.min(y, height - 1);
    for (var x = 0; x < size; x++) {
      final sx = math.min(x, width - 1);
      for (var c = 0; c < 3; c++) {
        out[(y * size + x) * 3 + c] = rgb[(sy * width + sx) * 3 + c] / 255;
      }
    }
  }
  return out;
}

/// The face rectified by [estimate] (photo → face, face spanning
/// [-1, 1]²) sampled bilinearly into a [size]² RGB image; samples
/// outside the photo read zero.
Uint8List rectifyFace(
  Uint8List rgb,
  int width,
  int height,
  Matrix3 estimate,
  int size,
) {
  final inverse = Homography.fromMatrix(estimate).inverse.matrix;
  final out = Uint8List(size * size * 3);
  for (var row = 0; row < size; row++) {
    final v = -1 + 2 * row / (size - 1);
    for (var column = 0; column < size; column++) {
      final u = -1 + 2 * column / (size - 1);
      final w = inverse[6] * u + inverse[7] * v + inverse[8];
      final x = (inverse[0] * u + inverse[1] * v + inverse[2]) / w;
      final y = (inverse[3] * u + inverse[4] * v + inverse[5]) / w;
      final x0 = x.floor();
      final y0 = y.floor();
      final fx = x - x0;
      final fy = y - y0;
      for (var c = 0; c < 3; c++) {
        double tap(int tx, int ty) =>
            tx < 0 || ty < 0 || tx >= width || ty >= height
            ? 0
            : rgb[(ty * width + tx) * 3 + c].toDouble();
        final value =
            tap(x0, y0) * (1 - fx) * (1 - fy) +
            tap(x0 + 1, y0) * fx * (1 - fy) +
            tap(x0, y0 + 1) * (1 - fx) * fy +
            tap(x0 + 1, y0 + 1) * fx * fy;
        out[(row * size + column) * 3 + c] = value.clamp(0, 255).toInt();
      }
    }
  }
  return out;
}

/// The common ring centre on the grid, by Hough-style voting of ridge
/// normals: the Hessian of the summed inner-ring maps marks ridge
/// pixels, each votes along its normal at every plausible radius, and
/// the smoothed accumulator's peak is the centre. Null when too few
/// ridge pixels exist.
Point2? voteCentre(EdgeMaps maps) {
  final w = maps.width;
  final h = maps.height;
  final sum = Float64List(w * h);
  for (var i = 0; i < w * h; i++) {
    sum[i] =
        (maps.prob[i * 5] +
                maps.prob[i * 5 + 1] +
                maps.prob[i * 5 + 2] +
                maps.prob[i * 5 + 3])
            .toDouble();
  }
  final hxx = _gaussianFilter(sum, w, h, 1.5, orderY: 0, orderX: 2);
  final hyy = _gaussianFilter(sum, w, h, 1.5, orderY: 2, orderX: 0);
  final hxy = _gaussianFilter(sum, w, h, 1.5, orderY: 1, orderX: 1);

  final ridge = <int>[];
  final alpha = Float64List(w * h);
  for (var i = 0; i < w * h; i++) {
    alpha[i] = 0.5 * math.atan2(2 * hxy[i], hxx[i] - hyy[i]);
    final half = (hxx[i] - hyy[i]) / 2;
    final lambda =
        (hxx[i] + hyy[i]) / 2 - math.sqrt(half * half + hxy[i] * hxy[i]);
    if (sum[i] > 0.3 && lambda < -0.03) ridge.add(i);
  }
  if (ridge.length < 40) return null;
  ridge.sort((a, b) => sum[b].compareTo(sum[a]));
  final voters = ridge.length > 8000 ? ridge.sublist(0, 8000) : ridge;

  final accumulator = Float64List(w * h);
  final maxRadius = math.min(110, 0.5 * math.max(h, w)).toInt();
  final normalX = [for (final index in voters) -math.sin(alpha[index])];
  final normalY = [for (final index in voters) math.cos(alpha[index])];
  for (var r = 6; r < maxRadius; r++) {
    for (final sign in const [-1, 1]) {
      for (var v = 0; v < voters.length; v++) {
        final index = voters[v];
        final xi = _rint(index % w + sign * r * normalX[v]);
        final yi = _rint(index ~/ w + sign * r * normalY[v]);
        if (xi >= 0 && xi < w && yi >= 0 && yi < h) {
          accumulator[yi * w + xi] += sum[index];
        }
      }
    }
  }
  final smooth = _gaussianFilter(accumulator, w, h, 2.0, orderY: 0, orderX: 0);
  var best = 0;
  for (var i = 1; i < smooth.length; i++) {
    if (smooth[i] > smooth[best]) best = i;
  }
  return ((best % w).toDouble(), (best ~/ w).toDouble());
}

/// Edge peaks on [rayCount] rays from ([cx], [cy]) on the grid: per
/// ray, each of the five channels contributes its strongest peak
/// above [threshold] (parabolically refined), and the best-valued
/// subset whose consecutive radii are at least two cells apart is
/// kept. Returns the points of the four inner rings.
List<List<Point2>> rayPeaks(
  EdgeMaps maps,
  double cx,
  double cy,
  int rayCount,
  double threshold,
) {
  final w = maps.width;
  final h = maps.height;
  final stop = math.sqrt((h * h + w * w).toDouble()).toInt();
  final sampleCount = ((stop - 2) / 0.5).ceil();
  final radii = [for (var i = 0; i < sampleCount; i++) 2 + 0.5 * i];
  final out = List.generate(4, (_) => <Point2>[]);
  final profile = List.generate(5, (_) => Float64List(sampleCount));
  for (var ray = 0; ray < rayCount; ray++) {
    final angle = 2 * math.pi * ray / rayCount;
    final cosine = math.cos(angle);
    final sine = math.sin(angle);
    for (var i = 0; i < sampleCount; i++) {
      final x = cx + radii[i] * cosine;
      final y = cy + radii[i] * sine;
      for (var c = 0; c < 5; c++) {
        profile[c][i] = _sample(maps, x, y, c);
      }
    }
    final candidates = <({int channel, double radius, double value})>[];
    for (var c = 0; c < 5; c++) {
      final p = profile[c];
      var j = 0;
      for (var i = 1; i < sampleCount; i++) {
        if (p[i] > p[j]) j = i;
      }
      if (p[j] < threshold) continue;
      var offset = 0.0;
      if (j > 0 && j < sampleCount - 1) {
        final denominator = p[j - 1] - 2 * p[j] + p[j + 1];
        offset = denominator == 0
            ? 0
            : 0.5 * (p[j - 1] - p[j + 1]) / denominator;
      }
      candidates.add((
        channel: c,
        radius: radii[j] + 0.5 * offset,
        value: p[j],
      ));
    }
    var best = <({int channel, double radius, double value})>[];
    var bestValue = -1.0;
    for (var size = 1; size <= candidates.length; size++) {
      for (final subset in _combinations(candidates, size)) {
        var spaced = true;
        for (var i = 0; i + 1 < subset.length; i++) {
          if (subset[i + 1].radius - subset[i].radius < 2.0) spaced = false;
        }
        if (!spaced) continue;
        final value = subset.fold<double>(0, (s, c) => s + c.value);
        if (value > bestValue) {
          best = subset;
          bestValue = value;
        }
      }
    }
    for (final pick in best) {
      if (pick.channel < 4) {
        out[pick.channel].add((
          cx + pick.radius * cosine,
          cy + pick.radius * sine,
        ));
      }
    }
  }
  return out;
}

/// Bilinear sample of channel [c] at grid point ([x], [y]); zero
/// outside the grid.
double _sample(EdgeMaps maps, double x, double y, int c) {
  final w = maps.width;
  final h = maps.height;
  if (x < 0 || y < 0 || x > w - 1 || y > h - 1) return 0;
  final x0 = math.min(x.floor(), w - 2);
  final y0 = math.min(y.floor(), h - 2);
  final fx = x - x0;
  final fy = y - y0;
  double at(int tx, int ty) => maps.prob[(ty * w + tx) * 5 + c];
  return at(x0, y0) * (1 - fx) * (1 - fy) +
      at(x0 + 1, y0) * fx * (1 - fy) +
      at(x0, y0 + 1) * (1 - fx) * fy +
      at(x0 + 1, y0 + 1) * fx * fy;
}

/// Size-[k] combinations of [items] in lexicographic index order.
Iterable<List<T>> _combinations<T>(List<T> items, int k) sync* {
  final indices = List<int>.generate(k, (i) => i);
  while (true) {
    yield [for (final i in indices) items[i]];
    var i = k - 1;
    while (i >= 0 && indices[i] == items.length - k + i) {
      i--;
    }
    if (i < 0) return;
    indices[i]++;
    for (var j = i + 1; j < k; j++) {
      indices[j] = indices[j - 1] + 1;
    }
  }
}

/// Round half to even, as `numpy.rint`.
int _rint(double value) {
  final floor = value.floorToDouble();
  final difference = value - floor;
  if (difference < 0.5) return floor.toInt();
  if (difference > 0.5) return floor.toInt() + 1;
  return floor.toInt().isEven ? floor.toInt() : floor.toInt() + 1;
}

/// The 1-D Gaussian kernel (or its first or second derivative) on
/// `[-radius, radius]`, as scipy builds it.
Float64List _gaussianKernel(double sigma, int order, int radius) {
  final sigma2 = sigma * sigma;
  final kernel = Float64List(2 * radius + 1);
  var total = 0.0;
  for (var i = -radius; i <= radius; i++) {
    final phi = math.exp(-0.5 / sigma2 * i * i);
    kernel[i + radius] = phi;
    total += phi;
  }
  for (var i = -radius; i <= radius; i++) {
    final phi = kernel[i + radius] / total;
    kernel[i + radius] = switch (order) {
      0 => phi,
      1 => -i / sigma2 * phi,
      _ => (i * i / (sigma2 * sigma2) - 1 / sigma2) * phi,
    };
  }
  return kernel;
}

int _reflect(int index, int length) {
  final period = 2 * length;
  var i = index % period;
  if (i < 0) i += period;
  return i >= length ? period - 1 - i : i;
}

/// `scipy.ndimage.gaussian_filter` with a per-axis derivative order
/// (reflect boundary, truncation at four sigma).
Float64List _gaussianFilter(
  Float64List source,
  int width,
  int height,
  double sigma, {
  required int orderY,
  required int orderX,
}) {
  final radius = (4 * sigma + 0.5).toInt();
  final kernelY = _gaussianKernel(sigma, orderY, radius);
  final kernelX = _gaussianKernel(sigma, orderX, radius);
  final rows = Float64List(width * height);
  for (var y = 0; y < height; y++) {
    for (var x = 0; x < width; x++) {
      var sum = 0.0;
      for (var o = -radius; o <= radius; o++) {
        sum += kernelX[o + radius] * source[y * width + _reflect(x - o, width)];
      }
      rows[y * width + x] = sum;
    }
  }
  final out = Float64List(width * height);
  for (var y = 0; y < height; y++) {
    for (var x = 0; x < width; x++) {
      var sum = 0.0;
      for (var o = -radius; o <= radius; o++) {
        sum += kernelY[o + radius] * rows[_reflect(y - o, height) * width + x];
      }
      out[y * width + x] = sum;
    }
  }
  return out;
}
