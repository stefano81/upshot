/// Automatic face calibration, stage 2: gradient voting over the
/// edge field (issue #32).
///
/// The rim-seeking estimator (`RingHomographyEstimator`,
/// ring_homography.dart) needs a *connected* rim contour, so it fails
/// outright when the rim blends into the background — dim indoor
/// photos, diagnosed 2026-12-16 — and can silently mis-scale when a
/// broken rim hands it an inner zone boundary instead. This
/// estimator degrades gracefully instead: every strong-gradient
/// pixel votes along its gradient direction for the circle centers
/// it could belong to, so arc *fragments* of a partial rim all vote
/// for the same center, and noise (whose gradients are incoherent)
/// spreads thin. All of the face's concentric rings vote for one
/// center, which makes the estimate robust even when the rim itself
/// is mostly gone.
///
/// Stages: rank-selected Sobel voters (contrast-invariant — the top
/// quantile of gradient magnitude, not an absolute Canny threshold,
/// so dim photos vote as well as bright ones) → center accumulator
/// (full gradient lines, tolerant of the ellipse-ness a tilted rim
/// has) → radius histogram from the center (the rim is the
/// *outermost* supported peak, never the strongest — the strongest
/// is usually an inner zone boundary) → robust direct conic fit on
/// the rim band with iterative outlier trimming → the same
/// plausibility gates and four-correspondence homography the
/// contour estimator produces.
///
/// Pure Dart by design (package:image only, no native dependency):
/// the unit tests run without the OpenCV native library, and a
/// later change could auto-calibrate on builds that do not bundle
/// it. v1 is affine like the contour estimator — a second
/// concentric ring for true perspective is the open #21 follow-up.
///
/// Contract: [estimate] returns a homography, or null so the
/// calibration chain falls through to the next stage (and,
/// ultimately, manual taps). It never returns a garbage transform:
/// every rejection reason is named in [GradientVotingResult].
library;

import 'dart:math' as math;
import 'dart:typed_data';

import 'package:image/image.dart' as img;

import '../photos/homography.dart';

/// An ellipse fitted to the rim, in photo-pixel units: center,
/// full axis lengths, and the major-axis direction in degrees
/// (0° along +x, growing towards +y as image coordinates do).
class FittedEllipse {
  const FittedEllipse({
    required this.centerX,
    required this.centerY,
    required this.majorAxis,
    required this.minorAxis,
    required this.angleDeg,
  });

  final double centerX;
  final double centerY;
  final double majorAxis;
  final double minorAxis;
  final double angleDeg;
}

/// One estimate's outcome: the homography on success, the named
/// rejection on failure, and the stage numbers the debug harness
/// prints (tool/recognition_debug_test.dart). The app reads only
/// [homography]/[rejection].
class GradientVotingResult {
  const GradientVotingResult({
    required this.workingWidth,
    required this.workingHeight,
    required this.voterCount,
    required this.centerPeakRatio,
    this.center,
    this.rimRadius,
    this.rimSupport,
    this.inlierCount,
    this.arcFraction,
    this.arcSpanDeg,
    this.fitMeanAbsResidual,
    this.ellipse,
    this.homography,
    this.rejection,
  });

  /// Working-resolution size (the photo is downsampled before
  /// voting; geometry is scaled back to photo pixels afterwards).
  final int workingWidth;
  final int workingHeight;

  /// Strong-gradient pixels that voted.
  final int voterCount;

  /// Accumulator peak over the mean of its non-zero cells — how
  /// coherent the center evidence is.
  final double centerPeakRatio;

  /// Estimated face center in working-resolution pixels.
  final (double, double)? center;

  /// Chosen rim radius in working-resolution pixels, and its
  /// histogram support relative to the strongest peak.
  final double? rimRadius;
  final double? rimSupport;

  /// Rim-band inliers surviving the final trim, their angular
  /// coverage (occupied 10° bins / 36), and the angular span that
  /// coverage extends over.
  final int? inlierCount;
  final double? arcFraction;
  final double? arcSpanDeg;

