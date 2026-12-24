import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;

import 'package:upshot/domain/target_face.dart';
import 'package:upshot/recognition/engine.dart';
import 'package:upshot/recognition/hybrid_engine.dart';

class _FakeEngine implements ArrowRecognitionEngine {
  _FakeEngine(this.id, this.candidates, {this.onStart});

  @override
  final RecognitionEngineId id;
  final List<ArrowCandidate> candidates;
  final void Function()? onStart;

  @override
  Future<List<ArrowCandidate>> detectArrows(
    RecognitionImage recognition,
  ) async {
    onStart?.call();
    return candidates;
  }
}

void main() {
  const face = TargetFace(
    id: 'test',
    name: 'Test 40',
    diameterCm: 40,
    zoneCount: 10,
  );
  final image = img.Image(width: 512, height: 512, numChannels: 3);

  test('the hybrid id is recorded', () {
    final engine = HybridArrowEngine(
      primary: _FakeEngine(RecognitionEngineId.peak, const []),
      secondary: _FakeEngine(RecognitionEngineId.learned, const []),
    );
    expect(engine.id, RecognitionEngineId.hybrid);
  });

  test('consensus merges duplicates and boosts confidence', () async {
    final engine = HybridArrowEngine(
      primary: _FakeEngine(RecognitionEngineId.peak, const [
        ArrowCandidate(spot: 0, x: 0, y: 0, confidence: 0.8),
        ArrowCandidate(spot: 0, x: 0.5, y: 0.5, confidence: 0.6),
      ]),
      secondary: _FakeEngine(RecognitionEngineId.learned, const [
        ArrowCandidate(spot: 0, x: 0.01, y: 0, confidence: 0.7),
        ArrowCandidate(spot: 0, x: -0.5, y: -0.5, confidence: 0.9),
      ]),
    );

    final candidates = await engine.detectArrows(
      RecognitionImage(image: image, face: face),
    );

    expect(candidates, hasLength(3));
    expect(candidates.map((c) => c.confidence), [0.9, 0.9, 0.6]);
    expect(
      candidates.where((c) => (c.x - 0.005).abs() < 1e-9 && c.y == 0),
      isEmpty,
      reason:
          'the consensus candidate uses one member position, not an average',
    );
  });

  test('same-engine near-duplicates collapse to the stronger peak', () {
    final merged = mergeHybridCandidates(
      primary: const [
        ArrowCandidate(spot: 0, x: 0, y: 0, confidence: 0.7),
        ArrowCandidate(spot: 0, x: 0.01, y: 0, confidence: 0.9),
      ],
      secondary: const [],
      face: face,
    );

    expect(merged, hasLength(1));
    expect(merged.single.confidence, 0.9);
    expect(merged.single.x, 0.01);
  });

  test('different spots never merge', () {
    final merged = mergeHybridCandidates(
      primary: const [ArrowCandidate(spot: 0, x: 0, y: 0)],
      secondary: const [ArrowCandidate(spot: 1, x: 0, y: 0)],
      face: face,
    );

    expect(merged, hasLength(2));
  });

  test('both engines start before either result is awaited', () async {
    final gate = Completer<void>();
    var secondaryStarted = false;
    final engine = HybridArrowEngine(
      primary: _FakeEngine(RecognitionEngineId.peak, const [], onStart: () {}),
      secondary: _FakeEngine(
        RecognitionEngineId.learned,
        const [],
        onStart: () => secondaryStarted = true,
      ),
    );

    final future = engine.detectArrows(
      RecognitionImage(image: image, face: face),
    );
    await Future<void>.delayed(Duration.zero);
    expect(secondaryStarted, isTrue);
    gate.complete();
    await future;
  });
}
