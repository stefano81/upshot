/// The peak-detection recognition engine: disk-template matching at
/// the known hole scale.
///
/// The blob engines (`DartCvEngine`, `OpenCvEngine`) threshold the
/// local-contrast response into connected components and keep the
/// hole-shaped ones. On real target photos that fails two ways,
/// both diagnosed on real photos (2026-12-16, tool/
/// recognition_debug_test.dart):
///
/// - **clustered holes merge.** A shot-up face packs holes closer
///   than the zone width; their thresholded responses join into one
///   blob, and the area filter rejects the whole cluster — the
///   response at every hole is strong, only the blob post-processing
///   loses them;
/// - **paper damage fires the light sign.** Creases and shaft tears
///   in the outer zones look like light-on-dark holes to a
///   sign-agnostic detector.
///
/// This engine keeps the response maps but drops the blob walk:
///
/// - **shape** is judged by zero-mean normalized cross-correlation
///   against a hole-diameter disk template: a hole scores ≈ ±1, a
///   zone boundary or crease (a *line*, not a disk) ≈ 0. ZNCC is
///   contrast-normalized, so dim photos score as well as bright
///   ones — but that same normalization amplifies noise in
///   near-flat regions (the local standard deviation in the
///   denominator collapses), so every peak is also gated by the
///   plain box-contrast response: noise has no contrast, damage has
///   contrast but no disk shape;
/// - **the sign is chosen per zone.** The rectification tells us
///   exactly where the black zone is, so light-on-dark detection is
///   only legitimate inside it — creases in the outer zones cannot
///   fire the light sign at all;
/// - **peaks, not blobs**: local maxima of the response with
///   non-maximum suppression at ~0.8 hole diameters, so touching
///   holes stay separate (a merged blob would have to be rejected
///   wholesale; its peaks are individually fine).
///
/// What survives both filters and is *not* a hole — genuine
/// hole-shaped paper damage — is for the confirmation UI, not the
/// detector.
///
/// Scope v1, like the blob engines (docs/DESIGN.md): single-spot
/// standard WA faces. Zone-aware signs need the standard 10-zone
/// coloring; other zone layouts fall back to sign-agnostic
/// detection (both signs, like the blob engines).
library;

import 'dart:math' as math;
import 'dart:typed_data';

import 'package:image/image.dart' as img;

import 'engine.dart';

class PeakEngine implements ArrowRecognitionEngine {
  const PeakEngine({
    this.contrastThreshold = 24,
    this.scoreThreshold = 0.45,
    this.confidenceContrast = 96,
  });

  @override
  RecognitionEngineId get id => RecognitionEngineId.peak;

  /// Minimum inner-vs-outer luminance difference (0–255) at a
  /// candidate — the contrast gate over the ZNCC shape score.
  final double contrastThreshold;

  /// Minimum disk-template ZNCC (0–1) at a candidate.
  final double scoreThreshold;

  /// The luminance difference a clean, well-centered hole produces;
  /// confidences scale the shape score by the measured contrast
  /// over this into 0–1.
  final double confidenceContrast;

  @override
  Future<List<ArrowCandidate>> detectArrows(RecognitionImage recognition) {
    // Synchronous compute behind the async contract, like the other
    // engines.
    return Future.value(_detect(recognition));
  }

