import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;

import 'package:upshot/domain/rounds.dart';
import 'package:upshot/recognition/dart_cv_engine.dart';
import 'package:upshot/recognition/engine.dart';

import 'hole_detector_scenarios.dart';
import 'synthetic_face.dart';

void main() {
  runHoleDetectorScenarios(const DartCvEngine());

  // The noise-aware prefilter's own scenario: impulse noise both
  // manufactures hole-scale artifact blobs (isolated extremes riding
  // the box means into the response tails) and lands on real holes —
  // the median prefilter must delete the former without losing the
  // latter. Engine-specific for now: the other engines do not yet
  // prefilter (see DESIGN.md, "Noise-aware prefiltering").
  test(
    'salt-and-pepper noise neither hides holes nor makes candidates',
    () async {
      const face = face40Single;
      const holes = [
        PunchedHole(0, 0), // gold, an X
        PunchedHole(0.4, -0.3), // blue zone, dark hole
        PunchedHole(-0.5, 0.5), // black zone, light hole
      ];
      final noisy = _saltAndPepper(
        paintFace(face, resolution: 512, holes: holes),
        math.Random(7),
        impulseShare: 0.10,
      );

      final candidates = await const DartCvEngine().detectArrows(
        RecognitionImage(image: noisy, face: face),
      );

      expect(
        candidates.length,
        holes.length,
        reason: 'noise must not manufacture candidates',
      );
      for (final hole in holes) {
        final nearest = candidates.reduce(
          (a, b) => _distance(a, hole) <= _distance(b, hole) ? a : b,
        );
        expect(
          _distance(nearest, hole),
          lessThan(0.03),
          reason: 'noise must not hide the hole at (${hole.x}, ${hole.y})',
        );
      }
    },
  );
}

double _distance(ArrowCandidate candidate, PunchedHole hole) => math.sqrt(
  (candidate.x - hole.x) * (candidate.x - hole.x) +
      (candidate.y - hole.y) * (candidate.y - hole.y),
);

/// Corrupts [image] with [impulseShare] of pixels replaced by pure
/// white or black (even odds) — the classic salt-and-pepper model.
img.Image _saltAndPepper(
  img.Image image,
  math.Random random, {
  required double impulseShare,
}) {
  final out = img.Image.from(image);
  for (final p in out) {
    if (random.nextDouble() < impulseShare) {
      final v = random.nextBool() ? 255 : 0;
      out.setPixelRgba(p.x, p.y, v, v, v, 255);
    }
  }
  return out;
}
