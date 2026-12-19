/// Automatic face calibration, stage 3: the zone-color radial
/// profile (issue #21) — the inner-ring refinement of the
/// calibration family.
///
/// The first two stages measure the RIM: the contour estimator
/// needs a connected rim edge, the gradient-voting estimator a
/// rim's worth of arc evidence at the ink-implied scale. Both fail
/// when the rim itself is not there to measure — a close-up clips
/// it out of the frame, a blended rim (dim indoor, busy background
/// at the boss edge) never concentrates into peaks or plateau
/// crossings. This estimator does not need the rim at all: it
/// measures the INNER zone boundaries directly, reading where the
/// gold→red→blue ink run ends — the radial color profile that
/// tool/photo_stats_test.dart validated on the debug photos. On a
/// standard 10-zone face that boundary sits at 0.6 of the rim; on
/// the 5-ring 3-spot and 6-ring compound faces the ink tiles the
/// full radius and the boundary IS the rim. The ratio is the
/// face's ([TargetFace.inkRunEndRadius]), so the measured
/// boundary ellipse pins the rim (and the calibration) by
/// division — #21 and #32
/// converged on the zone-color direction by design, and this is
/// that direction operating on its own, rim-free.
///
/// Stages: ink census (subsampled classification, the ink centroid
/// as the coarse center) → the ring-share radial profile (at each
/// radius, the fraction of the ring's angles that classify as ink;
/// the longest ≥50% run is the ink annulus, and where it ends is
/// the boundary's scale — ring consensus, not per-ray persistence,
/// because inter-ink boundary smears are constant-width in pixels
/// and break single rays while the ring as a whole reads through
/// them; this is the voting estimator's color anchor operating as
/// a measurement) → windowed per-ray refinement (each ray's own
/// boundary crossing inside [0.7, 1.3]× the ring scale — per-ray
/// radii carry the tilt and eccentricity, and the window's known
/// scale makes the ray gap budget generous where it must be) →
/// the shared harmonic ring fit with iterative outlier trimming
/// (ring_fit.dart) → one center-refinement pass when the fit says
/// the coarse center was materially off (the census centroid is
/// weaker evidence than the voting accumulator) → the family's
/// plausibility gates and the same four-correspondence homography,
/// with the rim derived as boundary ÷ the face's ink-run end.
///
/// What it needs and what it catches: classifiable ink. A
/// moderately dim photo keeps saturated ink within tolerance while
/// its rim edge fades, and a clipped close-up keeps the inner
/// rings while the rim is simply not in the frame — both
/// calibrate here (the first unprocessed debug photo is the live
/// case: both rim-measuring stages reject it, this one accepts).
/// A photo whose warm zones wash out entirely (the framed debug
/// photo: gold 0.1%, red 0.6% of pixels) leaves the ink annulus
/// too broken to run — rejected with the reason; the voting
/// stage's color-blind path owns very dim photos anyway.
///
/// Pure Dart (package:image only), one spot in frame like the rest
/// of the v1 recognition scope — the face parameter carries the
/// ink-run geometry, so 5-ring 3-spot and 6-ring compound spots
/// calibrate exactly like 10-zone ones. v1 is affine
/// like its siblings — a second concentric boundary measured per
/// ray is the open perspective follow-up. Contract: [estimate]
/// returns a homography, or null so the chain falls through to
/// manual taps; every rejection is named in [ZoneProfileResult].
library;

import 'dart:math' as math;

import 'package:image/image.dart' as img;

import '../domain/target_face.dart';
import '../photos/homography.dart';
import 'gradient_voting.dart';
import 'ring_fit.dart';
import 'wa_ink.dart';

/// One estimate's outcome: the homography on success, the named
/// rejection on failure, and the stage numbers the debug harness
/// prints (tool/recognition_debug_test.dart). The app reads only
/// [homography]/[rejection].
class ZoneProfileResult {
  const ZoneProfileResult({
    required this.workingWidth,
    required this.workingHeight,
    required this.inkSampleCount,
    required this.inkShare,
    this.center,
    this.runStart,
    this.runEnd,
    this.rayCount,
    this.boundaryMedian,
    this.centerRefined,
    this.inlierCount,
    this.arcFraction,
    this.arcSpanDeg,
    this.fitMeanAbsResidual,
    this.ellipse,
    this.homography,
    this.rejection,
  });

