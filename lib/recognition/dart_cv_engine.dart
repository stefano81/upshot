/// The pure-Dart recognition engine: blob detection at hole scale.
///
/// No OpenCV, no native code — the whole detector runs on decoded
/// pixels (the `image` package), keeping it host-testable and free
/// of binary dependencies. It exploits how much is already known:
/// the input is rectified to face space (`rectifyToFace`), so the
/// hole scale in pixels (`RecognitionImage.holeDiameterPx`) and the
/// face's radial extent are fixed numbers, not detection problems.
///
/// Holes are found by sign-agnostic local-contrast filtering:
///
/// - a hole in the gold/red/blue/white zones is a DARK blob on light
///   paper;
/// - a hole in the black zone (4–3) reveals the light boss behind it
///   — a LIGHT blob on dark ink.
///
/// Each pixel compares a hole-sized inner box mean against a 3×-hole
/// outer box mean (integral images, O(1) per box). Low-frequency
/// shading — hall lighting, vignetting — cancels, because both boxes
/// sit in it alike; compact hole-sized blobs leave a large signed
/// difference. Zone boundaries do *not* cancel (the inner box sits
/// fully on one side, the outer box averages both), so they light up
/// too — but as elongated strips along the ring, which the shape
/// filters reject: a hole's thresholded blob is a small, roundish
/// disk, and its response-weighted second moments are near-isotropic,
/// while a boundary strip is long and thin (high eccentricity) and
/// far larger than a hole (area ceiling). Thresholding each sign
/// separately and labeling connected components yields the blobs;
/// area, eccentricity and radial-position filters keep the plausible
/// ones; the response peak scales into the confidence.
///
/// Impulse noise — isolated extreme pixels, the salt-and-pepper
/// model of sensor speckle — is removed BEFORE any contrast math: a
/// 3×3 median over the luminance plane (see DESIGN.md,
/// "Noise-aware prefiltering"). The median is the one cheap filter
/// that deletes impulses outright (a value survives it only when ≥5
/// of its 9 neighbors are impulses too) while passing step edges —
/// hole rims, zone boundaries — through untouched, where a Gaussian
/// would smear both. And at the contract's minimum hole scale
/// (`recognitionResolution` keeps holes ≥ 8 px in diameter) a 3×3
/// window cannot damage a hole, so the prefilter runs
/// unconditionally — there is no knob because there is no regime in
/// which leaving it on hurts.
///
/// Scope v1 (docs/DESIGN.md): single-spot faces with standard WA
/// coloring — the rectified image is the calibrated spot, so
/// candidates always carry spot 0. Non-goals, per the engine
/// contract: subtracting already-counted holes, deriving score
/// values, writing to the database.
library;

import 'dart:math' as math;
import 'dart:typed_data';

import 'package:image/image.dart' as img;

import 'engine.dart';

class DartCvEngine implements ArrowRecognitionEngine {
  const DartCvEngine({
    this.contrastThreshold = 24,
    this.confidenceContrast = 96,
  });

  @override
  RecognitionEngineId get id => RecognitionEngineId.dartCv;

  /// Minimum inner-vs-outer luminance difference (0–255) for a blob
  /// to count as a hole candidate.
  final double contrastThreshold;

  /// The luminance difference a clean, well-centered hole produces;
  /// response peaks are scaled by this into the 0–1 confidence.
  final double confidenceContrast;

  @override
  Future<List<ArrowCandidate>> detectArrows(RecognitionImage recognition) {
    // Synchronous compute behind the async contract, so a slower or
    // remote engine fits the same seam.
    return Future.value(_detect(recognition));
  }

