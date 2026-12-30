import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:upshot/recognition/conic_bootstrap.dart';
import 'package:upshot/recognition/learned_inference.dart';
import 'package:upshot/recognition/ring_edge_evidence.dart';

class _FakeSession implements LiteRtSession {
  _FakeSession(this.inputByteSizes, this.outputByteSizes, this.output);

  @override
  final List<int> inputByteSizes;
  @override
  final List<int> outputByteSizes;
  final Float32List output;
  bool closed = false;

  @override
  List<Float32List> run(List<Float32List> inputs) => [output];

  @override
  void close() => closed = true;
}

/// Five-channel edge maps of concentric circles of face radius
/// 0.2…1.0 (channel 0…4) around ([cx], [cy]) on a [size]² grid, with
/// a Gaussian cross-section one cell wide.
Float32List _ringMaps(int size, double cx, double cy, double faceRadius) {
  final prob = Float32List(size * size * 5);
  for (var y = 0; y < size; y++) {
    for (var x = 0; x < size; x++) {
      final distance = math.sqrt((x - cx) * (x - cx) + (y - cy) * (y - cy));
      for (var c = 0; c < 5; c++) {
        final off = distance - (c + 1) * 0.2 * faceRadius;
        prob[(y * size + x) * 5 + c] = math.exp(-off * off / 2);
      }
    }
  }
  return prob;
}

EdgeMaps _maps(Float32List prob, int size, [double scale = 1]) => EdgeMaps(
  prob: prob,
  width: size,
  height: size,
  scaleX: scale,
  scaleY: scale,
);