  List<ArrowCandidate> _detect(RecognitionImage recognition) {
    final image = recognition.image;
    final width = image.width;
    final height = image.height;
    final hole = recognition.holeDiameterPx;

    final innerHalf = math.max(1, (hole / 2).round());
    final outerHalf = math.max(innerHalf + 1, (1.5 * hole).round());
    final faceRadius = (math.min(width, height) - 1) / 2;
    final centerX = faceRadius;
    final centerY = faceRadius;

    final gray = _luminance(image);
    final integral = _IntegralImage(gray, width, height);
    final zncc = _diskZncc(integral, width, height, hole);

    // Box-contrast response (outer mean − inner mean): positive for
    // a dark hole on light zones, negative for a light hole on the
    // black zone.
    final contrast = Float32List(width * height);
    for (var y = 0; y < height; y++) {
      for (var x = 0; x < width; x++) {
        contrast[y * width + x] =
            integral.boxMean(
              x - outerHalf,
              y - outerHalf,
              x + outerHalf,
              y + outerHalf,
            ) -
            integral.boxMean(
              x - innerHalf,
              y - innerHalf,
              x + innerHalf,
              y + innerHalf,
            );
      }
    }

    // Where light-on-dark detection is legitimate: the black zone of
    // a standard 10-zone WA face (values 4–3, radial 0.6–0.8, padded
    // for calibration slop). Other layouts fall back to
    // sign-agnostic detection.
    final zoneSigned =
        recognition.face.zoneCount == 10 && recognition.face.maxValue == 10;
    bool lightHoleExpected(int x, int y) {
      if (zoneSigned) {
        final dx = x - centerX;
        final dy = y - centerY;
        final radial = math.sqrt(dx * dx + dy * dy) / faceRadius;
        return radial >= 0.55 && radial <= 0.85;
      }
      // Sign-agnostic: whichever sign the ZNCC itself suggests.
      return zncc[y * width + x] > 0;
    }

    // Sign-corrected responses: holes are always positive.
    double shapeAt(int x, int y) {
      final i = y * width + x;
      return lightHoleExpected(x, y) ? zncc[i] : -zncc[i];
    }

    double contrastAt(int x, int y) {
      final i = y * width + x;
      return lightHoleExpected(x, y) ? -contrast[i] : contrast[i];
    }

    // Peak detection: local maxima of the shape response,
    // suppressed within ~0.8 hole diameters. Equal values fall to
    // the lexicographically first pixel, so response plateaus (a
    // ridge top) yield one peak, not hundreds.
    final separation = math.max(1, (0.8 * hole).floor());
    final candidates = <ArrowCandidate>[];
    for (var y = 0; y < height; y++) {
      for (var x = 0; x < width; x++) {
        final shape = shapeAt(x, y);
        if (shape < scoreThreshold) continue;
        final dx = x - centerX;
        final dy = y - centerY;
        if (math.sqrt(dx * dx + dy * dy) > faceRadius * 1.02) continue;
        final holeContrast = contrastAt(x, y);
        if (holeContrast < contrastThreshold) continue;
        // A light-sign peak must sit on dark ink: a bright disk on a
        // bright surround is JPEG mosquito noise along a zone
        // boundary, not a hole through the black zone.
        if (lightHoleExpected(x, y) &&
            integral.boxMean(
                  x - outerHalf,
                  y - outerHalf,
                  x + outerHalf,
                  y + outerHalf,
                ) >
                120) {
          continue;
        }

        var isPeak = true;
        for (
          var wy = math.max(0, y - separation);
          wy <= math.min(height - 1, y + separation) && isPeak;
          wy++
        ) {
          for (
            var wx = math.max(0, x - separation);
            wx <= math.min(width - 1, x + separation);
            wx++
          ) {
            final w = shapeAt(wx, wy);
            if (w > shape || (w == shape && (wy < y || (wy == y && wx < x)))) {
              isPeak = false;
              break;
            }
          }
        }
        if (!isPeak) continue;

        // Confidence: shape × contrast strength — a washed-out hole
        // correlates perfectly with the disk template but is not a
        // confident find.
        candidates.add(
          ArrowCandidate(
            spot: 0,
            x: 2 * x / (width - 1) - 1,
            y: 2 * y / (height - 1) - 1,
            confidence:
                (shape * (holeContrast / confidenceContrast).clamp(0.0, 1.0))
                    .clamp(0.0, 1.0),
          ),
        );
      }
    }

    candidates.sort((a, b) => b.confidence.compareTo(a.confidence));
    return candidates;
  }
}

/// Rec. 601 luminance of every pixel.
Float32List _luminance(img.Image image) {
  final gray = Float32List(image.width * image.height);
  var i = 0;
  for (final p in image) {
    gray[i++] = 0.299 * p.r + 0.587 * p.g + 0.114 * p.b;
  }
  return gray;
}