  /// Mean absolute geometric residual of the final fit, in units
  /// of the rim radius.
  final double? fitMeanAbsResidual;

  /// The fitted rim ellipse, photo-pixel units (success only).
  final FittedEllipse? ellipse;

  /// The calibration (photo pixels → face space), or null.
  final Homography? homography;

  /// Why the estimate was rejected, when it was.
  final String? rejection;
}

/// Hough-style gradient voting for partial rims. See the library
/// docs for the technique and its place in the calibration chain.
class GradientVotingEstimator {
  const GradientVotingEstimator({
    this.maxAxisRatio = 2.0,
    this.maxWorkingSize = 768,
    this.voterQuantile = 0.95,
    this.maxVoters = 60000,
    this.centerPeakRatioMin = 3.0,
    this.minRimSupport = 0.3,
    this.rimBand = 0.08,
    this.fitIterations = 3,
    this.minArcFraction = 0.2,
    this.minArcSpanDeg = 90,
  });

  /// Reject absurdly eccentric rim fits — same gate as the contour
  /// estimator.
  final double maxAxisRatio;

  /// Long-side cap for the internal working resolution.
  final int maxWorkingSize;

  /// Voters are the top (1 − [voterQuantile]) of pixels by gradient
  /// magnitude — rank selection, so dim photos vote as well as
  /// bright ones.
  final double voterQuantile;

  /// Hard cap on voters (the strongest [maxVoters] pixels).
  final int maxVoters;

  /// Minimum accumulator-peak ratio (peak over mean of non-zero
  /// cells) for a believable center.
  final double centerPeakRatioMin;

  /// The rim peak must carry at least this fraction of the
  /// strongest radius-histogram peak's support.
  final double minRimSupport;

  /// Rim-band half-width as a fraction of the rim radius — wide
  /// enough for a tilted rim's eccentricity spread, narrow enough
  /// to exclude the 0.9-radius zone boundary (the trimming pass
  /// removes what leaks in).
  final double rimBand;

  /// Fit → trim → refit rounds.
  final int fitIterations;

  /// Minimum fraction of occupied 10° angular bins around the
  /// fitted center, and the minimum angular span they must cover —
  /// a short or one-sided arc cannot pin an ellipse.
  final double minArcFraction;
  final double minArcSpanDeg;

  /// Estimates the photo-pixel → face-space homography, or null
  /// (see [estimateDetailed] for the full trace).
  Homography? estimate(img.Image photo) => estimateDetailed(photo).homography;

