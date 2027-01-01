/// The flutter_litert adapter's tests (task A phase 2): the
/// contract validation, the /255 input packing, the output
/// flattening, the per-call session lifecycle — against a faked
/// [LiteRtSession] — plus the REAL-interpreter smoke: the bundled
/// asset, through `CompiledModel`, through the engine's decode,
/// on the same synthetic faces the model trained on
/// (`training/data/synthetic.py` is this suite's `paintFace`
/// promoted to a generator, so the fixture is in-distribution by
/// construction).
///
/// What is faked and what is real, honestly: every test under the
/// first two groups runs the adapter's own code over a fake
/// session (flutter_litert ships no test seam — the seam here is
/// [LiteRtSession], injected under the engine's own
/// [ArrowNetInference]). The group at the end runs the REAL
/// flutter_litert interpreter against the REAL bundled artifact,
/// skipping with a reason where the native library cannot load
/// (it resolves through the pub cache on dev machines and CI; a
/// machine without it still gets the fake-based coverage and the
/// asset-integrity check, which needs no interpreter).
library;

import 'dart:isolate';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;

import 'package:upshot/domain/target_face.dart';
import 'package:upshot/photos/homography.dart';
import 'package:upshot/recognition/engine.dart';
import 'package:upshot/recognition/isolate_work.dart';
import 'package:upshot/recognition/learned_engine.dart';
import 'package:upshot/recognition/learned_inference.dart';

import 'synthetic_face.dart';

/// The artifact's fixed geometry (the sidecar's shapes).
const size = 512;
const grid = 256;
const cells = grid * grid;

/// A recording fake of the flutter_litert session: fixed outputs,
/// every run and the close captured for assertions.
class _FakeSession implements LiteRtSession {
  _FakeSession({
    this.inputByteSizes = const [size * size * 3 * 4],
    this.outputByteSizes = const [cells * 4, 2 * cells * 4],
    List<Float32List>? outputs,
  }) : outputs = outputs ?? [Float32List(cells), Float32List(2 * cells)];

  @override
  final List<int> inputByteSizes;

  @override
  final List<int> outputByteSizes;

  /// What `run` hands back, verbatim (the adapter must not reorder
  /// or reinterpret them).
  final List<Float32List> outputs;

  final List<List<Float32List>> runs = [];
  bool closed = false;

  @override
  List<Float32List> run(List<Float32List> inputs) {
    runs.add(inputs);
    return outputs;
  }

  @override
  void close() => closed = true;
}