  /// Working-resolution size (the profile's step and ray spacing;
  /// color samples come from the full-resolution photo).
  final int workingWidth;
  final int workingHeight;

  /// Ink-classified samples in the census, and their share of all
  /// samples — the coarse-center evidence.
  final int inkSampleCount;
  final double inkShare;

  /// The center the profile was measured from (working px — the
  /// refined one when refinement ran).
  final (double, double)? center;

  /// The ink annulus the ring-share profile found: where the ≥50%
  /// run started and ended (working px) — the boundary scale is
  /// [runEnd].
  final double? runStart;
  final double? runEnd;

  /// Rays that measured a boundary crossing inside the window,
  /// and the median of those crossings (working px).
  final int? rayCount;
  final double? boundaryMedian;

  /// Whether the center-refinement pass ran.
  final bool? centerRefined;

  /// Fit inliers surviving the final trim, their angular coverage
  /// (occupied 10° bins / 36) and span, and the fit's mean
  /// absolute residual in boundary radii.
  final int? inlierCount;
  final double? arcFraction;
  final double? arcSpanDeg;
  final double? fitMeanAbsResidual;

  /// The derived RIM ellipse, photo-pixel units (success only) —
  /// the claim the calibration overlay checks.
  final FittedEllipse? ellipse;

  /// The calibration (photo pixels → face space), or null.
  final Homography? homography;

  /// Why the estimate was rejected, when it was.
  final String? rejection;
}

/// Zone-color radial-profile calibration. See the library docs for
/// the technique and its place in the calibration chain.
class ZoneProfileEstimator {
  const ZoneProfileEstimator({
    this.maxAxisRatio = 2.0,
    this.maxWorkingSize = 768,
    this.ringAngles = 36,
    this.ringStep = 2.0,
    this.minRunSteps = 10,
    this.maxRunStartFraction = 0.5,
    this.rayCount = 72,
    this.minRayCount = 12,
    this.rayWindowLow = 0.65,
    this.rayWindowHigh = 1.8,
    this.rayGapFraction = 0.2,
    this.fitIterations = 3,
    this.minArcFraction = 0.2,
    this.minArcSpanDeg = 90,
    this.inkEndFaceRadius,
    this.refineCenterBeyond = 0.1,
    this.minInkShare = 0.002,
  });

  /// Reject absurdly eccentric boundary fits — same gate as the
  /// family's other estimators.
  final double maxAxisRatio;

  /// Long-side cap for the working resolution (profile step and
  /// ray spacing; color samples stay full-resolution).
  final int maxWorkingSize;

  /// Angles sampled per radius ring in the share profile.
  final int ringAngles;

  /// Radius step of the share profile, working px.
  final double ringStep;

  /// The ink annulus must span at least this many profile steps —
  /// a floating colored ring in the boss is a thin run and loses
  /// here, the face's zones (a third of the boundary radius and
  /// more) never do.
  final int minRunSteps;

  /// The ≥50% run must start within this fraction of its end:
  /// real zone ink begins in gold or red (0 and 0.33 of the
  /// boundary), so a later start is not the face's zones — it is
  /// colored structure around a washed-out face (the framed debug
  /// photo's blue-gray wall read a run starting at 0.62 and
  /// produced a confident wrong calibration before this gate
  /// existed). A blue-only face (warm zones gone, run starting at
  /// 0.67) is deliberately rejected with it: indistinguishable
  /// from a wall, and the voting stage's color-blind path owns
  /// very dim photos anyway.
  final double maxRunStartFraction;

  /// Rays refining the boundary crossing.
  final int rayCount;

  /// Minimum rays with a crossing after robust seeding.
  final int minRayCount;

  /// The per-ray refinement window around the ring scale: a ray
  /// reports its crossing only inside
  /// [rayWindowLow, rayWindowHigh] × the ring-derived run end. The
  /// high side must cover a SHORT ring read (an ink-ink smear that
  /// dips the ring share below 50% ends the run at red/blue, 0.67
  /// of the true boundary) PLUS the gap budget's room to expire
  /// past the crossing: 1.53 + 0.2 ≈ 1.8. The low side never
  /// matters much — the gap budget, not the window, decides where
  /// the crossing is.
  final double rayWindowLow;
  final double rayWindowHigh;

