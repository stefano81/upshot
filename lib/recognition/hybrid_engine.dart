/// The hybrid impact-detection engine: classical peaks + the
/// real-photo fine-tuned AI, fused at candidate level.
///
/// Task B's hybrid arbitrates one calibration through a deterministic
/// verify/refine gate. Task A has no equivalent verifier for a set of
/// impacts, so this engine uses the coverage-preserving analogue:
/// run both proposers, merge duplicates, and keep single-engine
/// candidates for the confirmation UI. Consensus detections get a
/// confidence boost; the union keeps the recall the user asked for.
///
/// The two engines run concurrently. The merge tolerance is a fixed
/// physical distance (5 mm) converted to face units, so it scales
/// with the face rather than with the pixel resolution.
library;

import 'dart:math' as math;

import '../domain/target_face.dart';
import 'engine.dart';

/// Merges two engines' candidates for [face], suppressing duplicates
/// within [mergeTolerance] (face-normalized units) and boosting
/// candidates both engines found.
///
/// Consensus pairs are matched closest-first, one-to-one. The
/// surviving candidate takes the higher-confidence member's position
/// and a confidence boost; unmatched candidates from either engine
/// are kept. A final confidence-ordered NMS removes any remaining
/// near-duplicates. The result is sorted by descending confidence.
List<ArrowCandidate> mergeHybridCandidates({
  required List<ArrowCandidate> primary,
  required List<ArrowCandidate> secondary,
  required TargetFace face,
  double? mergeTolerance,
  double consensusBoost = 0.1,
}) {
  final tolerance = mergeTolerance ?? 5.0 / (face.radiusCm * 10);

  final pairs = <(int primary, int secondary, double distance)>[];
  for (var pi = 0; pi < primary.length; pi++) {
    for (var si = 0; si < secondary.length; si++) {
      final p = primary[pi];
      final s = secondary[si];
      if (p.spot != s.spot) continue;
      final distance = math.sqrt(
        math.pow(p.x - s.x, 2) + math.pow(p.y - s.y, 2),
      );
      if (distance <= tolerance) pairs.add((pi, si, distance));
    }
  }
  pairs.sort((a, b) => a.$3.compareTo(b.$3));

  final primaryUsed = List<bool>.filled(primary.length, false);
  final secondaryUsed = List<bool>.filled(secondary.length, false);
  final merged = <ArrowCandidate>[];
  for (final (pi, si, _) in pairs) {
    if (primaryUsed[pi] || secondaryUsed[si]) continue;
    primaryUsed[pi] = true;
    secondaryUsed[si] = true;
    final p = primary[pi];
    final s = secondary[si];
    final anchor = p.confidence >= s.confidence ? p : s;
    merged.add(
      ArrowCandidate(
        spot: anchor.spot,
        x: anchor.x,
        y: anchor.y,
        confidence: math.min(
          1.0,
          math.max(p.confidence, s.confidence) + consensusBoost,
        ),
      ),
    );
  }
  for (var i = 0; i < primary.length; i++) {
    if (!primaryUsed[i]) merged.add(primary[i]);
  }
  for (var i = 0; i < secondary.length; i++) {
    if (!secondaryUsed[i]) merged.add(secondary[i]);
  }

  merged.sort((a, b) => b.confidence.compareTo(a.confidence));
  final kept = <ArrowCandidate>[];
  for (final candidate in merged) {
    final duplicate = kept.any(
      (other) =>
          other.spot == candidate.spot &&
          math.sqrt(
                math.pow(other.x - candidate.x, 2) +
                    math.pow(other.y - candidate.y, 2),
              ) <=
              tolerance,
    );
    if (!duplicate) kept.add(candidate);
  }
  return kept;
}

/// Runs two engines concurrently and fuses their candidates. The
/// primary is the classical incumbent; the secondary is the learned
/// AI engine. Both remain selectable on their own in settings.
class HybridArrowEngine implements ArrowRecognitionEngine, ReleasableEngine {
  const HybridArrowEngine({
    required this.primary,
    required this.secondary,
    this.consensusBoost = 0.1,
  });

  final ArrowRecognitionEngine primary;
  final ArrowRecognitionEngine secondary;

  /// Confidence added when both engines independently report the
  /// same impact. Clamped to 1.0.
  final double consensusBoost;

  @override
  RecognitionEngineId get id => RecognitionEngineId.hybrid;

  @override
  void release() {
    releaseEngine(primary);
    releaseEngine(secondary);
  }

  @override
  Future<List<ArrowCandidate>> detectArrows(
    RecognitionImage recognition,
  ) async {
    final results = await Future.wait([
      primary.detectArrows(recognition),
      secondary.detectArrows(recognition),
    ]);
    return mergeHybridCandidates(
      primary: results[0],
      secondary: results[1],
      face: recognition.face,
      consensusBoost: consensusBoost,
    );
  }
}