  /// The full estimate, trace numbers included.
  GradientVotingResult estimateDetailed(img.Image photo) {
    // -- Stage 0: working resolution -------------------------------
    final factor = math.max(
      1,
      (math.max(photo.width, photo.height) / maxWorkingSize).ceil(),
    );
    final w = math.max(16, (photo.width / factor).round());
    final h = math.max(16, (photo.height / factor).round());
    final gray = _downsampledLuminance(photo, w, h, factor);

    // -- Stage 1: gradient field, rank-selected voters --------------
    final blurred = _gaussianBlur5(gray, w, h);
    final gx = Float32List(w * h);
    final gy = Float32List(w * h);
    final mag = Float32List(w * h);
    _sobel(blurred, w, h, gx, gy, mag);

    // Trace state, grown as the stages complete — every exit path
    // reports what it had when it stopped.
    var traceCenter = (0.0, 0.0);
    var traceRim = 0.0;
    var traceSupport = 0.0;
    var traceInliers = 0;
    var traceArc = (0.0, 0.0);
    var traceResidual = 0.0;
    GradientVotingResult fail(int voters, double peakRatio, String reason) =>
        GradientVotingResult(
          workingWidth: w,
          workingHeight: h,
          voterCount: voters,
          centerPeakRatio: peakRatio,
          center: traceCenter == (0.0, 0.0) ? null : traceCenter,
          rimRadius: traceRim > 0 ? traceRim : null,
          rimSupport: traceSupport > 0 ? traceSupport : null,
          inlierCount: traceInliers > 0 ? traceInliers : null,
          arcFraction: traceInliers > 0 ? traceArc.$1 : null,
          arcSpanDeg: traceInliers > 0 ? traceArc.$2 : null,
          fitMeanAbsResidual: traceInliers > 0 ? traceResidual : null,
          rejection: reason,
        );

    final threshold = _magnitudeQuantile(mag, voterQuantile);
    final voters = <int>[
      for (var i = 0; i < mag.length; i++)
        if (mag[i] >= threshold) i,
    ];
    if (voters.isEmpty) {
      return fail(
        0,
        0,
        'no gradients above the ${(100 * (1 - voterQuantile)).round()}% '
        'rank threshold',
      );
    }
    if (voters.length > maxVoters) {
      voters.sort((a, b) => mag[b].compareTo(mag[a]));
      voters.removeRange(maxVoters, voters.length);
    }

    // -- Stage 2: center accumulator --------------------------------
    final accW = (w + 1) ~/ 2;
    final accH = (h + 1) ~/ 2;
    final acc = Int32List(accW * accH);
    for (final i in voters) {
      final dx = gx[i];
      final dy = gy[i];
      final len = math.sqrt(dx * dx + dy * dy);
      if (len < 1e-9) continue;
      _voteLine(acc, accW, accH, i % w, i ~/ w, dx / len, dy / len);
    }
    final (peak, peakRatio) = _accumulatorPeak(acc);
    if (peakRatio < centerPeakRatioMin) {
      return fail(
        voters.length,
        peakRatio,
        'center evidence incoherent (peak ratio '
        '${peakRatio.toStringAsFixed(1)} < $centerPeakRatioMin)',
      );
    }
    final accCentroid = _peakCentroid(acc, accW, accH, peak);
    final centerX = accCentroid.$1 * 2;
    final centerY = accCentroid.$2 * 2;
    traceCenter = (centerX, centerY);

    // -- Stage 3: radius histogram -----------------------------------
    final hist = Int32List(math.max(w, h) + 2);
    for (final i in voters) {
      final dx = i % w + 0.5 - centerX;
      final dy = i ~/ w + 0.5 - centerY;
      final bin = math.sqrt(dx * dx + dy * dy).round();
      if (bin < hist.length) hist[bin]++;
    }
    final smoothed = _smooth3(hist);
    final strongest = _maxOf(smoothed);
    if (strongest <= 0) {
      return fail(voters.length, peakRatio, 'radius histogram empty');
    }
    // The rim is the outermost peak with real support — never the
    // strongest, which is usually an inner zone boundary.
    final minRadius = math.min(w, h) / 16;
    var rimBin = -1;
    for (var b = smoothed.length - 1; b >= minRadius; b--) {
      if (smoothed[b] >= minRimSupport * strongest && _isLocalMax(smoothed, b)) {
        rimBin = b;
        break;
      }
    }
    if (rimBin < 0) {
      return fail(
        voters.length,
        peakRatio,
        'no rim-scale arc support (outermost peak below '
        '${(100 * minRimSupport).round()}% of the strongest)',
      );
    }
    final rimRadius = _binCentroid(hist, rimBin);
    final rimSupport = smoothed[rimBin] / strongest;
    traceRim = rimRadius;
    traceSupport = rimSupport;

    // -- Stage 4: robust conic fit on the rim band --------------------
    // Normalized coordinates: origin at the histogram center, unit
    // = the rim radius. The fit centers them again (mu/mv) for
    // conditioning; the fit carries that shift so residuals and the
    // reported center use one frame.
    var points = <_RimPoint>[
      for (final i in voters)
        if ((math.sqrt(
                  _square(i % w + 0.5 - centerX) +
                      _square(i ~/ w + 0.5 - centerY),
                ) -
                rimRadius)
            .abs() <=
            rimBand * rimRadius)
          _RimPoint(
            (i % w + 0.5 - centerX) / rimRadius,
            (i ~/ w + 0.5 - centerY) / rimRadius,
            i,
          ),
    ];
    if (points.length < 30) {
      return fail(
        voters.length,
        peakRatio,
        'rim band too sparse (${points.length} inliers)',
      );
    }
    _ConicFit? fit;
    for (var round = 0; round < fitIterations; round++) {
      final fitted = _fitConic(points);
      if (fitted == null) break;
      fit = fitted;
      final (kept, meanAbsResidual) = _trimOutliers(fit, points);
      traceResidual = meanAbsResidual;
      if (kept.length == points.length || kept.length < 30) break;
      points = kept;
    }
    if (fit == null) {
      return fail(
        voters.length,
        peakRatio,
        'conic fit degenerate or not an ellipse '
        '(${points.length} inliers)',
      );
    }
    traceInliers = points.length;

    // -- Stage 5: plausibility gates + homography ---------------------
    final semiMajor = math.max(fit.semiMajor, fit.semiMinor);
    final semiMinor = math.min(fit.semiMajor, fit.semiMinor);
    if (semiMinor <= 0 || semiMajor / semiMinor > maxAxisRatio) {
      return fail(
        voters.length,
        peakRatio,
        'rim fit too eccentric '
        '(${(semiMajor / semiMinor).toStringAsFixed(2)} > $maxAxisRatio)',
      );
    }
    // Photo-pixel geometry: normalized units × rim radius (working
    // px) × downsample factor.
    final rimPhotoRadius = rimRadius * factor;
    final majorPhoto = 2 * semiMajor * rimPhotoRadius;
    if (majorPhoto < math.min(photo.width, photo.height) / 8) {
      return fail(
        voters.length,
        peakRatio,
        'rim fit too small (${majorPhoto.toStringAsFixed(0)} px)',
      );
    }
    final centerPhotoX = (centerX + fit.centerX * rimRadius) * factor;
    final centerPhotoY = (centerY + fit.centerY * rimRadius) * factor;
    final margin = majorPhoto;
    if (centerPhotoX < -margin ||
        centerPhotoX > photo.width + margin ||
        centerPhotoY < -margin ||
        centerPhotoY > photo.height + margin) {
      return fail(voters.length, peakRatio, 'rim center outside the frame');
    }
    // The fit must sit at the histogram's rim scale, not on an
    // inner ring that leaked into the band.
    final fittedMeanRadius = (semiMajor + semiMinor) / 2;
    if (fittedMeanRadius < 0.85 || fittedMeanRadius > 1.15) {
      return fail(
        voters.length,
        peakRatio,
        'fit scale ${fittedMeanRadius.toStringAsFixed(2)}× rim — '
        'slid off the rim band',
      );
    }
    final fittedCenterX = centerX + fit.centerX * rimRadius;
    final fittedCenterY = centerY + fit.centerY * rimRadius;
    final (arcFraction, arcSpanDeg) = _arcCoverage(points, w, fittedCenterX,
        fittedCenterY);
    traceArc = (arcFraction, arcSpanDeg);
    if (arcFraction < minArcFraction || arcSpanDeg < minArcSpanDeg) {
      return fail(
        voters.length,
        peakRatio,
        'arc coverage too thin (${(100 * arcFraction).round()}% of bins, '
        '${arcSpanDeg.round()}° span)',
      );
    }

    // The same four-correspondence construction the contour
    // estimator uses: axis extremes ↔ face cardinals.
    final ux = semiMajor * rimPhotoRadius;
    final uy = semiMinor * rimPhotoRadius;
    final cosA = math.cos(fit.majorAngle);
    final sinA = math.sin(fit.majorAngle);
    final homography = Homography.fromPointPairs([
      HomographyPointPair(
        photoX: centerPhotoX + ux * cosA,
        photoY: centerPhotoY + ux * sinA,
        faceX: 1,
        faceY: 0,
      ),
      HomographyPointPair(
        photoX: centerPhotoX - ux * cosA,
        photoY: centerPhotoY - ux * sinA,
        faceX: -1,
        faceY: 0,
      ),
      HomographyPointPair(
        photoX: centerPhotoX - uy * sinA,
        photoY: centerPhotoY + uy * cosA,
        faceX: 0,
        faceY: 1,
      ),
      HomographyPointPair(
        photoX: centerPhotoX + uy * sinA,
        photoY: centerPhotoY - uy * cosA,
        faceX: 0,
        faceY: -1,
      ),
    ]);
    return GradientVotingResult(
      workingWidth: w,
      workingHeight: h,
      voterCount: voters.length,
      centerPeakRatio: peakRatio,
      center: (centerX, centerY),
      rimRadius: rimRadius,
      rimSupport: rimSupport,
      inlierCount: points.length,
      arcFraction: arcFraction,
      arcSpanDeg: arcSpanDeg,
      fitMeanAbsResidual: traceResidual,
      ellipse: FittedEllipse(
        centerX: centerPhotoX,
        centerY: centerPhotoY,
        majorAxis: 2 * ux,
        minorAxis: 2 * uy,
        angleDeg: fit.majorAngle * 180 / math.pi,
      ),
      homography: homography,
    );
  }
}