  List<ArrowCandidate> _detect(RecognitionImage recognition) {
    final image = recognition.image;
    final width = image.width;
    final height = image.height;
    // Impulse-noise prefilter before any contrast math (see the
    // library docs): salt-and-pepper pixels would otherwise ride the
    // box means into the response tails and surface as hole-scale
    // artifact blobs.
    final integral = _IntegralImage.fromLuminance(
      _medianFilter3(_luminance(image), width, height),
      width,
      height,
    );

    final hole = recognition.holeDiameterPx;
    final innerHalf = math.max(1, (hole / 2).round());
    final outerHalf = math.max(innerHalf + 1, (1.5 * hole).round());

    // Signed contrast at every pixel: how much darker (positive) the
    // hole-sized neighborhood is than its surround.
    final dark = Float32List(width * height);
    for (var y = 0; y < height; y++) {
      for (var x = 0; x < width; x++) {
        final inner = integral.boxMean(
          x - innerHalf,
          y - innerHalf,
          x + innerHalf,
          y + innerHalf,
        );
        final outer = integral.boxMean(
          x - outerHalf,
          y - outerHalf,
          x + outerHalf,
          y + outerHalf,
        );
        dark[y * width + x] = outer - inner;
      }
    }

    final holeArea = math.pi * hole * hole / 4;
    final center = (math.min(width, height) - 1) / 2;
    final candidates = <ArrowCandidate>[];
    // Holes read either sign (see the library docs): dark on the
    // light zones, light on the black zone.
    for (final light in [false, true]) {
      for (final blob in _blobs(
        dark,
        width,
        height,
        threshold: contrastThreshold,
        light: light,
      )) {
        if (!_plausible(blob, holeArea, center)) continue;
        candidates.add(
          ArrowCandidate(
            spot: 0,
            x: 2 * blob.centroidX / (width - 1) - 1,
            y: 2 * blob.centroidY / (height - 1) - 1,
            confidence: (blob.peak / confidenceContrast).clamp(0.0, 1.0),
          ),
        );
      }
    }
    candidates.sort((a, b) => b.confidence.compareTo(a.confidence));
    return candidates;
  }

  /// Connected components of the thresholded signed response, with
  /// response-weighted centroid, second moments and peak.
  Iterable<_Blob> _blobs(
    Float32List response,
    int width,
    int height, {
    required double threshold,
    required bool light,
  }) sync* {
    double signed(int i) => light ? -response[i] : response[i];

    final visited = Uint8List(width * height);
    final stack = <int>[];
    for (var start = 0; start < response.length; start++) {
      if (visited[start] != 0 || signed(start) < threshold) continue;
      var area = 0;
      var weight = 0.0;
      var xSum = 0.0, ySum = 0.0;
      var xxSum = 0.0, xySum = 0.0, yySum = 0.0;
      var peak = 0.0;
      visited[start] = 1;
      stack.add(start);
      while (stack.isNotEmpty) {
        final i = stack.removeLast();
        final x = i % width;
        final y = i ~/ width;
        final r = signed(i);
        area++;
        weight += r;
        xSum += x * r;
        ySum += y * r;
        xxSum += x * x * r;
        xySum += x * y * r;
        yySum += y * y * r;
        if (r > peak) peak = r;
        void push(int neighbor) {
          if (visited[neighbor] == 0 && signed(neighbor) >= threshold) {
            visited[neighbor] = 1;
            stack.add(neighbor);
          }
        }

        if (x > 0) push(i - 1);
        if (x < width - 1) push(i + 1);
        if (y > 0) push(i - width);
        if (y < height - 1) push(i + width);
      }
      yield _Blob(
        area: area,
        centroidX: xSum / weight,
        centroidY: ySum / weight,
        eccentricity: _eccentricity(weight, xSum, ySum, xxSum, xySum, yySum),
        peak: peak,
      );
    }
  }

  /// sqrt(λmax / λmin) of the weighted scatter matrix — 1.0 for a
  /// disk, growing without bound for a strip.
  static double _eccentricity(
    double weight,
    double xSum,
    double ySum,
    double xxSum,
    double xySum,
    double yySum,
  ) {
    final mx = xSum / weight;
    final my = ySum / weight;
    final cxx = xxSum / weight - mx * mx;
    final cxy = xySum / weight - mx * my;
    final cyy = yySum / weight - my * my;
    final trace = cxx + cyy;
    final det = math.sqrt((cxx - cyy) * (cxx - cyy) / 4 + cxy * cxy);
    final large = trace / 2 + det;
    final small = trace / 2 - det;
    if (small <= 0) return 1; // degenerate single-pixel blob
    return math.sqrt(large / small);
  }

