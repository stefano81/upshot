import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;

import 'package:upshot/domain/rounds.dart';
import 'package:upshot/domain/target_face.dart';
import 'package:upshot/recognition/engine.dart';
import 'package:upshot/recognition/learned_engine.dart';

import 'synthetic_face.dart';

/// A grid×grid heatmap with [cells] set (index → value), rest zero.
Float32List _heat(int grid, Map<int, double> cells) {
  final heat = Float32List(grid * grid);
  cells.forEach((i, v) => heat[i] = v);
  return heat;
}

/// Plane-major offsets for a grid×grid decode: [x] and [y] maps of
/// cell index → offset in cell units (the export's [1, 2, H, W]
/// layout, channel 0 = x, channel 1 = y).
Float32List _offset(
  int grid, {
  Map<int, double> x = const {},
  Map<int, double> y = const {},
}) {
  final cells = grid * grid;
  final offset = Float32List(2 * cells);
  x.forEach((i, v) => offset[i] = v);
  y.forEach((i, v) => offset[cells + i] = v);
  return offset;
}

void main() {
  // Small decode fixtures: input 16 → 8×8 grid, 64 cells.
  const decodeSize = 16;
  const grid = 8;

  group('decodeHeatmapPeaks', () {
    test('a lone peak decodes to its offset-refined center', () {
      const cell = 3 * grid + 5; // row 3, col 5
      final detections = decodeHeatmapPeaks(
        heatmap: _heat(grid, {cell: 0.9}),
        offset: _offset(grid, x: {cell: 0.25}, y: {cell: -0.25}),
        inputSize: decodeSize,
      );

      expect(detections, hasLength(1));
      // (col + 0.5 + offsetX) * 2 = (5 + 0.5 + 0.25) * 2 = 11.5
      // (row + 0.5 + offsetY) * 2 = (3 + 0.5 − 0.25) * 2 = 6.5
      expect(detections[0].x, closeTo(11.5, 1e-9));
      expect(detections[0].y, closeTo(6.5, 1e-9));
      expect(detections[0].confidence, closeTo(0.9, 1e-6));
    });

    test('the peak threshold is strict', () {
      const cell = 2 * grid + 2;
      final below = decodeHeatmapPeaks(
        heatmap: _heat(grid, {cell: 0.5}),
        offset: _offset(grid),
        inputSize: decodeSize,
      );
      final above = decodeHeatmapPeaks(
        heatmap: _heat(grid, {cell: 0.5 + 1e-6}),
        offset: _offset(grid),
        inputSize: decodeSize,
      );

      expect(below, isEmpty);
      expect(above, hasLength(1));
    });

    test('a non-finite heatmap cell is not a detection', () {
      final detections = decodeHeatmapPeaks(
        heatmap: _heat(grid, {
          1 * grid + 1: double.nan,
          2 * grid + 5: double.infinity,
          5 * grid + 3: 0.9,
        }),
        offset: _offset(grid),
        inputSize: decodeSize,
      );

      // Only the finite peak survives; NaN would otherwise clamp to
      // confidence 1.0.
      expect(detections, hasLength(1));
      expect(detections[0].confidence, closeTo(0.9, 1e-6));
    });

    test('a cell under a stronger neighbor does not fire', () {
      final detections = decodeHeatmapPeaks(
        heatmap: _heat(grid, {2 * grid + 2: 0.8, 2 * grid + 3: 0.9}),
        offset: _offset(grid),
        inputSize: decodeSize,
      );

      expect(detections, hasLength(1));
      expect(detections[0].x, closeTo((3 + 0.5) * 2, 1e-9));
      expect(detections[0].y, closeTo((2 + 0.5) * 2, 1e-9));
    });

    test('plateau cells all fire (the reference >= semantics)', () {
      // Two adjacent equal cells above threshold: the reference's
      // `heat >= pooled` keeps both, so the Dart port must too.
      final detections = decodeHeatmapPeaks(
        heatmap: _heat(grid, {4 * grid + 4: 0.7, 4 * grid + 5: 0.7}),
        offset: _offset(grid),
        inputSize: decodeSize,
      );

      expect(detections, hasLength(2));
      expect(detections[0].confidence, closeTo(0.7, 1e-6));
      expect(detections[1].confidence, closeTo(0.7, 1e-6));
    });

    test('border cells clamp their window', () {
      final detections = decodeHeatmapPeaks(
        heatmap: _heat(grid, {0: 0.6, 1: 0.55}),
        offset: _offset(grid),
        inputSize: decodeSize,
      );

      expect(detections, hasLength(1));
      expect(detections[0].x, closeTo(1.0, 1e-9));
      expect(detections[0].y, closeTo(1.0, 1e-9));
    });

    test('peaks surface in scan order', () {
      final detections = decodeHeatmapPeaks(
        heatmap: _heat(grid, {
          5 * grid + 1: 0.8, // row 5
          2 * grid + 6: 0.9, // row 2 — earlier in the scan
        }),
        offset: _offset(grid),
        inputSize: decodeSize,
      );

      expect(detections, hasLength(2));
      expect(detections[0].y, closeTo((2 + 0.5) * 2, 1e-9));
      expect(detections[1].y, closeTo((5 + 0.5) * 2, 1e-9));
    });
  });

  group('rgbBytesForInference', () {
    test('at matching size is an identity row-major RGB copy', () {
      const size = 512;
      final image = img.Image(width: size, height: size, numChannels: 3);
      image.setPixelRgb(0, 0, 10, 200, 30);
      image.setPixelRgb(400, 10, 1, 2, 3);
      image.setPixelRgb(size - 1, size - 1, 250, 251, 252);

      final rgb = rgbBytesForInference(image, size: size);

      expect(rgb, hasLength(size * size * 3));
      // (y * size + x) * 3, channels in r, g, b order.
      final corner = rgb.sublist(0, 3);
      expect(corner, [10, 200, 30]);
      final mid = rgb.sublist((10 * size + 400) * 3, (10 * size + 400) * 3 + 3);
      expect(mid, [1, 2, 3]);
      final last = rgb.sublist(rgb.length - 3);
      expect(last, [250, 251, 252]);
      // Untouched pixels are zero.
      expect(rgb.sublist(3, 6), [0, 0, 0]);
    });

    test('upscaling preserves solid colors', () {
      final image = img.Image(width: 512, height: 512, numChannels: 3);
      img.fillRect(
        image,
        x1: 0,
        y1: 0,
        x2: 511,
        y2: 511,
        color: img.ColorRgb8(120, 60, 200),
      );

      final rgb = rgbBytesForInference(image, size: 1024);

      expect(rgb, hasLength(1024 * 1024 * 3));
      for (var i = 0; i < rgb.length; i += 3) {
        expect(rgb[i], 120);
        expect(rgb[i + 1], 60);
        expect(rgb[i + 2], 200);
      }
    });

    test('a single-channel image reads as replicated gray on both paths', () {
      const side = 32;
      final image = img.Image(width: side, height: side, numChannels: 1);
      for (final pixel in image) {
        pixel.r = 137;
      }
      // 32 → 32 takes the generic loop; 32 → 64 takes the 2× fast path.
      for (final size in [side, 2 * side]) {
        final rgb = rgbBytesForInference(image, size: size);
        expect(rgb[0], 137);
        expect(rgb[1], 137);
        expect(rgb[2], 137);
        for (var i = 0; i < rgb.length; i += 3) {
          expect([rgb[i], rgb[i + 1], rgb[i + 2]], [137, 137, 137]);
        }
      }
    });

    for (final channels in [3, 4]) {
      test('the 2× fast path equals the package cubic away from the border '
          '($channels channels)', () {
        // Textured, so every tap weight matters: a deterministic
        // pseudo-random field of full-range values.
        const side = 32;
        final image = img.Image(
          width: side,
          height: side,
          numChannels: channels,
        );
        var state = 12345;
        for (final pixel in image) {
          state = (state * 1103515245 + 12345) & 0x7fffffff;
          pixel
            ..r = (state >> 3) & 255
            ..g = (state >> 11) & 255
            ..b = (state >> 19) & 255;
        }

        final fast = rgbBytesForInference(image, size: 2 * side);
        final expected = img
            .copyResize(
              image,
              width: 2 * side,
              height: 2 * side,
              interpolation: img.Interpolation.cubic,
            )
            .getBytes(order: img.ChannelOrder.rgb);

        expect(fast, hasLength(expected.length));
        // The package substitutes the centre pixel for a tap outside
        // the image; the fast path repeats the edge. Only the last
        // few output samples differ.
        const border = 4;
        for (var y = border; y < 2 * side - border; y++) {
          for (var x = border; x < 2 * side - border; x++) {
            final i = (y * 2 * side + x) * 3;
            expect(fast.sublist(i, i + 3), expected.sublist(i, i + 3));
          }
        }
      });
    }

    test('the 2× fast path border error is bounded on a painted face', () {
      const side = 512;
      final image = paintFace(face40Single, resolution: side);
      final fast = rgbBytesForInference(image, size: 2 * side);
      final expected = img
          .copyResize(
            image,
            width: 2 * side,
            height: 2 * side,
            interpolation: img.Interpolation.cubic,
          )
          .getBytes(order: img.ChannelOrder.rgb);
      const border = 4;
      var interiorDifferences = 0;
      var borderDifferences = 0;
      var borderMax = 0;
      for (var y = 0; y < 2 * side; y++) {
        for (var x = 0; x < 2 * side; x++) {
          final i = (y * 2 * side + x) * 3;
          for (var c = 0; c < 3; c++) {
            final difference = (fast[i + c] - expected[i + c]).abs();
            if (difference == 0) continue;
            final onBorder =
                x < border ||
                x >= 2 * side - border ||
                y < border ||
                y >= 2 * side - border;
            if (onBorder) {
              borderDifferences++;
              if (difference > borderMax) borderMax = difference;
            } else {
              interiorDifferences++;
            }
          }
        }
      }
      // Quantified acceptable error: the fast path never differs inside
      // the face, and on the outer 4-output-sample frame (about two
      // source pixels) the worst channel differs by at most 8 of 255.
      // The package substitutes the centre pixel for an out-of-image
      // tap there; the fast path repeats the edge pixel.
      expect(interiorDifferences, 0);
      expect(borderDifferences, greaterThan(0));
      expect(borderMax, lessThanOrEqualTo(8));
    });

    test('downscaling preserves solid colors', () {
      final image = img.Image(width: 1024, height: 1024, numChannels: 3);
      img.fillRect(
        image,
        x1: 0,
        y1: 0,
        x2: 1023,
        y2: 1023,
        color: img.ColorRgb8(120, 60, 200),
      );

      final rgb = rgbBytesForInference(image, size: 512);

      expect(rgb, hasLength(512 * 512 * 3));
      for (var i = 0; i < rgb.length; i += 3) {
        expect(rgb[i], 120);
        expect(rgb[i + 1], 60);
        expect(rgb[i + 2], 200);
      }
    });
  });

  group('LearnedArrowEngine', () {
    const face = TargetFace(
      id: 'test',
      name: 'Test 40',
      diameterCm: 40,
      zoneCount: 10,
    );

    test('id is learned', () {
      final engine = LearnedArrowEngine(
        inference: (_, _) async => (Float32List(0), Float32List(0)),
      );
      expect(engine.id, RecognitionEngineId.learned);
    });

    test('default threshold follows the face policy', () {
      const spot = TargetFace(
        id: 'spot',
        name: 'Spot',
        diameterCm: 20,
        zoneCount: 5,
      );
      expect(LearnedArrowEngine.peakThresholdFor(face), 0.25);
      expect(LearnedArrowEngine.peakThresholdFor(spot), 0.25);
    });

    test('four rotations use the lower face-dependent threshold', () {
      const spot = TargetFace(
        id: 'spot',
        name: 'Spot',
        diameterCm: 20,
        zoneCount: 5,
      );
      expect(LearnedArrowEngine.peakThresholdFor(face, rotations: 4), 0.20);
      expect(LearnedArrowEngine.peakThresholdFor(spot, rotations: 4), 0.25);
    });

    test('face policy applies unless explicitly overridden', () async {
      const size = 512;
      const grid = 256;
      const cell = 100 * grid + 40;
      final heat = Float32List(grid * grid)..[cell] = 0.22;
      final offset = Float32List(2 * grid * grid);
      final image = img.Image(width: size, height: size, numChannels: 3);
      image.setPixelRgb(0, 0, 255, 255, 255);
      const spot = TargetFace(
        id: 'spot',
        name: 'Spot',
        diameterCm: 20,
        zoneCount: 5,
      );
      final engine = LearnedArrowEngine(
        inference: (_, _) async => (heat, offset),
      );

      // 0.22 is under both faces' 0.25 policy.
      expect(
        await engine.detectArrows(RecognitionImage(image: image, face: face)),
        isEmpty,
      );
      expect(
        await engine.detectArrows(RecognitionImage(image: image, face: spot)),
        isEmpty,
      );

      final override = LearnedArrowEngine(
        inference: (_, _) async => (heat, offset),
        peakThreshold: 0.20,
      );
      expect(
        await override.detectArrows(RecognitionImage(image: image, face: spot)),
        isNotEmpty,
      );
    });

    test(
      'spots run their own artifact; other faces the full-size one',
      () async {
        const spot = TargetFace(
          id: 'spot',
          name: 'Spot',
          diameterCm: 20,
          zoneCount: 5,
        );
        final calls = <String>[];
        ArrowNetInference net(String name) => (rgb, size) async {
          calls.add('$name@$size');
          final grid = size ~/ 2;
          return (Float32List(grid * grid), Float32List(2 * grid * grid));
        };
        final image = img.Image(width: 512, height: 512, numChannels: 3);
        image.setPixelRgb(0, 0, 255, 255, 255);
        final engine = LearnedArrowEngine(
          inference: net('full'),
          inputSize: 1024,
          spotInference: net('spot'),
          spotInputSize: 512,
        );

        await engine.detectArrows(RecognitionImage(image: image, face: face));
        await engine.detectArrows(RecognitionImage(image: image, face: spot));

        expect(calls, ['full@1024', 'spot@512']);
      },
    );

    test('release frees both the full-size and the spot artifact', () {
      final released = <String>[];
      final engine = LearnedArrowEngine(
        inference: (_, _) async => (Float32List(0), Float32List(0)),
        releaseInference: () => released.add('full'),
        spotInference: (_, _) async => (Float32List(0), Float32List(0)),
        releaseSpotInference: () => released.add('spot'),
      );

      engine.release();

      expect(released, ['full', 'spot']);
    });

    test('without a spot artifact, spots use the full-size one', () async {
      const spot = TargetFace(
        id: 'spot',
        name: 'Spot',
        diameterCm: 20,
        zoneCount: 5,
      );
      final sizes = <int>[];
      final image = img.Image(width: 512, height: 512, numChannels: 3);
      image.setPixelRgb(0, 0, 255, 255, 255);
      final engine = LearnedArrowEngine(
        inference: (rgb, size) async {
          sizes.add(size);
          final grid = size ~/ 2;
          return (Float32List(grid * grid), Float32List(2 * grid * grid));
        },
        inputSize: 1024,
      );

      await engine.detectArrows(RecognitionImage(image: image, face: spot));

      expect(sizes, [1024]);
    });

    test('a 1024 artifact maps its centers back to face space', () async {
      const size = 1024;
      const grid = 512;
      const cell = 300 * grid + 100;
      final heat = Float32List(grid * grid)..[cell] = 0.9;
      final image = img.Image(width: 512, height: 512, numChannels: 3);
      image.setPixelRgb(0, 0, 255, 255, 255);
      final engine = LearnedArrowEngine(
        inference: (_, _) async => (heat, Float32List(2 * grid * grid)),
        inputSize: size,
      );

      final candidates = await engine.detectArrows(
        RecognitionImage(image: image, face: face),
      );

      expect(candidates, hasLength(1));
      // (100 + 0.5) * 2 = 201 px and (300 + 0.5) * 2 = 601 px of 1024.
      expect(candidates.single.x, closeTo(2 * 201 / (size - 1) - 1, 1e-9));
      expect(candidates.single.y, closeTo(2 * 601 / (size - 1) - 1, 1e-9));
    });

    test('maps decoded centers to face space, sorted by confidence', () async {
      // grid 256 at input 512; peaks (row, col, value) with offsets.
      const size = 512;
      const grid = 256;
      const cells = grid * grid;
      const a = 100 * grid + 40; // value 0.95, offset (0.25, -0.25)
      const b = 60 * grid + 220; // value 0.85, no offset
      const c = 200 * grid + 150; // value 0.70, no offset
      final heat = Float32List(cells);
      heat[a] = 0.95;
      heat[b] = 0.85;
      heat[c] = 0.70;
      final offset = Float32List(2 * cells);
      offset[a] = 0.25;
      offset[cells + a] = -0.25;

      final image = img.Image(width: size, height: size, numChannels: 3);
      image.setPixelRgb(0, 0, 255, 255, 255);
      final engine = LearnedArrowEngine(
        inference: (_, _) async => (heat, offset),
      );

      final candidates = await engine.detectArrows(
        RecognitionImage(image: image, face: face),
      );

      // Confidence-sorted (float32 storage: ~1e-8 slack), spot 0,
      // face coords via 2·px/(size−1)−1.
      final confidences = candidates.map((c) => c.confidence).toList();
      expect(confidences[0], closeTo(0.95, 1e-6));
      expect(confidences[1], closeTo(0.85, 1e-6));
      expect(confidences[2], closeTo(0.70, 1e-6));
      expect(candidates.every((c) => c.spot == 0), isTrue);

      // Peak a: px = (40 + 0.5 + 0.25)·2 = 81.5, py = (100 + 0.5 − 0.25)·2 = 200.5.
      expect(candidates[0].x, closeTo(2 * 81.5 / (size - 1) - 1, 1e-9));
      expect(candidates[0].y, closeTo(2 * 200.5 / (size - 1) - 1, 1e-9));
      // Peak b: px = 441, py = 121.
      expect(candidates[1].x, closeTo(2 * 441 / (size - 1) - 1, 1e-9));
      expect(candidates[1].y, closeTo(2 * 121 / (size - 1) - 1, 1e-9));
      // Peak c: px = 301, py = 401.
      expect(candidates[2].x, closeTo(2 * 301 / (size - 1) - 1, 1e-9));
      expect(candidates[2].y, closeTo(2 * 401 / (size - 1) - 1, 1e-9));
    });
    test('collapses a plateau and near-duplicates within 5 mm', () async {
      const size = 512;
      const grid = 256;
      const cells = grid * grid;
      const plateau = 100 * grid + 40; // two equal adjacent cells, 2 px apart
      const far = 200 * grid + 150;
      final heat = Float32List(cells);
      heat[plateau] = 0.90;
      heat[plateau + 1] = 0.90;
      heat[far] = 0.60;
      final image = img.Image(width: size, height: size, numChannels: 3);
      image.setPixelRgb(0, 0, 255, 255, 255);
      final engine = LearnedArrowEngine(
        inference: (_, _) async => (heat, Float32List(2 * cells)),
      );

      final candidates = await engine.detectArrows(
        RecognitionImage(image: image, face: face),
      );

      expect(candidates, hasLength(2));
      expect(candidates[0].confidence, closeTo(0.90, 1e-6));
      expect(candidates[1].confidence, closeTo(0.60, 1e-6));
    });

    test(
      'feeds the seam resized row-major RGB and decodes nothing on silence',
      () async {
        // A 1024-px recognition image (the larger faces rectify past
        // 512): the seam must see 512² bytes; a silent heatmap yields
        // no candidates.
        Uint8List? seen;
        int? seenSize;
        const size = 512;
        final image = img.Image(width: 1024, height: 1024, numChannels: 3);
        img.fillRect(
          image,
          x1: 0,
          y1: 0,
          x2: 511,
          y2: 511,
          color: img.ColorRgb8(200, 30, 30),
        );
        img.fillRect(
          image,
          x1: 512,
          y1: 0,
          x2: 1023,
          y2: 511,
          color: img.ColorRgb8(30, 200, 30),
        );
        img.fillRect(
          image,
          x1: 0,
          y1: 512,
          x2: 511,
          y2: 1023,
          color: img.ColorRgb8(30, 30, 200),
        );
        img.fillRect(
          image,
          x1: 512,
          y1: 512,
          x2: 1023,
          y2: 1023,
          color: img.ColorRgb8(220, 220, 220),
        );

        final engine = LearnedArrowEngine(
          inference: (rgb, s) async {
            seen = rgb;
            seenSize = s;
            return (
              Float32List((s ~/ 2) * (s ~/ 2)),
              Float32List(2 * (s ~/ 2) * (s ~/ 2)),
            );
          },
        );

        final candidates = await engine.detectArrows(
          RecognitionImage(image: image, face: face),
        );

        expect(candidates, isEmpty);
        expect(seenSize, size);
        expect(seen, isNotNull);
        expect(seen!.length, size * size * 3);
        // Quadrant interiors survive the bilinear downscale intact.
        int at(int x, int y) => (y * size + x) * 3;
        expect(seen!.sublist(at(128, 128), at(128, 128) + 3), [200, 30, 30]);
        expect(seen!.sublist(at(384, 128), at(384, 128) + 3), [30, 200, 30]);
        expect(seen!.sublist(at(128, 384), at(128, 384) + 3), [30, 30, 200]);
        expect(seen!.sublist(at(384, 384), at(384, 384) + 3), [220, 220, 220]);
      },
    );

    test('a flat frame returns before inference', () async {
      var called = false;
      final engine = LearnedArrowEngine(
        inference: (_, _) async {
          called = true;
          return (Float32List(0), Float32List(0));
        },
      );
      final candidates = await engine.detectArrows(
        RecognitionImage(
          image: img.Image(width: 512, height: 512, numChannels: 3),
          face: face,
        ),
      );

      expect(candidates, isEmpty);
      expect(called, isFalse);
      expect(isFlatImage(Uint8List(12)), isTrue);
      expect(
        isFlatImage(Uint8List.fromList([0, 0, 0, 255, 255, 255])),
        isFalse,
      );
    });

    group('rotation test-time augmentation', () {
      // A "perfect net": it finds the one white pixel in whatever frame it
      // is given and puts a confidence-1 peak with an exact offset on it.
      // If a pass were turned back wrongly, the four passes would disagree
      // and the averaged peak would fall to 0.25.
      Future<(Float32List, Float32List)> perfectNet(
        Uint8List rgb,
        int size,
      ) async {
        const grid = 256;
        const cells = grid * grid;
        var at = 0;
        while (rgb[at * 3] != 255) {
          at++;
        }
        final x = at % size;
        final y = at ~/ size;
        final heat = Float32List(cells);
        final offset = Float32List(2 * cells);
        final cell = (y ~/ 2) * grid + x ~/ 2;
        heat[cell] = 1;
        offset[cell] = x / 2 - (x ~/ 2 + 0.5);
        offset[cells + cell] = y / 2 - (y ~/ 2 + 0.5);
        return (heat, offset);
      }

      for (final (x, y) in [(300, 100), (5, 400), (511, 0), (256, 257)]) {
        test('the four turned passes agree on a hole at ($x, $y)', () async {
          final image = img.Image(width: 512, height: 512, numChannels: 3);
          image.setPixelRgb(x, y, 255, 255, 255);
          var calls = 0;
          final engine = LearnedArrowEngine(
            inference: (rgb, size) {
              calls++;
              return perfectNet(rgb, size);
            },
            peakThreshold: 0.5,
            rotations: 4,
          );

          final candidates = await engine.detectArrows(
            RecognitionImage(image: image, face: face),
          );

          expect(calls, 4);
          expect(candidates, hasLength(1));
          expect(candidates.single.confidence, closeTo(1, 1e-6));
          expect(candidates.single.x, closeTo(2 * x / 511 - 1, 1e-4));
          expect(candidates.single.y, closeTo(2 * y / 511 - 1, 1e-4));
        });
      }

      test('one rotation runs the net once', () async {
        final image = img.Image(width: 512, height: 512, numChannels: 3);
        image.setPixelRgb(300, 100, 255, 255, 255);
        var calls = 0;
        final engine = LearnedArrowEngine(
          inference: (rgb, size) {
            calls++;
            return perfectNet(rgb, size);
          },
          peakThreshold: 0.5,
        );

        await engine.detectArrows(RecognitionImage(image: image, face: face));

        expect(calls, 1);
      });

      test('the default threshold follows the rotation count', () async {
        final image = img.Image(width: 512, height: 512, numChannels: 3);
        image.setPixelRgb(300, 100, 255, 255, 255);
        // A peak of 0.22 clears the rotated 0.20 but not the single 0.25.
        Future<(Float32List, Float32List)> weakNet(
          Uint8List rgb,
          int size,
        ) async {
          final (heat, offset) = await perfectNet(rgb, size);
          for (var i = 0; i < heat.length; i++) {
            heat[i] *= 0.22;
          }
          return (heat, offset);
        }

        Future<int> found(int rotations) async {
          final engine = LearnedArrowEngine(
            inference: weakNet,
            rotations: rotations,
          );
          final candidates = await engine.detectArrows(
            RecognitionImage(image: image, face: face),
          );
          return candidates.length;
        }

        expect(await found(1), 0);
        expect(await found(4), 1);
      });
    });
  });
}