// -- Stage helpers ---------------------------------------------------

/// One rim-band inlier: coordinates normalized to the histogram
/// center with the rim radius as unit, plus the voter pixel.
class _RimPoint {
  const _RimPoint(this.x, this.y, this.voter);
  final double x;
  final double y;
  final int voter;
}

/// Rec. 601 luminance, box-downsampled by [factor] (block average).
Float32List _downsampledLuminance(img.Image photo, int w, int h, int factor) {
  final full = Float32List(photo.width * photo.height);
  var i = 0;
  for (final p in photo) {
    full[i++] = 0.299 * p.r + 0.587 * p.g + 0.114 * p.b;
  }
  final gray = Float32List(w * h);
  final fw = photo.width;
  for (var y = 0; y < h; y++) {
    final y0 = y * factor;
    for (var x = 0; x < w; x++) {
      final x0 = x * factor;
      var sum = 0.0;
      var n = 0;
      for (var dy = 0; dy < factor && y0 + dy < photo.height; dy++) {
        for (var dx = 0; dx < factor && x0 + dx < fw; dx++) {
          sum += full[(y0 + dy) * fw + x0 + dx];
          n++;
        }
      }
      gray[y * w + x] = n == 0 ? 0 : sum / n;
    }
  }
  return gray;
}