  /// Hole plausibility: hole-sized area, near-isotropic shape, and a
  /// centroid within the face plus a shaft's grace (line cutters
  /// leave the hole center marginally outside the rim).
  bool _plausible(_Blob blob, double holeArea, double center) {
    if (blob.area < 0.05 * holeArea || blob.area > 3 * holeArea) return false;
    if (blob.eccentricity > 2.2) return false;
    final dx = blob.centroidX - center;
    final dy = blob.centroidY - center;
    return math.sqrt(dx * dx + dy * dy) <= center * 1.15;
  }
}

/// One thresholded connected component with its weighted geometry.
class _Blob {
  const _Blob({
    required this.area,
    required this.centroidX,
    required this.centroidY,
    required this.eccentricity,
    required this.peak,
  });

  final int area;
  final double centroidX;
  final double centroidY;
  final double eccentricity;
  final double peak;
}

/// Rec. 601 luminance of [image] as a row-major plane.
Float32List _luminance(img.Image image) {
  final values = Float32List(image.width * image.height);
  var i = 0;
  for (var y = 0; y < image.height; y++) {
    for (var x = 0; x < image.width; x++) {
      final p = image.getPixel(x, y);
      values[i++] = 0.299 * p.r + 0.587 * p.g + 0.114 * p.b;
    }
  }
  return values;
}

/// 3×3 median with edge-replicated borders. A pixel survives as an
/// impulse value only when at least 5 of its 9-window are impulses
/// too, so isolated salt-and-pepper specks vanish while step edges
/// (hole rims, zone boundaries) pass through at full contrast.
Float32List _medianFilter3(Float32List values, int width, int height) {
  final out = Float32List(values.length);
  final window = List<double>.filled(9, 0);
  for (var y = 0; y < height; y++) {
    for (var x = 0; x < width; x++) {
      var i = 0;
      for (var dy = -1; dy <= 1; dy++) {
        final wy = (y + dy).clamp(0, height - 1);
        for (var dx = -1; dx <= 1; dx++) {
          final wx = (x + dx).clamp(0, width - 1);
          window[i++] = values[wy * width + wx];
        }
      }
      window.sort();
      out[y * width + x] = window[4];
    }
  }
  return out;
}

/// Prefix sums of a luminance plane: O(1) box means over the image.
class _IntegralImage {
  _IntegralImage.fromLuminance(Float32List luminance, int width, int height)
    : _width = width,
      _height = height,
      _sum = _build(luminance, width, height);

  final int _width;
  final int _height;

  /// (width + 1) × (height + 1); row and column 0 are zero padding.
  final Float64List _sum;

  static Float64List _build(Float32List luminance, int width, int height) {
    final sum = Float64List((width + 1) * (height + 1));
    for (var y = 0; y < height; y++) {
      final rowBase = (y + 1) * (width + 1);
      final previousBase = y * (width + 1);
      var rowSum = 0.0;
      for (var x = 0; x < width; x++) {
        rowSum += luminance[y * width + x];
        sum[rowBase + x + 1] = sum[previousBase + x + 1] + rowSum;
      }
    }
    return sum;
  }

  /// Mean luminance of the box [x0..x1] × [y0..y1], clamped to the
  /// image bounds.
  double boxMean(int x0, int y0, int x1, int y1) {
    final xa = x0.clamp(0, _width - 1);
    final xb = x1.clamp(0, _width - 1);
    final ya = y0.clamp(0, _height - 1);
    final yb = y1.clamp(0, _height - 1);
    final stride = _width + 1;
    final total =
        _sum[(yb + 1) * stride + (xb + 1)] -
        _sum[ya * stride + (xb + 1)] -
        _sum[(yb + 1) * stride + xa] +
        _sum[ya * stride + xa];
    final count = (xb - xa + 1) * (yb - ya + 1);
    return total / count;
  }
}