/// Builds a compiler fake that hands out [sessions] in order (one
/// per call — the adapter compiles per inference). The list is
/// left intact for the assertions.
LiteRtCompiler _compileOf(List<_FakeSession> sessions) {
  var next = 0;
  return (_) => sessions[next++];
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  // A deterministic byte pattern for the /255 assertions: i mod
  // 256 per byte.
  final pattern = Uint8List(size * size * 3);
  for (var i = 0; i < pattern.length; i++) {
    pattern[i] = i % 256;
  }

  group('learnedInference (faked session)', () {
    test('normalizes to /255 and feeds one NHWC float32 input', () async {
      final sessions = [_FakeSession()];
      final inference = learnedInference(
        Uint8List(16),
        compile: _compileOf(sessions),
      );

      await inference(pattern, size);

      final run = sessions.single.runs.single;
      expect(run, hasLength(1)); // one input tensor
      final input = run.single;
      expect(input, isA<Float32List>());
      expect(input, hasLength(size * size * 3));
      // Byte i → float i / 255, row-major HWC order preserved
      // (float32 storage: ~3e-8 slack at these magnitudes).
      expect(input[0], closeTo(0 / 255, 1e-6));
      expect(input[128], closeTo(128 / 255, 1e-6));
      expect(input[255], closeTo(255 / 255, 1e-6));
      expect(input[768], closeTo(0 / 255, 1e-6)); // 768 mod 256 == 0
    });

    test('flattens the outputs in the artifact order', () async {
      final heat = Float32List(cells);
      heat[5 * grid + 3] = 0.9;
      final offset = Float32List(2 * cells);
      offset[5 * grid + 3] = 0.25;
      offset[cells + 5 * grid + 3] = -0.25;
      final sessions = [
        _FakeSession(outputs: [heat, offset]),
      ];
      final inference = learnedInference(
        Uint8List(16),
        compile: _compileOf(sessions),
      );

      final (outHeat, outOffset) = await inference(pattern, size);

      // Output 0 is the heatmap, output 1 the offset — verbatim,
      // no reorder, no reinterpretation.
      expect(outHeat, same(heat));
      expect(outOffset, same(offset));
    });

    test('validates the input contract before running', () async {
      final sessions = [
        _FakeSession(inputByteSizes: const [12345]), // wrong input
      ];
      final inference = learnedInference(
        Uint8List(16),
        compile: _compileOf(sessions),
      );

      await expectLater(
        inference(pattern, size),
        throwsA(
          isA<StateError>().having(
            (e) => e.message,
            'message',
            allOf(contains('artifact contract'), contains('512×512×3')),
          ),
        ),
      );
      // The rejected session was still released.
      expect(sessions.single.closed, isTrue);
      expect(sessions.single.runs, isEmpty);
    });

    test('validates the output contract — a swapped order is named', () async {
      // The offset-sized tensor first: exactly what a mis-wired
      // export or a wrong output index would produce. The adapter
      // must refuse it with the contract in the message, not feed
      // the decode interleaved planes.
      final sessions = [
        _FakeSession(outputByteSizes: const [2 * cells * 4, cells * 4]),
      ];
      final inference = learnedInference(
        Uint8List(16),
        compile: _compileOf(sessions),
      );

      await expectLater(
        inference(pattern, size),
        throwsA(
          isA<StateError>().having(
            (e) => e.message,
            'message',
            allOf(
              contains('artifact contract'),
              contains('65536 (heatmap)'),
              contains('131072 (offset)'),
            ),
          ),
        ),
      );
      expect(sessions.single.closed, isTrue);
    });

    test('declines with a reason when the model cannot compile', () async {
      final inference = learnedInference(
        Uint8List(16),
        compile: (_) => throw UnsupportedError('no native library here'),
      );

      await expectLater(
        inference(pattern, size),
        throwsA(
          isA<StateError>().having(
            (e) => e.message,
            'message',
            allOf(contains('could not start'), contains('no native library')),
          ),
        ),
      );
    });

    test('declines on a pixel-count mismatch', () async {
      final inference = learnedInference(
        Uint8List(16),
        compile: _compileOf([_FakeSession()]),
      );

      await expectLater(
        inference(Uint8List(10), size),
        throwsA(
          isA<StateError>().having(
            (e) => e.message,
            'message',
            allOf(contains('512×512'), contains('10 bytes')),
          ),
        ),
      );
    });

    test('compiles once and keeps the model until closed', () async {
      // The four passes of a rotated engine, and every spot of a
      // photo, share one compile; close() releases it, and a later
      // call starts clean.
      final created = <_FakeSession>[];
      final inference = learnedInference(
        Uint8List(16),
        compile: (_) {
          final session = _FakeSession();
          created.add(session);
          return session;
        },
      );

      await inference(pattern, size);
      await inference(pattern, size);

      expect(created, hasLength(1));
      expect(created.single.runs, hasLength(2));
      expect(created.single.closed, isFalse);

      inference.close();
      inference.close(); // safe twice
      expect(created.single.closed, isTrue);

      await inference(pattern, size);
      expect(created, hasLength(2));
      expect(created.last.closed, isFalse);
    });

    test(
      'a failed call releases the model so the next call recompiles',
      () async {
        final created = <_FakeSession>[];
        final inference = learnedInference(
          Uint8List(16),
          compile: (_) {
            final session = created.isEmpty
                ? _FakeSession(inputByteSizes: const [12345])
                : _FakeSession();
            created.add(session);
            return session;
          },
        );

        await expectLater(inference(pattern, size), throwsA(isA<StateError>()));
        expect(created.single.closed, isTrue);

        await inference(pattern, size);
        expect(created, hasLength(2));
      },
    );

    test('the engine releases its inference', () async {
      final sessions = [_FakeSession()];
      final inference = learnedInference(
        Uint8List(16),
        compile: _compileOf(sessions),
      );
      final engine = LearnedArrowEngine(
        inference: inference.call,
        releaseInference: inference.close,
      );
      await inference(pattern, size);

      releaseEngine(engine);

      expect(sessions.single.closed, isTrue);
    });

    test('decliningInference throws the reason', () async {
      final inference = decliningInference('the reason for declining');
      await expectLater(
        inference(pattern, size),
        throwsA(
          isA<StateError>().having(
            (e) => e.message,
            'message',
            allOf(contains('declined'), contains('the reason for declining')),
          ),
        ),
      );
    });

    test('the engine decodes the adapter-fed tensors end to end', () async {
      // One peak through the whole chain: adapter → engine decode →
      // face space. The fake's outputs are exactly what the real
      // interpreter returns for this contract, so this pins the
      // adapter's wiring (heatmap = output 0, offset = output 1)
      // under the engine's own mapping.
      const cell = 100 * grid + 40; // row 100, col 40
      final heat = Float32List(cells);
      heat[cell] = 0.95;
      final offset = Float32List(2 * cells);
      offset[cell] = 0.25;
      offset[cells + cell] = -0.25;
      final sessions = [
        _FakeSession(outputs: [heat, offset]),
      ];
      final engine = LearnedArrowEngine(
        inference: learnedInference(
          Uint8List(16),
          compile: _compileOf(sessions),
        ).call,
      );

      const face = TargetFace(
        id: 'test',
        name: 'Test 40',
        diameterCm: 40,
        zoneCount: 10,
      );
      final image = img.Image(width: size, height: size, numChannels: 3);
      image.setPixelRgb(0, 0, 255, 255, 255);
      final candidates = await engine.detectArrows(
        RecognitionImage(image: image, face: face),
      );

      expect(candidates, hasLength(1));
      // (col + 0.5 + 0.25) × 2 = 81.5 px, (row + 0.5 − 0.25) × 2 = 200.5 px
      // → face space via 2·px/(size−1) − 1.
      expect(candidates.single.x, closeTo(2 * 81.5 / (size - 1) - 1, 1e-9));
      expect(candidates.single.y, closeTo(2 * 200.5 / (size - 1) - 1, 1e-9));
      expect(candidates.single.confidence, closeTo(0.95, 1e-6));
    });
  });

  group('the bundled artifacts', () {
    // No interpreter needed: each asset must be present and exactly
    // the export its sidecar hashed, wherever the suite runs.
    for (final (asset, sha) in [
      (
        learnedModelAsset,
        'e44bc79b5b06da703f307a368033bbfb27b0bae44f88b03616a9612512b66a91',
      ),
      (
        learnedSpotModelAsset,
        '73a5acb4b0cc34cb437fc6867110601d00e9e9e6abd4164ada2599cdbf516293',
      ),
    ]) {
      test(
        '$asset loads from the asset bundle with the sidecar\'s sha256',
        () async {
          final data = await rootBundle.load(asset);
          final bytes = data.buffer.asUint8List(
            data.offsetInBytes,
            data.lengthInBytes,
          );

          expect(bytes, hasLength(1634560)); // the sidecar's artifact_bytes
          expect(
            sha256.convert(bytes).toString(),
            sha,
            reason:
                '$asset must be byte-identical to the final export (the '
                'sidecar\'s artifact_sha256)',
          );
        },
      );
    }
  });

  group('the real interpreter (skipped without the native library)', () {
    // The full path with nothing faked: the real asset, the real
    // CompiledModel, the real engine decode. Runs wherever
    // flutter_litert's native library resolves; skips with a
    // reason where it cannot (the fake-based groups above still
    // cover the adapter's own logic there).
    test(
      'a synthetic face decodes to its punched holes',
      () async {
        final data = await rootBundle.load(learnedModelAsset);
        final bytes = data.buffer.asUint8List(
          data.offsetInBytes,
          data.lengthInBytes,
        );
        final inference = learnedInference(bytes);
        addTearDown(inference.close);
        const face = TargetFace(
          id: 'test',
          name: 'Test 40',
          diameterCm: 40,
          zoneCount: 10,
        );
        const holes = [
          (x: -0.30, y: -0.15),
          (x: 0.35, y: 0.20),
          (x: 0.05, y: -0.45),
        ];
        final image = paintFace(
          face,
          resolution: size,
          holes: [for (final hole in holes) PunchedHole(hole.x, hole.y)],
        );

        final candidates = await LearnedArrowEngine(
          inference: inference.call,
          inputSize: learnedModelInputSize,
        ).detectArrows(RecognitionImage(image: image, face: face));

        // Every punched hole is recovered nearby: the training
        // distribution IS this painter (training/data/synthetic.py),
        // so on it the net's offset-refined centers land within a
        // hole radius or two of the truth. 12 px ≈ 0.047 face units.
        for (final hole in holes) {
          final nearest = candidates
              .map(
                (c) => (
                  d: _distance(c.x, c.y, hole.x, hole.y),
                  confidence: c.confidence,
                ),
              )
              .reduce((a, b) => a.d <= b.d ? a : b);
          expect(
            nearest.d,
            lessThan(0.05),
            reason:
                'hole at (${hole.x}, ${hole.y}) — nearest candidate '
                '${nearest.d.toStringAsFixed(4)} face units away',
          );
          expect(nearest.confidence, greaterThan(0.20));
        }
        // And it does not over-fire on its own training distribution:
        // nothing fires far from a hole.
        for (final candidate in candidates) {
          final nearestHole = holes
              .map((h) => _distance(candidate.x, candidate.y, h.x, h.y))
              .reduce((a, b) => a <= b ? a : b);
          expect(
            nearestHole,
            lessThan(0.05),
            reason:
                'candidate at (${candidate.x.toStringAsFixed(3)}, '
                '${candidate.y.toStringAsFixed(3)}) is far from every hole',
          );
        }
      },
      skip: !liteRtAvailable
          ? 'the LiteRT native library is unavailable'
          : false,
    );

    test(
      'a silent input produces no candidates',
      () async {
        final data = await rootBundle.load(learnedModelAsset);
        final bytes = data.buffer.asUint8List(
          data.offsetInBytes,
          data.lengthInBytes,
        );
        final inference = learnedInference(bytes);

        // All-black pixels: no hole anywhere. The flat-frame guard
        // returns before inference, so silence stays silent.
        final image = img.Image(width: size, height: size, numChannels: 3);
        final candidates =
            await LearnedArrowEngine(
              inference: inference.call,
              inputSize: learnedModelInputSize,
            ).detectArrows(
              RecognitionImage(
                image: image,
                face: const TargetFace(
                  id: 'test',
                  name: 'Test 40',
                  diameterCm: 40,
                  zoneCount: 10,
                ),
              ),
            );

        expect(candidates, isEmpty);
      },
      skip: !liteRtAvailable
          ? 'the LiteRT native library is unavailable'
          : false,
    );

    test(
      'the engine runs inside the recognition isolate',
      () async {
        // The production topology, nothing faked and nothing inline:
        // the engine (carrying the model bytes) crosses Isolate.run's
        // port, compiles the artifact through FFI inside the worker,
        // and decodes a painted face photo through the real
        // recognition work builder. A plain test(), not testWidgets,
        // because fake-async cannot host real isolates.
        final data = await rootBundle.load(learnedModelAsset);
        final modelBytes = data.buffer.asUint8List(
          data.offsetInBytes,
          data.lengthInBytes,
        );
        const face = TargetFace(
          id: 'test',
          name: 'Test 40',
          diameterCm: 40,
          zoneCount: 10,
        );
        const holes = [
          (x: -0.30, y: -0.15),
          (x: 0.35, y: 0.20),
          (x: 0.05, y: -0.45),
        ];
        final painted = paintFace(
          face,
          resolution: size,
          holes: [for (final hole in holes) PunchedHole(hole.x, hole.y)],
        );
        final photoBytes = Uint8List.fromList(
          img.encodeJpg(painted, quality: 85),
        );
        // The calibration a rim lock on the painted face produces:
        // the rim circle mapped to the face's rim square (the
        // boundary-refine tests' convention).
        final center = (size - 1) / 2;
        final rim = Homography.fromPointPairs([
          HomographyPointPair(photoX: center, photoY: 0, faceX: 0, faceY: -1),
          HomographyPointPair(
            photoX: size - 1,
            photoY: center,
            faceX: 1,
            faceY: 0,
          ),
          HomographyPointPair(
            photoX: center,
            photoY: size - 1,
            faceX: 0,
            faceY: 1,
          ),
          HomographyPointPair(photoX: 0, photoY: center, faceX: -1, faceY: 0),
        ]);

        final net = learnedInference(modelBytes);
        final candidates = (await Isolate.run(
          recognitionWork(
            bytes: photoBytes,
            face: face,
            engine: LearnedArrowEngine(
              inference: net.call,
              inputSize: learnedModelInputSize,
              releaseInference: net.close,
            ),
            spotHomographies: [rim],
          ),
        )).candidates;

        expect(candidates, isNotEmpty);
        for (final hole in holes) {
          final nearest = candidates
              .map(
                (c) => (
                  d: _distance(c.x, c.y, hole.x, hole.y),
                  confidence: c.confidence,
                ),
              )
              .reduce((a, b) => a.d <= b.d ? a : b);
          expect(
            nearest.d,
            lessThan(0.05),
            reason:
                'hole at (${hole.x}, ${hole.y}) — nearest candidate '
                '${nearest.d.toStringAsFixed(4)} face units away',
          );
          expect(nearest.confidence, greaterThan(0.20));
        }
      },
      skip: !liteRtAvailable
          ? 'the LiteRT native library is unavailable'
          : false,
    );
  });
}

double _distance(double x1, double y1, double x2, double y2) =>
    math.sqrt((x1 - x2) * (x1 - x2) + (y1 - y2) * (y1 - y2));