/// Zero-mean normalized cross-correlation with a hole-diameter disk
/// template: ≈ −1 where a dark disk of exactly the hole scale sits,
/// ≈ +1 for a light disk, ≈ 0 for flat areas and for thin lines
/// (creases, zone boundaries), which cannot correlate with a disk.
///
/// The template is *soft*: the average of two concentric disks
/// spanning ±15% of the hole radius, approximating what a hole
/// looks like after the camera pipeline's blur — a sharp speck of
/// JPEG mosquito noise cannot match it, while a real (inevitably
/// softened) hole does.
Float32List _diskZncc(
  _IntegralImage integral,
  int width,
  int height,
  double hole,
) {
  // Window = the template's bounding box (odd side), sized to the
  // OUTER soft disk — the correlation's normalization window must
  // contain every pixel the template touches.
  var box = math.max(3, (1.35 * hole).ceil());
  if (box.isEven) box += 1;
  final half = box ~/ 2;

  // Row spans for the two template disks.
  List<int> spansFor(double radius) => [
    for (var dy = -half; dy <= half; dy++)
      math.sqrt(math.max(0, radius * radius - dy * dy)).floor(),
  ];
  final softness = 0.15 * hole;
  final innerSpans = spansFor(math.max(0.5, hole / 2 - softness));
  final outerSpans = spansFor(hole / 2 + softness);

  double diskAreaFor(List<int> spans) =>
      spans.fold(0.0, (sum, span) => sum + 2 * span + 1);
  final innerArea = diskAreaFor(innerSpans);
  final outerArea = diskAreaFor(outerSpans);

  // Template value: 1 inside the inner disk (0.5 + 0.5), 0.5 in the
  // soft ring, 0 outside.
  final boxArea = (2 * half + 1) * (2 * half + 1);
  final sumT = 0.5 * innerArea + 0.5 * outerArea;
  // Σt² = 1²·A_in + 0.5²·(A_out − A_in).
  final sumTSq = innerArea + 0.25 * (outerArea - innerArea);
  final meanT = sumT / boxArea;
  // Σ(t − t̄)².
  final normT = math.sqrt(sumTSq - sumT * sumT / boxArea);

  final score = Float32List(width * height);
  for (var y = half; y < height - half; y++) {
    for (var x = half; x < width - half; x++) {
      final boxSum = integral.boxSum(x - half, y - half, x + half, y + half);
      final boxSumSq = integral.boxSumSq(
        x - half,
        y - half,
        x + half,
        y + half,
      );
      final mean = boxSum / boxArea;
      final variance = boxSumSq / boxArea - mean * mean;
      if (variance <= 1e-6) continue;

      // Σ g·(t − t̄) = Σ g·t − t̄·Σ_box g, disk sums row by row via
      // the integral image.
      var templateSum = 0.0;
      for (var dy = -half; dy <= half; dy++) {
        final row = y + dy;
        templateSum +=
            0.5 *
            integral.boxSum(
              x - innerSpans[dy + half],
              row,
              x + innerSpans[dy + half],
              row,
            );
        templateSum +=
            0.5 *
            integral.boxSum(
              x - outerSpans[dy + half],
              row,
              x + outerSpans[dy + half],
              row,
            );
      }
      final numerator = templateSum - meanT * boxSum;
      score[y * width + x] =
          numerator / (math.sqrt(variance * boxArea) * normT);
    }
  }
  return score;
}

/// Prefix sums of a luminance map and of its squares: O(1) box
/// means, box sums and box variances.
class _IntegralImage {
  _IntegralImage(this.gray, this.width, this.height)
    : _sum = Float64List((width + 1) * (height + 1)),
      _sumSq = Float64List((width + 1) * (height + 1)) {
    for (var y = 0; y < height; y++) {
      var rowSum = 0.0;
      var rowSumSq = 0.0;
      for (var x = 0; x < width; x++) {
        final v = gray[y * width + x];
        rowSum += v;
        rowSumSq += v * v;
        _sum[(y + 1) * (width + 1) + x + 1] =
            _sum[y * (width + 1) + x + 1] + rowSum;
        _sumSq[(y + 1) * (width + 1) + x + 1] =
            _sumSq[y * (width + 1) + x + 1] + rowSumSq;
      }
    }
  }

  final Float32List gray;
  final int width;
  final int height;
  final Float64List _sum;
  final Float64List _sumSq;

  double boxSum(int x0, int y0, int x1, int y1) {
    final xa = x0.clamp(0, width - 1);
    final xb = x1.clamp(0, width - 1);
    final ya = y0.clamp(0, height - 1);
    final yb = y1.clamp(0, height - 1);
    final stride = width + 1;
    return _sum[(yb + 1) * stride + xb + 1] -
        _sum[ya * stride + xb + 1] -
        _sum[(yb + 1) * stride + xa] +
        _sum[ya * stride + xa];
  }

  double boxSumSq(int x0, int y0, int x1, int y1) {
    final xa = x0.clamp(0, width - 1);
    final xb = x1.clamp(0, width - 1);
    final ya = y0.clamp(0, height - 1);
    final yb = y1.clamp(0, height - 1);
    final stride = width + 1;
    return _sumSq[(yb + 1) * stride + xb + 1] -
        _sumSq[ya * stride + xb + 1] -
        _sumSq[(yb + 1) * stride + xa] +
        _sumSq[ya * stride + xa];
  }

  double boxMean(int x0, int y0, int x1, int y1) {
    final xa = x0.clamp(0, width - 1);
    final xb = x1.clamp(0, width - 1);
    final ya = y0.clamp(0, height - 1);
    final yb = y1.clamp(0, height - 1);
    final count = (xb - xa + 1) * (yb - ya + 1);
    return boxSum(xa, ya, xb, yb) / count;
  }
}