void main() {
  group('resizeBilinear', () {
    test('keeps a flat image flat', () {
      final flat = Uint8List.fromList(List.filled(40 * 30 * 3, 77));
      final out = resizeBilinear(flat, 40, 30, 16, 12);
      expect(out.length, 16 * 12 * 3);
      expect(out.every((v) => v == 77), isTrue);
    });

    test('averages instead of aliasing on a downscale', () {
      // 1-pixel stripes: a plain two-tap sampler would return 0 or 255.
      const width = 64;
      final stripes = Uint8List(width * 8 * 3);
      for (var y = 0; y < 8; y++) {
        for (var x = 0; x < width; x++) {
          for (var c = 0; c < 3; c++) {
            stripes[(y * width + x) * 3 + c] = x.isEven ? 0 : 255;
          }
        }
      }
      final out = resizeBilinear(stripes, width, 8, 8, 8);
      for (var x = 0; x < 8; x++) {
        expect(out[x * 3], inInclusiveRange(120, 135));
      }
    });
  });

  test('letterboxEdgeReplicate pads with the last column and row', () {
    final rgb = Uint8List.fromList([
      for (var i = 0; i < 6; i++) ...[i * 10, i * 10 + 1, i * 10 + 2],
    ]); // 3 wide, 2 high
    final out = letterboxEdgeReplicate(rgb, 3, 2, 4);
    double at(int x, int y) => out[(y * 4 + x) * 3] * 255;
    expect(at(0, 0), closeTo(0, 1e-3));
    expect(at(2, 1), closeTo(50, 1e-3));
    expect(at(3, 0), closeTo(20, 1e-3)); // replicated column
    expect(at(1, 3), closeTo(40, 1e-3)); // replicated row
    expect(at(3, 3), closeTo(50, 1e-3)); // corner
  });

  test('rectifyFace samples the photo through the inverse transform', () {
    // A 100×100 photo whose pixel value is its x coordinate; the
    // transform sends photo (0, 0) to face (-1, -1) and (100, 100) to
    // (1, 1).
    final rgb = Uint8List(100 * 100 * 3);
    for (var y = 0; y < 100; y++) {
      for (var x = 0; x < 100; x++) {
        for (var c = 0; c < 3; c++) {
          rgb[(y * 100 + x) * 3 + c] = x;
        }
      }
    }
    const estimate = [0.02, 0.0, -1.0, 0.0, 0.02, -1.0, 0.0, 0.0, 1.0];
    final out = rectifyFace(rgb, 100, 100, estimate, 101);
    expect(out[0], 0);
    expect(out[(50 * 101 + 50) * 3], 50);
    expect(out[(50 * 101 + 99) * 3], 99);
    // Photo x = 100 lies outside the 0…99 grid: zero.
    expect(out[(50 * 101 + 100) * 3], 0);
  });

  group('edge-map geometry', () {
    test('voteCentre finds the common ring centre', () {
      final (x, y) = voteCentre(_maps(_ringMaps(192, 90, 100, 70), 192))!;
      expect(x, closeTo(90, 1.5));
      expect(y, closeTo(100, 1.5));
    });

    test('voteCentre declines a map with no rings', () {
      expect(voteCentre(_maps(Float32List(64 * 64 * 5), 64)), isNull);
    });

    test('rayPeaks reads every ring at its radius', () {
      final peaks = rayPeaks(
        _maps(_ringMaps(192, 90, 100, 70), 192),
        90,
        100,
        48,
        0.5,
      );
      for (var c = 0; c < 4; c++) {
        expect(peaks[c], hasLength(48));
        for (final (x, y) in peaks[c]) {
          final radius = math.sqrt((x - 90) * (x - 90) + (y - 100) * (y - 100));
          expect(radius, closeTo((c + 1) * 14, 0.25));
        }
      }
    });
  });

  group('RingEdgeEvidence', () {
    test('maps the photo-pass points back to photo pixels', () {
      // A 400×300 photo letterboxed to 640: scale 1.6, grid 320².
      final photo = img.Image(width: 400, height: 300);
      final (gx, gy) = _maps(Float32List(0), 320, 1.6).toGrid((200, 150));
      // Face radius 60 photo px = 48 grid cells.
      final prob = _ringMaps(320, gx, gy, 48);
      final evidence = RingEdgeEvidence(
        photoInference: (_, _) => prob,
        faceInference: (_, _) => throw StateError('unused'),
      );
      final points = evidence.photoPoints(photo)!;
      expect(points.centre.$1, closeTo(200, 2));
      expect(points.centre.$2, closeTo(150, 2));
      for (var c = 0; c < 4; c++) {
        final ring = points.rings[conicRingRadii.keys.elementAt(c)]!;
        expect(ring, hasLength(48));
        for (final (x, y) in ring) {
          final radius = math.sqrt(
            (x - points.centre.$1) * (x - points.centre.$1) +
                (y - points.centre.$2) * (y - points.centre.$2),
          );
          expect(radius, closeTo(60 * (c + 1) * 0.2, 0.6));
        }
      }
    });

    test('layout displacements vanish on a face with exact rings', () {
      // The rectified face is 512² letterboxed to 384² (grid 192²).
      final (gx, gy) = _maps(Float32List(0), 192, 0.75).toGrid((256, 256));
      // Face radius 256 face-image px = 96 grid cells.
      final prob = _ringMaps(192, gx, gy, 96);
      final evidence = RingEdgeEvidence(
        photoInference: (_, _) => throw StateError('unused'),
        faceInference: (_, _) => prob,
      );
      // Any invertible transform: the fake net ignores the pixels.
      final displacements = evidence.layoutDisplacements(
        img.Image(width: 64, height: 64),
        const [0.03, 0.0, -1.0, 0.0, 0.03, -1.0, 0.0, 0.0, 1.0],
      );
      expect(displacements, hasLength(4 * 48));
      for (final (d, _) in displacements) {
        expect(d.abs(), lessThan(0.004));
      }
    });
  });

  group('ringEdgeInference', () {
    test('runs a conforming model and releases it', () {
      const size = 64;
      final output = Float32List(32 * 32 * 5);
      final session = _FakeSession(
        [size * size * 3 * 4],
        [32 * 32 * 5 * 4],
        output,
      );
      final inference = ringEdgeInference(
        Uint8List(0),
        compile: (_) => session,
      );
      expect(inference(Float32List(size * size * 3), size), same(output));
      expect(session.closed, isTrue);
    });

    test('names the contract when the model disagrees', () {
      final session = _FakeSession([12], [20], Float32List(5));
      final inference = ringEdgeInference(
        Uint8List(0),
        compile: (_) => session,
      );
      expect(
        () => inference(Float32List(64 * 64 * 3), 64),
        throwsA(
          isA<StateError>().having(
            (e) => e.message,
            'message',
            contains('does not match its contract'),
          ),
        ),
      );
      expect(session.closed, isTrue);
    });
  });
}