  /// A ray's crossing needs ink to stop for this fraction of the
  /// ring-derived boundary — comfortably above constant-width
  /// smears and arrow holes, safely below the black zone behind
  /// blue (a third of the boundary).
  final double rayGapFraction;

  /// Fit → trim → refit rounds.
  final int fitIterations;

  /// Minimum fraction of occupied 10° angular bins around the
  /// fitted center, and the minimum span they must cover — the
  /// family's arc gates.
  final double minArcFraction;
  final int minArcSpanDeg;

  /// Where the ink run ends as a fraction of the rim on the face
  /// geometry — the rim is derived as boundary ÷ this. Null (the
  /// default) derives it per estimate from the face
  /// ([TargetFace.inkRunEndRadius]): 0.6 on a standard 10-zone face
  /// (blue/black boundary), 1.0 on the 5-ring 3-spot and 6-ring
  /// compound faces whose ink tiles the full radius. An explicit
  /// value overrides the face, for tests.
  final double? inkEndFaceRadius;

  /// Re-measure from the fitted center when the first fit's
  /// center offset exceeds this many boundary radii.
  final double refineCenterBeyond;

  /// Minimum ink share of the census for a believable face at all.
  final double minInkShare;

  /// Estimates the photo-pixel → face-space homography, or null
  /// (see [estimateDetailed] for the full trace). [face] supplies
  /// the ink-run geometry the rim is derived from.
  Homography? estimate(img.Image photo, TargetFace face) =>
      estimateDetailed(photo, face).homography;