/// Separable 5-tap Gaussian (edge-clamped [1 4 1]/6 each pass).
Float32List _gaussianBlur5(Float32List src, int w, int h) {
  final tmp = Float32List(w * h);
  final dst = Float32List(w * h);
  for (var y = 0; y < h; y++) {
    for (var x = 0; x < w; x++) {
      final xm = x > 0 ? x - 1 : 0;
      final xp = x < w - 1 ? x + 1 : w - 1;
      tmp[y * w + x] =
          (src[y * w + xm] + 4 * src[y * w + x] + src[y * w + xp]) / 6;
    }
  }
  for (var y = 0; y < h; y++) {
    final ym = y > 0 ? y - 1 : 0;
    final yp = y < h - 1 ? y + 1 : h - 1;
    for (var x = 0; x < w; x++) {
      dst[y * w + x] =
          (tmp[ym * w + x] + 4 * tmp[y * w + x] + tmp[yp * w + x]) / 6;
    }
  }
  return dst;
}

/// Sobel gradients and magnitudes, edge-clamped.
void _sobel(
  Float32List src,
  int w,
  int h,
  Float32List gx,
  Float32List gy,
  Float32List mag,
) {
  for (var y = 0; y < h; y++) {
    final ym = y > 0 ? y - 1 : 0;
    final yp = y < h - 1 ? y + 1 : h - 1;
    for (var x = 0; x < w; x++) {
      final xm = x > 0 ? x - 1 : 0;
      final xp = x < w - 1 ? x + 1 : w - 1;
      final i = y * w + x;
      final sx =
          -src[ym * w + xm] +
          src[ym * w + xp] -
          2 * src[y * w + xm] +
          2 * src[y * w + xp] -
          src[yp * w + xm] +
          src[yp * w + xp];
      final sy =
          -src[ym * w + xm] -
          2 * src[ym * w + x] -
          src[ym * w + xp] +
          src[yp * w + xm] +
          2 * src[yp * w + x] +
          src[yp * w + xp];
      gx[i] = sx;
      gy[i] = sy;
      mag[i] = math.sqrt(sx * sx + sy * sy);
    }
  }
}

