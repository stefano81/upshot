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
/// has) → radius histogram from the center, with the rim scale
/// ANCHORED BY ZONE COLORS (see below) → robust direct conic fit on
/// the rim band with iterative outlier trimming → the same
/// plausibility gates and four-correspondence homography the
/// contour estimator produces.
///
/// The color anchor, and why geometry alone is not enough: real
/// photos put circular decoys on BOTH sides of the rim — picture
/// frames and boss edges beyond it (the framed 40 cm debug photo),
/// zone boundaries inside it, and a close-up clips the rim out of
/// the frame entirely. All three defeated the v1 "outermost
/// supported peak" rule (2026-12-17, eyes-on verdict plus radial
/// color profiles). What does not decoy: the contiguous run of
/// colored ink — gold, red, blue — from the center outward, which
/// on a standard 10-zone face ends at the blue/black boundary,
/// ≈0.6 of the rim, whatever else the photo contains. The rim is
/// the outermost histogram peak inside the window that run implies
/// ([anchor/0.78, anchor/0.58]); when no ink classifies (very dim
/// photos) the estimator falls back to the outermost peak and says
/// so in its trace. This is the #21 zone-color direction operating
/// as the scale anchor inside #32's voting machinery — the two
/// issues converge on one estimator by design.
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
    this.colorAnchor,
    this.rayCount,
    this.radiusPeaks = const [],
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
  /// histogram support relative to the background level.
  final double? rimRadius;
  final double? rimSupport;

  /// Where the gold→red→blue ink run ends (working px) — the
  /// color anchor the rim scale is pinned to, or null when no ink
  /// classified (the color-blind fallback then applied).
  final double? colorAnchor;

  /// Rim rays that found the paper edge (of 72), before the fit's
  /// trimming.
  final int? rayCount;

  /// The strongest radius-histogram peaks (radius, support over
  /// background), largest support first — the trace that shows
  /// which rings the voters saw and which one was chosen as the
  /// rim.
  final List<(double, double)> radiusPeaks;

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
    this.rimBackgroundFactor = 4.0,
    this.anchorLow = 0.625,
    this.anchorHigh = 0.53,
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

  /// The rim peak must sit at least this factor above the radius
  /// histogram's background level (the median over plausible-face
  /// radii). Relative-to-strongest was the v1 rule and it failed on
  /// real photos: the strongest peak is usually the white/black
  /// boundary *inside* a dim rim, so a weak-but-real rim fell below
  /// the relative bar and the "rim" became an inner ring — a ~0.8
  /// scale error (diagnosed on the framed 40 cm photo, 2026-12-17).
  /// A rim against a light mat is still far above background; an
  /// inner boundary is too, but the rim is the *outermost* such
  /// peak, which is the discriminating rule.
  final double rimBackgroundFactor;

  /// The color anchor (where the gold→red→blue ink run ends) sits
  /// at [anchorHigh, anchorLow] of the rim — 0.6 on a standard
  /// 10-zone face (measured rim/anchor: 1.69–1.76 across the debug
  /// photos). The window [anchor/anchorLow, anchor/anchorHigh] =
  /// [1.6, 1.9]×anchor lands in the gap between the black/white
  /// ink boundary (1.33×anchor) and background rings beyond the
  /// rim; the measured rim must land in it or the estimate is
  /// rejected.
  final double anchorLow;
  final double anchorHigh;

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
    var traceAnchor = 0.0;
    var traceRays = 0;
    var tracePeaks = <(double, double)>[];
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
          colorAnchor: traceAnchor > 0 ? traceAnchor : null,
          rayCount: traceRays > 0 ? traceRays : null,
          radiusPeaks: tracePeaks,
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
    if (_maxOf(smoothed) <= 0) {
      return fail(voters.length, peakRatio, 'radius histogram empty');
    }
    final minRadius = math.min(w, h) / 16;

    // Background level: the median smoothed support over plausible
    // face radii — ring peaks are a handful of bins among mostly
    // background, so the median is the background.
    final background = _medianOf(smoothed, minRadius.ceil());
    final peakThreshold = math.max(rimBackgroundFactor * background, 8.0);

    // Ring candidates: local maxima above the background-relative
    // threshold (NOT above a fraction of the strongest peak — the
    // strongest is usually the white/black boundary inside a dim
    // rim, and a relative bar hands the rim to an inner ring; see
    // the rimBackgroundFactor docs). The rim is the OUTERMOST
    // candidate: beyond it, concentric structure ends.
    final peaks = <int>[
      for (var b = minRadius.ceil(); b < smoothed.length; b++)
        if (_isLocalMax(smoothed, b) && smoothed[b] >= peakThreshold) b,
    ];
    final topPeaks = List<int>.of(peaks)
      ..sort((a, b) => smoothed[b].compareTo(smoothed[a]));
    tracePeaks = [
      for (final b in topPeaks.take(5))
        (_binCentroid(hist, b), smoothed[b] / math.max(background, 1.0)),
    ];
    if (peaks.isEmpty) {
      return fail(
        voters.length,
        peakRatio,
        'no ring-scale arc support above '
        '$rimBackgroundFactor× background',
      );
    }

    // The color anchor: where the contiguous gold→red→blue ink run
    // from the center ends (≈0.6 of the rim on a standard face).
    // Geometry alone decoys in both directions — frames and boss
    // edges beyond the rim, zone boundaries inside it, a close-up's
    // clipped rim not a peak at all, and a dim rim's gradual edge
    // spreads over too many pixels to peak at all (all four
    // diagnosed on the debug photos, 2026-12-17). The ink run does
    // not decoy, so it anchors the rim's scale.
    final colorAnchor = _coloredRunEnd(
      photo,
      factor,
      centerX,
      centerY,
      math.min(w, h).toDouble(),
    );
    traceAnchor = colorAnchor;

    // -- Stage 3b/4: the rim points and the robust fit ------------------
    // The anchor window is the discrimination that makes any of
    // this work: the ink ends at 0.6 of the rim and the outermost
    // ink boundary (black/white) at 0.8, so the rim sits at
    // ~1.67× the anchor with the 0.8-boundary at 1.33× — the window
    // [1/anchorLow, 1/anchorHigh]×anchor must land in the gap
    // beyond 1.45 to reject the boundary and inside ~1.9 to reject
    // background rings (measured ratios: 1.69–1.76 across the
    // debug photos). Then, strongest evidence first:
    // 1. PEAK IN THE ANCHOR WINDOW — the outermost strong gradient
    //    ring at the ink-implied scale. A sharp rim (the common
    //    case) is exactly this.
    // 2. RAYS — no in-window peak (a gradual dim rim whose edge
    //    never concentrates): the rim as a per-ray LUMINANCE
    //    transition, the bright paper ring ending where the
    //    surroundings begin. Tilt comes free (each ray measures its
    //    own radius); the criterion is a plateau level, not a
    //    gradient magnitude.
    // 3. COLOR-BLIND PEAK — nothing classified (very dim photo):
    //    the outermost peak anywhere, a known decoy risk, gated
    //    downstream and said so in the trace.
    // The rim points feeding the fit; the trim pass replaces them.
    List<_RimPoint> points;
    final double rimRadius;

    // A rim the anchor implies but the frame cannot contain: the
    // face is clipped edge-to-edge, its rim edge is not in the
    // photo, and no estimator can see it — say so and fall back to
    // manual taps (the close-up debug photo does this).
    if (colorAnchor > 0) {
      final impliedRim = colorAnchor / 0.6;
      final nearestEdge = math.min(
        math.min(centerX, w - centerX),
        math.min(centerY, h - centerY),
      );
      if (impliedRim > 1.2 * nearestEdge) {
        return fail(
          voters.length,
          peakRatio,
          'rim clipped by the photo frame (ink implies a '
          '${impliedRim.toStringAsFixed(0)} px rim, '
          '${nearestEdge.toStringAsFixed(0)} px to the nearest edge) '
          '— shoot with boss margin',
        );
      }
    }

    var windowBin = -1;
    if (colorAnchor > 0) {
      // Within the window, the rim is the STRONGEST ring: the
      // paper-vs-surroundings contrast beats rings between the rim
      // and the boss (the outermost-in-window rule picked a boss
      // straw ring at 210 over the true rim at 200 on a debug
      // photo; the strongest picks the rim).
      final windowLow = colorAnchor / anchorLow;
      final windowHigh = colorAnchor / anchorHigh;
      var bestSupport = 0;
      for (final b in peaks) {
        if (b >= windowLow && b <= windowHigh && smoothed[b] > bestSupport) {
          bestSupport = smoothed[b];
          windowBin = b;
        }
      }
    }
    final rays = (colorAnchor > 0 && windowBin < 0)
        ? _rayRimPoints(blurred, w, h, centerX, centerY, colorAnchor)
        : null;
    traceRays = rays?.length ?? 0;
    if (windowBin >= 0 || (colorAnchor <= 0 && peaks.isNotEmpty)) {
      final int rimBin;
      if (windowBin >= 0) {
        rimBin = windowBin;
      } else {
        // Color-blind fallback: the outermost peak anywhere.
        rimBin = peaks.last;
      }
      rimRadius = _binCentroid(hist, rimBin);
      final band = rimBand * rimRadius;
      points = [
        for (final i in voters)
          if ((math.sqrt(
                        _square(i % w + 0.5 - centerX) +
                            _square(i ~/ w + 0.5 - centerY),
                      ) -
                      rimRadius)
                  .abs() <=
              band)
            _RimPoint(
              (i % w + 0.5 - centerX) / rimRadius,
              (i ~/ w + 0.5 - centerY) / rimRadius,
            ),
      ];
      if (points.length < 30) {
        return fail(
          voters.length,
          peakRatio,
          'rim band too sparse (${points.length} inliers)',
        );
      }
    } else if (rays != null && rays.length >= 12) {
      // Robust seeding: drop wildly-off rays before the first
      // least-squares fit. One garbage radius (a shadowed sector's
      // noise-level threshold crossing) otherwise pulls the first
      // fit, and the trim then amputates the legitimate spread of
      // an eccentric rim instead of the garbage (diagnosed on the
      // framed photo: 58 rays → 17 inliers, near side only).
      final radii = <double>[
        for (final p in rays) math.sqrt(_square(p.x) + _square(p.y)),
      ]..sort();
      final medianRadius = radii[radii.length ~/ 2];
      final seeded = <_RimPoint>[
        for (final p in rays)
          if ((math.sqrt(_square(p.x) + _square(p.y)) - medianRadius).abs() <=
              0.25 * medianRadius)
            p,
      ];
      if (seeded.length < 12) {
        return fail(
          voters.length,
          peakRatio,
          'rim rays incoherent (${seeded.length}/${rays.length} within 25% '
          'of the median radius)',
        );
      }
      var radiusSum = 0.0;
      for (final p in seeded) {
        radiusSum += math.sqrt(_square(p.x) + _square(p.y));
      }
      rimRadius = radiusSum / seeded.length;
      points = [
        for (final p in seeded) _RimPoint(p.x / rimRadius, p.y / rimRadius),
      ];
    } else if (colorAnchor > 0) {
      return fail(
        voters.length,
        peakRatio,
        'no rim support at the ink-implied scale (ink ends at '
        '${colorAnchor.toStringAsFixed(0)} px, rays '
        '${rays?.length ?? 0}/72, peaks '
        '${peaks.isEmpty ? 'none' : 'at ${peaks.join(', ')}'})',
      );
    } else {
      return fail(
        voters.length,
        peakRatio,
        'no ring-scale arc support above '
        '$rimBackgroundFactor× background',
      );
    }
    traceRim = rimRadius;
    final rimSupportBin = rimRadius.round().clamp(0, smoothed.length - 1);
    final rimSupport = smoothed[rimSupportBin] / math.max(background, 1.0);
    traceSupport = rimSupport;

    _RimFit? fit;
    for (var round = 0; round < fitIterations; round++) {
      final fitted = _fitRim(points);
      if (fitted == null) break;
      fit = fitted;
      final (kept, meanAbsResidual) = _trimRim(fit, points);
      traceResidual = meanAbsResidual;
      if (kept.length == points.length || kept.length < 12) break;
      points = kept;
    }
    if (fit == null) {
      return fail(
        voters.length,
        peakRatio,
        'rim fit degenerate — not a closed rim '
        '(${points.length} rim points)',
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
    // And the rim itself must sit at the scale the ink anchor
    // implies — the guard against rays locking onto background
    // structure beyond the paper.
    if (colorAnchor > 0 &&
        (rimRadius < colorAnchor / anchorLow ||
            rimRadius > colorAnchor / anchorHigh)) {
      return fail(
        voters.length,
        peakRatio,
        'rim scale ${rimRadius.toStringAsFixed(0)} px drifts from the ink '
        'anchor ${colorAnchor.toStringAsFixed(0)} px '
        '(want ${(colorAnchor / anchorLow).toStringAsFixed(0)}–'
        '${(colorAnchor / anchorHigh).toStringAsFixed(0)})',
      );
    }
    final (arcFraction, arcSpanDeg) = _arcCoverage(points, fit);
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
      colorAnchor: colorAnchor > 0 ? colorAnchor : null,
      rayCount: traceRays > 0 ? traceRays : null,
      radiusPeaks: tracePeaks,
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

/// One rim measurement, in working-pixel coordinates relative to
/// the voting center (the ray path) or normalized to the rim
/// radius (the fit's input — the estimator normalizes before
/// fitting).
class _RimPoint {
  const _RimPoint(this.x, this.y);
  final double x;
  final double y;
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

/// Median of [values] from index [from] on.
double _medianOf(Int32List values, int from) {
  final list = <int>[
    for (var i = math.max(0, from); i < values.length; i++) values[i],
  ];
  if (list.isEmpty) return 0;
  list.sort();
  return list[list.length ~/ 2].toDouble();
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

// -- The zone-color anchor -------------------------------------------

/// The WA colored-ink palette (gold, red, blue) — the rings that
/// pin the rim's scale. Black and white are deliberately absent:
/// dark backgrounds classify as black and white walls as white,
/// but nothing background-ish classifies as saturated ink.
const _coloredInk = <(int, int, int)>[
  (255, 214, 10), // gold (10/9)
  (227, 28, 35), // red (8/7)
  (0, 158, 224), // blue (6/5)
];

/// Ink-classification tolerance — the same value the photo-stats
/// tool has proven on the real debug photos (shading and JPEG must
/// not break it, backgrounds must not pass it).
const _inkTolerance = 80.0;

bool _isColoredInk(img.Image photo, int x, int y) {
  final p = photo.getPixel(x, y);
  for (final (r, g, b) in _coloredInk) {
    final d = math.sqrt(
      _square(p.r.toDouble() - r) +
          _square(p.g.toDouble() - g) +
          _square(p.b.toDouble() - b),
    );
    if (d <= _inkTolerance) return true;
  }
  return false;
}

/// Where the LONGEST contiguous run of colored-ink rings ends,
/// scanning from the center outward in working-resolution steps
/// (sampling the photo at full resolution). A standard 10-zone
/// face's gold→red→blue sequence is one long run ending at the
/// blue/black boundary, ≈0.6 of the rim; colored background beyond
/// the rim (a red wall) is a *separate* run after the uncolored
/// black/white zones and loses on length. The longest rather than
/// the first: the voting center can sit near a zone boundary, and
/// the straddle breaks the first run early (a center on the gold/
/// red seam read the anchor at 20 px instead of 118, 2026-12-17).
/// Zero when no run of at least three steps classifies — very dim
/// photos.
double _coloredRunEnd(
  img.Image photo,
  int factor,
  double centerX,
  double centerY,
  double maxRadius,
) {
  const angles = 36;
  var bestRunLength = 0;
  var bestRunEnd = 0.0;
  var run = 0;
  for (var r = 4.0; r <= maxRadius; r += 2) {
    var hits = 0;
    for (var a = 0; a < angles; a++) {
      final t = 2 * math.pi * a / angles;
      final x = ((centerX + r * math.cos(t)) * factor).floor().clamp(
        0,
        photo.width - 1,
      );
      final y = ((centerY + r * math.sin(t)) * factor).floor().clamp(
        0,
        photo.height - 1,
      );
      if (_isColoredInk(photo, x, y)) hits++;
    }
    if (hits / angles >= 0.5) {
      run++;
    } else {
      if (run > bestRunLength) {
        bestRunLength = run;
        bestRunEnd = r - 2;
      }
      run = 0;
    }
  }
  if (run > bestRunLength) {
    // A run still going at the scan edge — the face may fill the
    // frame; the run end is the scan limit.
    bestRunEnd = maxRadius;
    bestRunLength = run;
  }
  return bestRunLength >= 3 ? bestRunEnd : 0;
}

/// Nearest-pixel sample of a working-resolution gray buffer.
double _sampleGray(Float32List gray, int w, int h, double x, double y) {
  final xi = x.round().clamp(0, w - 1);
  final yi = y.round().clamp(0, h - 1);
  return gray[yi * w + xi];
}

/// The rim as a per-ray luminance transition, in working-pixel
/// coordinates relative to the center.
///
/// Between the ink anchor and beyond the expected rim, each ray
/// finds its brightest stretch — the white-paper ring, the one
/// bright thing between the dark ink zones inside and the
/// surroundings outside — and walks it outward until the
/// luminance falls and STAYS fallen (an arrow hole or a glare dip
/// recovers; the surroundings do not). That exit radius is the
/// rim on this ray. Rays that never find a permanent fall (a white
/// wall behind the boss) yield nothing, and the fit runs on the
/// rays that did.
///
/// A plateau level, not a gradient magnitude: the dim rim whose
/// gradual 28-px edge never made a histogram peak (the framed
/// debug photo) measures as well as a sharp one.
List<_RimPoint> _rayRimPoints(
  Float32List gray,
  int w,
  int h,
  double centerX,
  double centerY,
  double anchor,
) {
  const rays = 72;
  const persistPx = 10;
  // The scan must span an eccentric rim: the near side of a tilted
  // rim sits at ≈0.7× its mean radius, the far side up to ≈1.3×.
  // A 1.9-anchor cap cut the far side off on the framed photo
  // (14/72 rays, one-sided arc) — 2.2 covers it with margin.
  final scanLow = (anchor * 1.15).ceil();
  final scanHigh = (anchor * 2.2).floor();

  // Pass 1: every ray's samples and its plateau — the white-paper
  // brightness as a high quantile of the scan, not the max, so one
  // glare spike cannot set a threshold the paper itself then
  // fails. Then the global MEDIAN plateau: rays through glass
  // glare must not raise the threshold for everyone, and a
  // lighting gradient must not let bright rays starve dim ones —
  // each ray thresholds at min(its own, the median).
  final samplesPerRay = <List<double>>[];
  final plateaus = <double>[];
  final floors = <double>[];
  for (var a = 0; a < rays; a++) {
    final t = 2 * math.pi * a / rays;
    final ux = math.cos(t);
    final uy = math.sin(t);
    final samples = <double>[
      for (var r = scanLow; r <= scanHigh; r++)
        _sampleGray(gray, w, h, centerX + r * ux, centerY + r * uy),
    ];
    samplesPerRay.add(samples);
    final sorted = List<double>.of(samples)..sort();
    // The paper plateau as a high quantile (a gradual rim's ramp
    // eats much of the scan; p70 landed mid-ramp).
    plateaus.add(
      sorted[(sorted.length * 0.85).floor().clamp(0, sorted.length - 1)],
    );
    // The surroundings as the scan's outer end — beyond the rim by
    // construction (2.2× the anchor vs the rim's ~1.7×). The dark
    // ink zones INSIDE the scan must not set the floor: a surround
    // brighter than ink (a straw boss) then never crossed.
    final outerStart = math.max(0, samples.length - 10);
    var outerMin = samples.last;
    for (var i = outerStart; i < samples.length; i++) {
      if (samples[i] < outerMin) outerMin = samples[i];
    }
    floors.add(outerMin);
  }
  final sortedPlateaus = List<double>.of(plateaus)..sort();
  final medianPlateau = sortedPlateaus[sortedPlateaus.length ~/ 2];
  if (medianPlateau < 40) return const [];

  // Pass 2: walk each ray's plateau outward; the rim is where it
  // permanently ends.
  final points = <_RimPoint>[];
  for (var a = 0; a < rays; a++) {
    final t = 2 * math.pi * a / rays;
    final ux = math.cos(t);
    final uy = math.sin(t);
    final plateau = math.min(plateaus[a], medianPlateau);
    if (plateau < 40) continue; // nothing bright on this ray
    // The rim crossing at the MIDPOINT between the ray's bright
    // plateau (paper) and its dark floor (ink zones, mat): a fixed
    // offset below the plateau crossed the gradual dim-rim edge
    // several pixels past the geometric rim and biased every fall
    // high (~9% scale error, framed photo, 2026-12-17).
    final threshold = (plateau + floors[a]) / 2;
    final samples = samplesPerRay[a];

    var wasAbove = false;
    for (var i = 0; i < samples.length; i++) {
      final l = samples[i];
      if (l >= threshold) {
        wasAbove = true;
        continue;
      }
      if (!wasAbove) continue;
      var permanent = true;
      final checkTo = math.min(samples.length - 1, i + persistPx);
      for (var q = i + 1; q <= checkTo; q++) {
        if (samples[q] >= threshold) {
          permanent = false;
          break;
        }
      }
      if (permanent) {
        final r = (scanLow + i - 1).toDouble();
        points.add(_RimPoint(r * ux, r * uy));
        break;
      }
      // A recoverable dip — keep walking the plateau.
    }
  }
  return points;
}

// -- The rim fit -----------------------------------------------------

/// The rim as a harmonic polar curve, fitted to (angle, radius)
/// measurements:
/// `r(θ) = R + c1·cosθ + s1·sinθ + c2·cos2θ + s2·sin2θ`
/// (normalized: R in units of the rim radius).
///
/// The first harmonics absorb the center offset — a circle seen
/// off-center reads as a first-harmonic radius modulation — and
/// the second harmonics the eccentricity of a tilted rim. One
/// linear equation per rim point: no degenerate-conic failures,
/// and no subset collapse. This is the classic star-scan fit from
/// metrology; it replaced a direct conic OLS that a single garbage
/// ray could pull off the true rim, after which the trim amputated
/// the legitimate spread instead of the garbage (58 rays → 17
/// inliers on the framed debug photo, 2026-12-17).
class _RimFit {
  const _RimFit({
    required this.centerX,
    required this.centerY,
    required this.semiMajor,
    required this.semiMinor,
    required this.majorAngle,
    required this.coefficients,
  });

  /// Fitted center offset from the voting center, normalized units
  /// (rim radius = 1).
  final double centerX;
  final double centerY;

  /// Semi-axes, normalized units, and the major-axis direction in
  /// radians.
  final double semiMajor;
  final double semiMinor;
  final double majorAngle;

  /// (R, c1, s1, c2, s2).
  final List<double> coefficients;

  /// The model's radius at [theta], normalized units.
  double radiusAt(double theta) =>
      coefficients[0] +
      coefficients[1] * math.cos(theta) +
      coefficients[2] * math.sin(theta) +
      coefficients[3] * math.cos(2 * theta) +
      coefficients[4] * math.sin(2 * theta);
}

/// Fits the harmonic rim. Null when the system is degenerate or
/// the result is not a closed rim (R ≤ 0, or eccentricity beyond
/// the ~2:1 the plausibility gate allows anyway).
_RimFit? _fitRim(List<_RimPoint> points) {
  final n = List.generate(5, (_) => List.filled(5, 0.0));
  final q = List.filled(5, 0.0);
  for (final p in points) {
    final theta = math.atan2(p.y, p.x);
    final r = math.sqrt(p.x * p.x + p.y * p.y);
    final row = [
      1.0,
      math.cos(theta),
      math.sin(theta),
      math.cos(2 * theta),
      math.sin(2 * theta),
    ];
    for (var j = 0; j < 5; j++) {
      q[j] += row[j] * r;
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
  final r0 = p[0];
  final c1 = p[1];
  final s1 = p[2];
  final c2 = p[3];
  final s2 = p[4];
  if (r0 <= 0) return null;
  final ecc = math.sqrt(c2 * c2 + s2 * s2) / r0;
  if (ecc >= 1 / 3) return null;
  return _RimFit(
    centerX: c1,
    centerY: s1,
    semiMajor: r0 * (1 + ecc),
    semiMinor: r0 * (1 - ecc),
    majorAngle: 0.5 * math.atan2(s2, c2),
    coefficients: p,
  );
}

/// Radial residual (|measured − model|) of every point against
/// [fit], then the subset within the cut and its mean absolute
/// residual. The 2% floor keeps tight fits from trimming
/// themselves apart: a partial arc's fit is slightly
/// ill-conditioned, and a pure 2σ rule nibbles the arc ends round
/// over round (diagnosed on the partial-rim synthetic: 53 rays →
/// 24 in three rounds). Real outliers sit far above the floor.
(List<_RimPoint>, double) _trimRim(_RimFit fit, List<_RimPoint> points) {
  final residuals = Float32List(points.length);
  var sum = 0.0;
  for (var j = 0; j < points.length; j++) {
    final p = points[j];
    final theta = math.atan2(p.y, p.x);
    final r = math.sqrt(p.x * p.x + p.y * p.y);
    final res = (r - fit.radiusAt(theta)).abs();
    residuals[j] = res;
    sum += res;
  }
  final mean = sum / points.length;
  var variance = 0.0;
  for (final r in residuals) {
    variance += _square(r - mean);
  }
  final sigma = math.sqrt(variance / points.length);
  // The 5% floor is the measured ray noise on real photos (~7 px
  // on a 148-px rim): below it, the trim shaves genuine scatter
  // round over round (58 rays → 20 inliers on the framed photo)
  // and before it existed, tight fits nibbled partial arcs apart.
  // Real outliers sit far above it.
  final cut = math.max(2 * sigma, 0.05);
  final kept = <_RimPoint>[
    for (var j = 0; j < points.length; j++)
      if (residuals[j] <= cut) points[j],
  ];
  if (kept.isEmpty) return (points, mean);
  var keptSum = 0.0;
  for (var j = 0; j < points.length; j++) {
    if (residuals[j] <= cut) keptSum += residuals[j];
  }
  return (kept, keptSum / kept.length);
}

/// Angular coverage of the final rim points around the fitted
/// center (normalized space): the occupied fraction of 36
/// ten-degree bins, and the span they extend over (360° minus the
/// largest empty gap).
(double, double) _arcCoverage(List<_RimPoint> points, _RimFit fit) {
  final bins = List.filled(36, false);
  for (final p in points) {
    final angle = math.atan2(p.y - fit.centerY, p.x - fit.centerX);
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