  /// The full estimate, trace numbers included.
  ZoneProfileResult estimateDetailed(img.Image photo, TargetFace face) {
    final inkEnd = inkEndFaceRadius ?? face.inkRunEndRadius;
    final factor = math.max(
      1,
      (math.max(photo.width, photo.height) / maxWorkingSize).ceil(),
    );
    final w = math.max(16, (photo.width / factor).round());
    final h = math.max(16, (photo.height / factor).round());

    // -- Stage 1: ink census, the coarse center ----------------------
    // The centroid of the ink is a disk's center to first order;
    // its weakness (a colored background dragging it) is what the
    // refinement pass and the coherence gates exist for.
    var inkCount = 0;
    var sumX = 0.0;
    var sumY = 0.0;
    var samples = 0;
    for (var y = 0; y < photo.height; y += factor) {
      for (var x = 0; x < photo.width; x += factor) {
        samples++;
        if (isColoredInk(photo, x, y)) {
          inkCount++;
          sumX += x;
          sumY += y;
        }
      }
    }
    final inkShare = samples == 0 ? 0.0 : inkCount / samples;
    ZoneProfileResult fail(String reason) => ZoneProfileResult(
      workingWidth: w,
      workingHeight: h,
      inkSampleCount: inkCount,
      inkShare: inkShare,
      rejection: reason,
    );
    if (inkCount < 100 || inkShare < minInkShare) {
      return fail(
        'ink census too thin ($inkCount samples, '
        '${(100 * inkShare).toStringAsFixed(2)}% of the photo) — no '
        'classifiable zone structure',
      );
    }
    var centerX = sumX / inkCount / factor;
    var centerY = sumY / inkCount / factor;

    // -- Stages 2–4: ring profile, windowed rays, fit, refinement -----
    var refined = false;
    List<RingPoint>? points;
    var boundaryMedian = 0.0;
    RingFit? fit;
    var traceRunStart = 0.0;
    var traceRunEnd = 0.0;
    var traceRays = 0;
    var traceResidual = 0.0;

    for (var pass = 0; pass < 2; pass++) {
      // The ring-share profile: the ink annulus and its end.
      final run = _inkAnnulus(photo, factor, w, h, centerX, centerY);
      if (run == null) {
        return ZoneProfileResult(
          workingWidth: w,
          workingHeight: h,
          inkSampleCount: inkCount,
          inkShare: inkShare,
          center: (centerX, centerY),
          centerRefined: refined,
          rejection:
              'no contiguous ink annulus around the center (colored '
              'background, or ink too broken up to run)',
        );
      }
      final (runStart, runEnd) = run;
      if (runStart > maxRunStartFraction * runEnd) {
        return ZoneProfileResult(
          workingWidth: w,
          workingHeight: h,
          inkSampleCount: inkCount,
          inkShare: inkShare,
          center: (centerX, centerY),
          runStart: runStart,
          runEnd: runEnd,
          centerRefined: refined,
          rejection:
              'ink run starts at ${runStart.toStringAsFixed(0)} px '
              '(${(runStart / runEnd).toStringAsFixed(2)}× its '
              '${runEnd.toStringAsFixed(0)} px end) — colored structure '
              'around a washed-out face, not zone ink',
        );
      }
      traceRunStart = runStart;
      traceRunEnd = runEnd;

      final measured = _windowedRayEnds(
        photo,
        factor,
        centerX,
        centerY,
        runEnd,
      );
      if (measured.isEmpty) {
        return ZoneProfileResult(
          workingWidth: w,
          workingHeight: h,
          inkSampleCount: inkCount,
          inkShare: inkShare,
          center: (centerX, centerY),
          runStart: runStart,
          runEnd: runEnd,
          centerRefined: refined,
          rejection:
              'no ray crossed the boundary inside '
              '[$rayWindowLow, $rayWindowHigh]×${runEnd.toStringAsFixed(0)} px',
        );
      }
      final radii = <double>[
        for (final p in measured) math.sqrt(p.x * p.x + p.y * p.y),
      ]..sort();
      boundaryMedian = radii[radii.length ~/ 2];
      // Robust seeding, as the voting estimator's ray path: one
      // garbage radius (a shadowed sector, a glare patch) otherwise
      // pulls the first fit and the trim amputates the legitimate
      // spread instead of the garbage.
      final seeded = <RingPoint>[
        for (final p in measured)
          if ((math.sqrt(p.x * p.x + p.y * p.y) - boundaryMedian).abs() <=
              0.25 * boundaryMedian)
            p,
      ];
      traceRays = seeded.length;
      if (seeded.length < minRayCount) {
        return ZoneProfileResult(
          workingWidth: w,
          workingHeight: h,
          inkSampleCount: inkCount,
          inkShare: inkShare,
          center: (centerX, centerY),
          runStart: runStart,
          runEnd: runEnd,
          rayCount: measured.length,
          boundaryMedian: boundaryMedian,
          centerRefined: refined,
          rejection:
              'ink rays incoherent (${seeded.length}/${measured.length} '
              'within 25% of the median crossing)',
        );
      }
      var working = [
        for (final p in seeded)
          RingPoint(p.x / boundaryMedian, p.y / boundaryMedian),
      ];
      RingFit? fitted;
      for (var round = 0; round < fitIterations; round++) {
        final candidate = fitRing(working);
        if (candidate == null) break;
        fitted = candidate;
        final (kept, meanAbsResidual) = trimRing(fitted, working);
        traceResidual = meanAbsResidual;
        if (kept.length == working.length || kept.length < minRayCount) {
          break;
        }
        working = kept;
      }
      fit = fitted;
      points = working;
      if (fitted == null) {
        return ZoneProfileResult(
          workingWidth: w,
          workingHeight: h,
          inkSampleCount: inkCount,
          inkShare: inkShare,
          center: (centerX, centerY),
          runStart: runStart,
          runEnd: runEnd,
          rayCount: seeded.length,
          boundaryMedian: boundaryMedian,
          centerRefined: refined,
          rejection:
              'boundary fit degenerate — not a closed ring '
              '(${working.length} ray points)',
        );
      }

      // The refinement: a materially-off measurement center
      // distorts what the second harmonics read (the census
      // centroid is weaker evidence than the voting accumulator).
      // Re-measure from where the fit says the center actually is,
      // once — the second pass's profile and rays are then
      // concentric with the boundary, and its fit is the one that
      // ships.
      final offset = math.sqrt(
        fitted.centerX * fitted.centerX + fitted.centerY * fitted.centerY,
      );
      if (pass == 0 && offset > refineCenterBeyond) {
        centerX += fitted.centerX * boundaryMedian;
        centerY += fitted.centerY * boundaryMedian;
        refined = true;
        continue;
      }
      break;
    }

    // -- Stage 5: gates + the derived rim ------------------------------
    final semiMajor = math.max(fit!.semiMajor, fit.semiMinor);
    final semiMinor = math.min(fit.semiMajor, fit.semiMinor);
    ZoneProfileResult gate(
      double? arcFraction,
      double? arcSpanDeg,
      String reason,
    ) => ZoneProfileResult(
      workingWidth: w,
      workingHeight: h,
      inkSampleCount: inkCount,
      inkShare: inkShare,
      center: (centerX, centerY),
      runStart: traceRunStart,
      runEnd: traceRunEnd,
      rayCount: traceRays,
      boundaryMedian: boundaryMedian,
      centerRefined: refined,
      inlierCount: points!.length,
      arcFraction: arcFraction,
      arcSpanDeg: arcSpanDeg,
      fitMeanAbsResidual: traceResidual > 0 ? traceResidual : null,
      rejection: reason,
    );

    if (semiMinor <= 0 || semiMajor / semiMinor > maxAxisRatio) {
      return gate(
        null,
        null,
        'boundary fit too eccentric '
        '(${(semiMajor / semiMinor).toStringAsFixed(2)} > $maxAxisRatio)',
      );
    }
    // Photo-pixel geometry: normalized units × boundary radius
    // (working px) × downsample factor; the rim is the boundary on
    // the face geometry (0.6 of the rim on a standard 10-zone face,
    // the rim itself on the 5-ring/6-ring faces).
    final boundaryPhotoRadius = boundaryMedian * factor;
    final rimPhotoRadius = boundaryPhotoRadius / inkEnd;
    final majorPhoto = 2 * semiMajor * rimPhotoRadius;
    if (majorPhoto < math.min(photo.width, photo.height) / 8) {
      return gate(
        null,
        null,
        'derived rim too small (${majorPhoto.toStringAsFixed(0)} px)',
      );
    }
    final centerPhotoX = (centerX + fit.centerX * boundaryMedian) * factor;
    final centerPhotoY = (centerY + fit.centerY * boundaryMedian) * factor;
    final margin = majorPhoto;
    if (centerPhotoX < -margin ||
        centerPhotoX > photo.width + margin ||
        centerPhotoY < -margin ||
        centerPhotoY > photo.height + margin) {
      return gate(null, null, 'boundary center outside the frame');
    }
    // The fit must sit at the measured boundary scale, not on some
    // inner leak the seeding missed.
    final fittedMeanRadius = (semiMajor + semiMinor) / 2;
    if (fittedMeanRadius < 0.85 || fittedMeanRadius > 1.15) {
      return gate(
        null,
        null,
        'fit scale ${fittedMeanRadius.toStringAsFixed(2)}× boundary — '
        'slid off the crossings',
      );
    }
    final (arcFraction, arcSpanDeg) = arcCoverage(points!, fit);
    if (arcFraction < minArcFraction || arcSpanDeg < minArcSpanDeg) {
      return gate(
        arcFraction,
        arcSpanDeg,
        'arc coverage too thin (${(100 * arcFraction).round()}% of bins, '
        '${arcSpanDeg.round()}° span)',
      );
    }

    // The same four-correspondence construction the family uses:
    // the derived rim's axis extremes ↔ the face's cardinals.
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
    return ZoneProfileResult(
      workingWidth: w,
      workingHeight: h,
      inkSampleCount: inkCount,
      inkShare: inkShare,
      center: (centerX, centerY),
      runStart: traceRunStart,
      runEnd: traceRunEnd,
      rayCount: traceRays,
      boundaryMedian: boundaryMedian,
      centerRefined: refined,
      inlierCount: points.length,
      arcFraction: arcFraction,
      arcSpanDeg: arcSpanDeg,
      fitMeanAbsResidual: traceResidual > 0 ? traceResidual : null,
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

  /// The ink annulus as the ring-share profile sees it: scanning
  /// radii outward from the center in [ringStep] working-px steps,
  /// a radius is INK when at least half of its [ringAngles]
  /// samples classify. The longest such run is the face's
  /// gold→red→blue annulus (a colored background beyond the
  /// uncolored black/white zones is a separate, shorter run; a
  /// floating decoy ring is a thin one). Returns (start, end) in
  /// working px, or null when no run of [minRunSteps] steps
  /// classifies. The start plausibility is the caller's gate — it
  /// earns its own named rejection.
  ///
  /// Ring consensus rather than per-ray persistence, because the
  /// smears between two ink zones (red↔blue blends classify as
  /// neither) are constant-width in pixels: they break single rays
  /// at any fixed gap budget, while the ring as a whole keeps
  /// enough classifying angles through them — the same property
  /// that makes the voting estimator's color anchor work on the
  /// real photos.
  (double, double)? _inkAnnulus(
    img.Image photo,
    int factor,
    int w,
    int h,
    double centerX,
    double centerY,
  ) {
    final maxRadius = math.sqrt(
      math.max(centerX, w - centerX) * math.max(centerX, w - centerX) +
          math.max(centerY, h - centerY) * math.max(centerY, h - centerY),
    );

    bool inkAt(double r, double theta) {
      final x = ((centerX + r * math.cos(theta)) * factor).floor().clamp(
        0,
        photo.width - 1,
      );
      final y = ((centerY + r * math.sin(theta)) * factor).floor().clamp(
        0,
        photo.height - 1,
      );
      return isColoredInk(photo, x, y);
    }

    // One pass: the share per radius, tracked as runs on the fly.
    var bestStart = -1.0;
    var bestEnd = -1.0;
    var bestLength = 0;
    var runStart = -1.0;
    var runLength = 0;
    for (var r = 4.0; r <= maxRadius; r += ringStep) {
      var hits = 0;
      for (var a = 0; a < ringAngles; a++) {
        if (inkAt(r, 2 * math.pi * a / ringAngles)) hits++;
      }
      if (hits * 2 >= ringAngles) {
        if (runStart < 0) runStart = r;
        runLength++;
      } else {
        if (runStart >= 0 && runLength > bestLength) {
          bestLength = runLength;
          bestStart = runStart;
          bestEnd = r - ringStep;
        }
        runStart = -1.0;
        runLength = 0;
      }
    }
    if (runStart >= 0 && runLength > bestLength) {
      // A run still going at the scan edge.
      bestLength = runLength;
      bestStart = runStart;
      bestEnd = maxRadius;
    }
    if (bestLength < minRunSteps) return null;
    return (bestStart, bestEnd);
  }

  /// The per-ray boundary crossings inside the window around the
  /// ring scale [ringEnd]: each ray walks
  /// [rayWindowLow, rayWindowHigh] × ringEnd and reports its LAST
  /// ink sample before ink stops for longer than
  /// [rayGapFraction] × ringEnd — per-ray radii carry the tilt and
  /// eccentricity the ellipse fit needs. Rays that never see ink,
  /// or see it continue through the whole window (the boundary
  /// clipped out of the frame), yield nothing.
  List<RingPoint> _windowedRayEnds(
    img.Image photo,
    int factor,
    double centerX,
    double centerY,
    double ringEnd,
  ) {
    final scanLow = rayWindowLow * ringEnd;
    final scanHigh = rayWindowHigh * ringEnd;
    final gapBudget = rayGapFraction * ringEnd;
    final points = <RingPoint>[];
    for (var a = 0; a < rayCount; a++) {
      final theta = 2 * math.pi * a / rayCount;
      final ux = math.cos(theta);
      final uy = math.sin(theta);

      bool inkAt(double r) {
        final x = ((centerX + r * ux) * factor).floor().clamp(
          0,
          photo.width - 1,
        );
        final y = ((centerY + r * uy) * factor).floor().clamp(
          0,
          photo.height - 1,
        );
        return isColoredInk(photo, x, y);
      }

      var lastInk = -1.0;
      var runEnd = -1.0;
      for (var r = scanLow; r <= scanHigh; r += 1) {
        if (inkAt(r)) {
          lastInk = r;
          continue;
        }
        if (lastInk < 0) continue;
        if (r - lastInk > gapBudget) {
          runEnd = lastInk;
          break;
        }
      }
      if (runEnd < 0 || runEnd < scanLow) continue;
      points.add(RingPoint(runEnd * ux, runEnd * uy));
    }
    return points;
  }
}