/// The magnitude value at the [q] quantile of [values] (linear-bin
/// histogram; voters are the pixels at or above it).
double _magnitudeQuantile(Float32List values, double q) {
  var maxV = 0.0;
  for (final v in values) {
    if (v > maxV) maxV = v;
  }
  if (maxV <= 0) return double.infinity;
  const bins = 512;
  final counts = Int32List(bins);
  for (final v in values) {
    counts[(v / maxV * (bins - 1)).round().clamp(0, bins - 1)]++;
  }
  final target = (values.length * q).ceil();
  var seen = 0;
  for (var b = 0; b < bins; b++) {
    seen += counts[b];
    if (seen >= target) return b / (bins - 1) * maxV;
  }
  return maxV;
}

/// Votes the full gradient line through (x, y) — both directions —
/// into the half-resolution accumulator. Full lines (not
/// fixed-radius rays) because a tilted rim's normals only pass
/// *near* the center.
void _voteLine(
  Int32List acc,
  int accW,
  int accH,
  int x,
  int y,
  double dx,
  double dy,
) {
  final ax = x / 2.0;
  final ay = y / 2.0;
  final maxT = math.sqrt(accW * accW + accH * accH);
  for (var direction = -1; direction <= 1; direction += 2) {
    final sx = dx * direction;
    final sy = dy * direction;
    for (var t = 0.0; t <= maxT; t += 1) {
      final cx = (ax + sx * t).floor();
      final cy = (ay + sy * t).floor();
      if (cx < 0 || cx >= accW || cy < 0 || cy >= accH) break;
      acc[cy * accW + cx]++;
    }
  }
}

/// The accumulator's max cell index and its ratio over the mean of
/// the non-zero cells.
(int, double) _accumulatorPeak(Int32List acc) {
  var peak = 0;
  var sum = 0;
  var nonzero = 0;
  for (var i = 0; i < acc.length; i++) {
    final v = acc[i];
    if (v > 0) {
      sum += v;
      nonzero++;
    }
    if (v > acc[peak]) peak = i;
  }
  if (nonzero == 0 || acc[peak] == 0) return (peak, 0.0);
  return (peak, acc[peak] / (sum / nonzero));
}

/// Vote-weighted centroid of the 5×5 accumulator neighborhood of
/// the peak, in accumulator cells.
(double, double) _peakCentroid(Int32List acc, int accW, int accH, int peak) {
  final px = peak % accW;
  final py = peak ~/ accW;
  var sumW = 0.0;
  var sumX = 0.0;
  var sumY = 0.0;
  for (var dy = -2; dy <= 2; dy++) {
    for (var dx = -2; dx <= 2; dx++) {
      final x = px + dx;
      final y = py + dy;
      if (x < 0 || x >= accW || y < 0 || y >= accH) continue;
      final v = acc[y * accW + x];
      if (v <= 0) continue;
      sumW += v;
      sumX += v * x;
      sumY += v * y;
    }
  }
  if (sumW == 0) return (px + 0.5, py + 0.5);
  return (sumX / sumW + 0.5, sumY / sumW + 0.5);
}

/// 3-bin box smoothing of a histogram.
Int32List _smooth3(Int32List hist) {
  final out = Int32List(hist.length);
  for (var i = 0; i < hist.length; i++) {
    final lo = i > 0 ? hist[i - 1] : 0;
    final hi = i < hist.length - 1 ? hist[i + 1] : 0;
    out[i] = lo + hist[i] + hi;
  }
  return out;
}

int _maxOf(Int32List values) {
  var m = 0;
  for (final v in values) {
    if (v > m) m = v;
  }
  return m;
}

