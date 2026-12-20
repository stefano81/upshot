/// The OpenCV recognition engine: the same hole-finding strategy as
/// `DartCvEngine`, on OpenCV primitives.
///
/// Both engines exist so their real-world accuracy can be compared
/// (the settings panel selects the provider), and they deliberately
/// share the algorithm — sign-agnostic local contrast at the known
/// hole scale (see the DartCvEngine library docs for the rationale)
/// — so the comparison isolates the platform, not the method:
///
/// - Rec. 601 grayscale into a `cv.Mat`;
/// - inner/outer box means via `boxFilter`; saturating 8-bit
///   subtraction splits the signs (each response keeps only its
///   positive side — dark-on-light and light-on-black);
/// - each sign thresholded, its contours found (`RETR_LIST` — the
///   zone-boundary rings make everything near the center a nested
///   contour that `RETR_EXTERNAL` would silently drop), and every
///   contour filtered by area window, fitted-ellipse axis ratio
///   (curved ring fragments hug the face's rings and only an
///   ellipse exposes their elongation), minimum-rectangle fill, and
///   radial position;
/// - the response at a candidate's shape center scales into the
///   confidence.
///
/// The shape filter differs from the Dart engine's second-moment
/// eccentricity in mechanism (fitted-ellipse axes instead of
/// weighted eigenvalues) but not in intent or strictness: holes are
/// small roundish disks, zone boundaries are long thin strips.
///
/// Requires the opencv_dart native library (built by its
/// native-assets hook). Where it cannot load, [isAvailable] reports
/// false and callers should fall back to the pure-Dart engine.
library;

import 'dart:math' as math;

import 'package:opencv_dart/opencv_dart.dart' as cv;

import 'engine.dart';

class OpenCvEngine implements ArrowRecognitionEngine {
  const OpenCvEngine({
    this.contrastThreshold = 24,
    this.confidenceContrast = 96,
  });

  @override
  RecognitionEngineId get id => RecognitionEngineId.openCv;

  /// Minimum inner-vs-outer luminance difference (0–255) for a blob
  /// to count as a hole candidate.
  final double contrastThreshold;

  /// The luminance difference a clean, well-centered hole produces;
  /// the response at a candidate's centroid is scaled by this into
  /// the 0–1 confidence.
  final double confidenceContrast;

  /// Whether the OpenCV native library answers — the graceful-skip
  /// entry point for tests and the fallback signal for the settings
  /// panel.
  static bool get isAvailable {
    try {
      return cv.openCvVersion().startsWith('4.');
    } catch (_) {
      return false;
    }
  }

  @override
  Future<List<ArrowCandidate>> detectArrows(RecognitionImage recognition) {
    // OpenCV calls are FFI-fast; the Future is the engine contract,
    // not an isolation promise.
    return Future.value(_detect(recognition));
  }

  List<ArrowCandidate> _detect(RecognitionImage recognition) {
    final image = recognition.image;
    final width = image.width;
    final height = image.height;

    final hole = recognition.holeDiameterPx;
    final innerHalf = math.max(1, (hole / 2).round());
    final outerHalf = math.max(innerHalf + 1, (1.5 * hole).round());

    // Native handles are process-global; Dart's GC cannot reclaim
    // them, so every exit path — including exceptions thrown mid-way
    // (a bad Mat shape, say) — must dispose. Registered as they are
    // created, run in the finally below.
    final dispose = <void Function()>[];
    try {
      final gray = cv.Mat.fromList(height, width, cv.MatType.CV_8UC1, [
        for (final p in image)
          (0.299 * p.r + 0.587 * p.g + 0.114 * p.b).round(),
      ]);
      dispose.add(gray.dispose);

      // Saturating 8-bit subtraction splits the signs: dark = max(
      // outer − inner, 0), light = max(inner − outer, 0).
      final inner = cv.boxFilter(gray, cv.MatType.CV_8U, (
        2 * innerHalf + 1,
        2 * innerHalf + 1,
      ));
      dispose.add(inner.dispose);
      final outer = cv.boxFilter(gray, cv.MatType.CV_8U, (
        2 * outerHalf + 1,
        2 * outerHalf + 1,
      ));
      dispose.add(outer.dispose);
      final responses = [outer.subtractMat(inner), inner.subtractMat(outer)];
      dispose.addAll([for (final r in responses) r.dispose]);

      final holeArea = math.pi * hole * hole / 4;
      final center = (math.min(width, height) - 1) / 2;
      final candidates = <ArrowCandidate>[];
      for (final response in responses) {
        final (_, mask) = cv.threshold(
          response,
          contrastThreshold,
          255,
          cv.THRESH_BINARY,
        );
        dispose.add(mask.dispose);
        // RETR_LIST, not RETR_EXTERNAL: the zone-boundary strips
        // form closed rings around the center, and RETR_EXTERNAL
        // treats everything spatially inside a ring as a child
        // contour and drops it — including the actual holes.
        // RETR_LIST returns every boundary; ring curves die on the
        // area filter below (their enclosed area is huge), hole
        // blobs survive.
        final (contours, hierarchy) = cv.findContours(
          mask,
          cv.RETR_LIST,
          cv.CHAIN_APPROX_SIMPLE,
        );
        dispose.addAll([contours.dispose, hierarchy.dispose]);
        for (final contour in contours) {
          final area = cv.contourArea(contour);
          if (area < 0.05 * holeArea || area > 3 * holeArea) continue;
          // Rotation-invariant shape: a hole blob is a small
          // roundish disk; zone-boundary fragments are strips —
          // possibly CURVED (they hug the rings), which a
          // minimum-area rectangle can miss (a crescent gets a
          // square-ish rect) but a fitted ellipse exposes
          // (elongated axes). The ellipse needs five contour
          // points; smaller specks die on the area floor first.
          if (contour.length < 5) continue;
          final ellipse = cv.fitEllipse(contour);
          // Degenerate (near-collinear) contours fit to NaN geometry,
          // and NaN fails every comparison below — guard explicitly
          // or the .round() at the sampling site throws.
          if (!ellipse.center.x.isFinite ||
              !ellipse.center.y.isFinite ||
              !ellipse.size.width.isFinite ||
              !ellipse.size.height.isFinite) {
            continue;
          }
          final major = math.max(ellipse.size.width, ellipse.size.height);
          final minor = math.min(ellipse.size.width, ellipse.size.height);
          if (minor <= 0 || major / minor > 2.2) continue;
          final rect = cv.minAreaRect(contour);
          if (area / (rect.size.width * rect.size.height) < 0.4) continue;
          final shapeCenter = ellipse.center;
          final dx = shapeCenter.x - center;
          final dy = shapeCenter.y - center;
          if (math.sqrt(dx * dx + dy * dy) > center * 1.15) continue;
          final peak = response.atNum(
            shapeCenter.y.round().clamp(0, height - 1),
            shapeCenter.x.round().clamp(0, width - 1),
          );
          candidates.add(
            ArrowCandidate(
              spot: 0,
              x: 2 * shapeCenter.x / (width - 1) - 1,
              y: 2 * shapeCenter.y / (height - 1) - 1,
              confidence: (peak / confidenceContrast).clamp(0.0, 1.0),
            ),
          );
        }
      }

      candidates.sort((a, b) => b.confidence.compareTo(a.confidence));
      return candidates;
    } finally {
      for (final cleanup in dispose) {
        cleanup();
      }
    }
  }
}
