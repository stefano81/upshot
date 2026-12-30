/// Recognition engines: photos in, arrow candidates out
/// (docs/DESIGN.md, "Recognition").
///
/// This is the seam that keeps recognition swappable. The
/// confirmation layer (photo scoring view + hole subtraction) talks
/// only to [ArrowRecognitionEngine], never to a concrete detector —
/// so the pure-Dart and OpenCV implementations are interchangeable
/// and a remote engine can slot in later without touching callers.
///
/// Contract (docs/DESIGN.md):
/// - the input is the *perspective-corrected* target photo: rectified
///   to face space before the engine sees it (see `rectifyToFace`);
/// - the engine returns EVERY hole detected — including ones that
///   match already-counted arrows; reconciling against history is the
///   confirmation layer's job ("Hole subtraction"), never the
///   engine's;
/// - the engine NEVER writes to the database. Recognition output is
///   always *proposed* to the user for confirmation;
/// - engines only report geometry: score value and X are derived by
///   the confirmation layer via `scoreArrow`.
library;

import 'package:image/image.dart' as img;

import '../domain/holes.dart';
import '../domain/target_face.dart';

export '../domain/holes.dart' show ArrowCandidate;

/// A perspective-corrected target photo, ready for hole detection.
///
/// The [image] is square with the calibrated spot centered and one
/// face radius spanning half the image width, so face-normalized
/// coordinates map to pixels as `x_px = (u + 1) / 2 * (width - 1)` (y
/// likewise, downwards — see `rectifyToFace`). [face] supplies the
/// expected hole
/// scale: an arrow hole's diameter is the shaft diameter relative to
/// the face diameter — [holeDiameterPx] — which detectors use to
/// tune their blob scale and size filters.
class RecognitionImage {
  const RecognitionImage({required this.image, required this.face});

  /// The rectified face photo.
  final img.Image image;

  /// The face being shot on that photo.
  final TargetFace face;

  /// Expected hole diameter in pixels (shaft diameter at the current
  /// rectification resolution), e.g. ≈ 8 px for a 122 cm face at
  /// 1024 px or a 40 cm face at 512 px.
  double get holeDiameterPx =>
      image.width * (2 * face.shaftRadiusMm) / (face.diameterCm * 10);
}

/// Which engine recognized an arrow. Recorded per arrow (alongside
/// `ArrowSource`) so recognizer accuracy can later be compared across
/// providers — the user explicitly wants both engines explorable in
/// real use.
enum RecognitionEngineId {
  /// Pure-Dart detector, no native dependency (`DartCvEngine`).
  dartCv,

  /// On-device OpenCV (`OpenCvEngine`).
  openCv,

  /// Peak detector (`PeakEngine`): disk-template matching at the
  /// known hole scale.
  peak,

  /// The AI heatmap engine (`LearnedArrowEngine`): task A's
  /// real-photo fine-tuned `ArrowHeatmapNet` via LiteRT. Experimental.
  learned,

  /// Hybrid: the classical peak engine and the AI engine run
  /// concurrently, their duplicate candidates are merged, and
  /// consensus detections get a confidence boost. The default.
  hybrid,
}

/// A hole-detection engine. See the library docs for the full
/// contract; the short form: rectified photo in, every hole out,
/// no database writes, geometry only.
abstract interface class ArrowRecognitionEngine {
  /// Identifies the implementation — recorded on the arrows it
  /// scores.
  RecognitionEngineId get id;

  /// Detects arrow holes in [image], returning every hole found
  /// (already-counted ones included; matching against history is the
  /// confirmation layer's job).
  Future<List<ArrowCandidate>> detectArrows(RecognitionImage image);
}

/// An engine that holds native resources while a recognition run is
/// in flight. The run calls [release] when it ends, on every path.
abstract interface class ReleasableEngine implements ArrowRecognitionEngine {
  /// Releases what the engine kept between calls. Safe to call twice.
  void release();
}

/// Releases [engine] if it holds native resources.
void releaseEngine(ArrowRecognitionEngine engine) {
  if (engine is ReleasableEngine) engine.release();
}

/// Rectification resolution for [face]: sized so an arrow hole spans
/// at least [minHoleDiameterPx] pixels — both detectors need roughly
/// that much to separate a hole from noise — clamped to a sane band
/// (512 keeps small faces crisp, 1600 caps the warp cost).
int recognitionResolution(TargetFace face, {int minHoleDiameterPx = 8}) {
  final faceDiameterMm = face.diameterCm * 10;
  final shaftDiameterMm = 2 * face.shaftRadiusMm;
  return (minHoleDiameterPx * faceDiameterMm / shaftDiameterMm)
      .clamp(512, 1600)
      .round();
}