bool _isLocalMax(Int32List values, int i) {
  final v = values[i];
  final lo = i > 0 ? values[i - 1] : 0;
  final hi = i < values.length - 1 ? values[i + 1] : 0;
  return v >= lo && v >= hi;
}

/// Sub-bin refinement of a histogram peak: the vote-weighted
/// centroid of [bin − 1, bin + 1].
double _binCentroid(Int32List hist, int bin) {
  final lo = bin > 0 ? hist[bin - 1] : 0;
  final hi = bin < hist.length - 1 ? hist[bin + 1] : 0;
  final total = lo + hist[bin] + hi;
  if (total == 0) return bin.toDouble();
  return ((bin - 1) * lo + bin * hist[bin] + (bin + 1) * hi) / total;
}

double _square(double x) => x * x;

// -- The conic fit ---------------------------------------------------

/// A direct conic fit through the rim-band inliers. Coordinates are
/// the [_RimPoint] frame (histogram center as origin, rim radius as
/// unit), shifted by the inlier centroid (mu, mv) for conditioning
/// inside the fit. [centerX]/[centerY] are in the *unshifted*
/// normalized frame; semi-axes are normalized units; the
/// coefficients describe the shifted frame.
class _ConicFit {
  const _ConicFit({
    required this.centerX,
    required this.centerY,
    required this.semiMajor,
    required this.semiMinor,
    required this.majorAngle,
    required this.mu,
    required this.mv,
    required this.coefficients,
  });

  final double centerX;
  final double centerY;
  final double semiMajor;
  final double semiMinor;

  /// Major-axis direction, radians (translation-invariant between
  /// the shifted and unshifted frames).
  final double majorAngle;

  final double mu;
  final double mv;
  final List<double> coefficients;
}

/// Fits the conic `a u² + b uv + c v² + d u + e v = 1` (f = −1) by
/// ordinary least squares on the shifted normalized inliers, then
/// converts to center/axes/angle. Null when the system is
/// degenerate or the conic is not a real ellipse.
_ConicFit? _fitConic(List<_RimPoint> points) {
  var mu = 0.0;
  var mv = 0.0;
  for (final p in points) {
    mu += p.x;
    mv += p.y;
  }
  mu /= points.length;
  mv /= points.length;

  final n = List.generate(5, (_) => List.filled(5, 0.0));
  final q = List.filled(5, 0.0);
  for (final p in points) {
    final u = p.x - mu;
    final v = p.y - mv;
    final row = [u * u, u * v, v * v, u, v];
    for (var j = 0; j < 5; j++) {
      q[j] += row[j];
      for (var k = j; k < 5; k++) {
        n[j][k] += row[j] * row[k];
      }
    }
  }
  for (var j = 0; j < 5; j++) {
    for (var k = 0; k < j; k++) {
      n[j][k] = n[k][j];
    }
  }
  List<double> p;
  try {
    p = Homography.solveLinearSystem(n, q);
  } on ArgumentError {
    return null;
  }
  final a = p[0];
  final b = p[1];
  final c = p[2];
  final d = p[3];
  final e = p[4];
  if (b * b - 4 * a * c >= 0) return null; // not an ellipse

  // Conic center in the shifted frame:
  // [2a b; b 2c] (u0, v0) = (−d, −e).
  final det = 4 * a * c - b * b;
  final u0 = (-2 * c * d + b * e) / det;
  final v0 = (b * d - 2 * a * e) / det;

  // Constant term after centering: the conic's value at the center.
  final k = a * u0 * u0 + b * u0 * v0 + c * v0 * v0 + d * u0 + e * v0 - 1;

  // Eigenvalues of [[a, b/2], [b/2, c]] → the semi-axes. The
  // semi-axis along an eigenvalue's eigenvector is sqrt(−k/λ); a
  // real ellipse needs both arguments non-negative (which also
  // covers the sign-flipped definite forms).
  final halfTrace = (a + c) / 2;
  final root = math.sqrt(_square((a - c) / 2) + _square(b / 2));
  final l1 = halfTrace + root;
  final l2 = halfTrace - root;
  if (l1 == 0 || l2 == 0) return null;
  final rad1 = -k / l1;
  final rad2 = -k / l2;
  if (rad1 <= 0 || rad2 <= 0) return null;
  final s1 = math.sqrt(rad1);
  final s2 = math.sqrt(rad2);

  // The major axis belongs to the eigenvalue of smaller magnitude.
  final majorLambda = l1.abs() <= l2.abs() ? l1 : l2;
  double vx;
  double vy;
  if ((majorLambda - c).abs() > (b / 2).abs()) {
    vx = majorLambda - c;
    vy = b / 2;
  } else {
    vx = b / 2;
    vy = majorLambda - a;
  }

  return _ConicFit(
    centerX: u0 + mu,
    centerY: v0 + mv,
    semiMajor: math.max(s1, s2),
    semiMinor: math.min(s1, s2),
    majorAngle: math.atan2(vy, vx),
    mu: mu,
    mv: mv,
    coefficients: p,
  );
}

