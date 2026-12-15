/// The hole-detector contract scenarios, shared by every
/// `ArrowRecognitionEngine` implementation's tests: same synthetic
/// faces, same assertions — an engine that passes here finds holes
/// at the right positions with sane confidences, whichever platform
/// it runs on.
library;

import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;

import 'package:archery_scorer/domain/rounds.dart';
import 'package:archery_scorer/recognition/engine.dart';

import 'synthetic_face.dart';

double _distance(ArrowCandidate candidate, PunchedHole hole) => math.sqrt(
  (candidate.x - hole.x) * (candidate.x - hole.x) +
      (candidate.y - hole.y) * (candidate.y - hole.y),
);

/// Runs the shared scenarios against [engine]. Pass [skip] (e.g.
/// `'opencv_dart native library unavailable'`) to skip them where an
/// engine's native dependencies cannot load.
void runHoleDetectorScenarios(
  ArrowRecognitionEngine engine, {
  Object? skip = false,
}) {
  test('finds holes on gold, blue and black zones of a 40 cm face', () async {
    const face = face40Single;
    const holes = [
      PunchedHole(0, 0), // center: gold, an X
      PunchedHole(0.4, -0.3), // radial 0.5 → blue zone, dark hole
      PunchedHole(-0.5, 0.5), // radial 0.71 → black zone, light hole
    ];
    final candidates = await engine.detectArrows(
      RecognitionImage(
        image: paintFace(face, resolution: 512, holes: holes),
        face: face,
      ),
    );

    expect(candidates.length, holes.length);
    for (final hole in holes) {
      final nearest = candidates.reduce(
        (a, b) => _distance(a, hole) <= _distance(b, hole) ? a : b,
      );
      expect(_distance(nearest, hole), lessThan(0.03));
      expect(nearest.spot, 0);
    }
  }, skip: skip);

  test('finds holes on a 122 cm face at recognition resolution', () async {
    const face = metricFace122;
    const holes = [
      PunchedHole(0.2, 0.1), // radial 0.22 → red zone
      PunchedHole(-0.3, 0.4), // radial 0.5 → blue zone
    ];
    final candidates = await engine.detectArrows(
      RecognitionImage(
        image: paintFace(face, resolution: 1024, holes: holes),
        face: face,
      ),
    );

    expect(candidates.length, holes.length);
    for (final hole in holes) {
      final nearest = candidates.reduce(
        (a, b) => _distance(a, hole) <= _distance(b, hole) ? a : b,
      );
      expect(_distance(nearest, hole), lessThan(0.03));
    }
  }, skip: skip);

  test('a clean face yields no candidates', () async {
    const face = face40Single;
    final candidates = await engine.detectArrows(
      RecognitionImage(
        image: paintFace(face, resolution: 512, pinHole: true),
        face: face,
      ),
    );
    expect(candidates, isEmpty);
  }, skip: skip);

  test('confidence tracks hole contrast', () async {
    const face = face40Single;
    // Both in the white rim zone at radial ~0.9, clear of the zone
    // boundaries on either side: one clean dark hole, one washed-out.
    final holes = [
      PunchedHole(-0.85, -0.29),
      PunchedHole(0.85, 0.29, color: img.ColorRgb8(190, 186, 180)),
    ];
    final candidates = await engine.detectArrows(
      RecognitionImage(
        image: paintFace(face, resolution: 512, holes: holes),
        face: face,
      ),
    );

    expect(candidates.length, 2);
    final clean = candidates.reduce(
      (a, b) => _distance(a, holes[0]) <= _distance(b, holes[0]) ? a : b,
    );
    final washed = candidates.reduce(
      (a, b) => _distance(a, holes[1]) <= _distance(b, holes[1]) ? a : b,
    );
    expect(clean.confidence, greaterThan(washed.confidence));
  }, skip: skip);
}
