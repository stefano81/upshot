import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;

import 'package:archery_scorer/domain/rounds.dart';
import 'package:archery_scorer/recognition/engine.dart';
import 'package:archery_scorer/recognition/peak_engine.dart';

import 'hole_detector_scenarios.dart';
import 'synthetic_face.dart';

void main() {
  runHoleDetectorScenarios(const PeakEngine());

  test('touching holes stay separate', () async {
    const face = face40Single;
    // Two holes ~1.7 diameters apart in the red zone: close enough
    // that their thresholded contrast responses merge into one blob
    // (what loses whole clusters in the blob engines on shot-up
    // faces), far enough that each keeps its own response peak.
    const holes = [PunchedHole(0.10, 0.28), PunchedHole(0.18, 0.28)];
    final candidates = await const PeakEngine().detectArrows(
      RecognitionImage(
        image: paintFace(face, resolution: 512, holes: holes),
        face: face,
      ),
    );

    expect(candidates.length, 2);
    for (final hole in holes) {
      final nearest = candidates.reduce(
        (a, b) => _distance(a, hole) <= _distance(b, hole) ? a : b,
      );
      expect(_distance(nearest, hole), lessThan(0.02));
    }
  });

  test('a crease in the white zone is not a hole', () async {
    const face = face40Single;
    final painted = paintFace(face, resolution: 512, soften: false);
    // A thin dark fold across the white zone (face y ≈ −0.88): the
    // contrast response fires on it (the blob engines' light/dark
    // ambiguity on real photos), but a line cannot correlate with a
    // disk template.
    img.drawLine(
      painted,
      x1: 220,
      y1: 31,
      x2: 350,
      y2: 31,
      color: img.ColorRgb8(28, 25, 22),
    );
    final softened = img.decodeJpg(
      img.encodeJpg(img.gaussianBlur(painted, radius: 1), quality: 85),
    )!;

    final candidates = await const PeakEngine().detectArrows(
      RecognitionImage(image: softened, face: face),
    );

    expect(candidates, isEmpty);
  });
}

double _distance(ArrowCandidate candidate, PunchedHole hole) => math.sqrt(
  (candidate.x - hole.x) * (candidate.x - hole.x) +
      (candidate.y - hole.y) * (candidate.y - hole.y),
);