/// Geometric residual (first-order: |conic| / |∇conic|) of every
/// point against [fit], then the subset within 2σ and its mean
/// absolute residual — the trimming pass that pulls leaked inner-
/// ring pixels out of the rim band.
(List<_RimPoint>, double) _trimOutliers(_ConicFit fit, List<_RimPoint> points) {
  final a = fit.coefficients[0];
  final b = fit.coefficients[1];
  final c = fit.coefficients[2];
  final d = fit.coefficients[3];
  final e = fit.coefficients[4];
  final residuals = Float32List(points.length);
  var sum = 0.0;
  for (var j = 0; j < points.length; j++) {
    final u = points[j].x - fit.mu;
    final v = points[j].y - fit.mv;
    final conic = a * u * u + b * u * v + c * v * v + d * u + e * v - 1;
    final gu = 2 * a * u + b * v + d;
    final gv = b * u + 2 * c * v + e;
    final grad = math.sqrt(gu * gu + gv * gv);
    final r = grad > 1e-9 ? (conic / grad).abs() : conic.abs();
    residuals[j] = r;
    sum += r;
  }
  final mean = sum / points.length;
  var variance = 0.0;
  for (final r in residuals) {
    variance += _square(r - mean);
  }
  final sigma = math.sqrt(variance / points.length);
  final kept = <_RimPoint>[
    for (var j = 0; j < points.length; j++)
      if (residuals[j] <= 2 * sigma) points[j],
  ];
  if (kept.isEmpty) return (points, mean);
  var keptSum = 0.0;
  for (var j = 0; j < points.length; j++) {
    if (residuals[j] <= 2 * sigma) keptSum += residuals[j];
  }
  return (kept, keptSum / kept.length);
}

/// Angular coverage of the final inliers around the fitted center:
/// the occupied fraction of 36 ten-degree bins, and the span they
/// extend over (360° minus the largest empty gap).
(double, double) _arcCoverage(
  List<_RimPoint> points,
  int w,
  double fittedCenterX,
  double fittedCenterY,
) {
  final bins = List.filled(36, false);
  for (final p in points) {
    final px = p.voter % w + 0.5;
    final py = p.voter ~/ w + 0.5;
    final angle = math.atan2(py - fittedCenterY, px - fittedCenterX);
    var bin = (angle / (math.pi / 18)).floor();
    if (bin < 0) bin += 36;
    bins[bin.clamp(0, 35)] = true;
  }
  var occupied = 0;
  for (final b in bins) {
    if (b) occupied++;
  }
  // Largest circular run of empty bins: scan two passes so a gap
  // wrapping the 0°/360° seam counts once.
  var maxGap = 0;
  var run = 0;
  for (var pass = 0; pass < 2; pass++) {
    for (final b in bins) {
      if (b) {
        run = 0;
      } else {
        run++;
        if (run > maxGap) maxGap = run;
      }
    }
  }
  if (maxGap > 36) maxGap = 36;
  return (occupied / 36, 10.0 * (36 - maxGap));
}
