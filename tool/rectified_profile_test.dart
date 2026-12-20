/// Radial zone-color profile of a RECTIFIED face image — the
/// numeric calibration verdict (recognition debugging protocol: no
/// human — and no image-reading agent — should be the first check
/// on a calibration; this turns "is it right?" into a table).
///
/// The rectified image is square with the face centered and one
/// face radius spanning half the width (rectifyToFace's contract),
/// so sampling circles at face radii 0.05…0.95 and classifying each
/// sample against the WA palette must show: gold inside 0.2, red to
/// 0.4, blue to 0.6, black to 0.8, white to 1.0. A calibration that
/// locked onto the wrong ring inverts or shifts the order — visible
/// as a low band-match rate, not just a slightly-off ring.
///
/// 3-spot spots are NOT 10-zone faces: five equal zones score 10..6
/// (Book 3 §12.2.2.2, see TargetFace) with the printed colors gold
/// 10+9, red 8+7, blue 6 — ink tiles the full radius and there is no
/// black or white ring. Judging a spot rectification against the
/// 10-zone table produces a bogus "wrong ring" verdict (learned the
/// hard way, 2026-12-20: every spot read gold→red at ~0.45 while the
/// user's eyes said the calibrations were good). Pass LAYOUT=spot
/// for spot rectifications: gold to 0.4, red to 0.8, blue to 1.0.
///
/// Usage:
/// ```
/// flutter test tool/rectified_profile_test.dart \
///   --dart-define=PHOTO=debug_out/<photo basename>/02_rectified.png
/// flutter test tool/rectified_profile_test.dart \
///   --dart-define=PHOTO=debug_out/<photo>/spot0/02_rectified.png \
///   --dart-define=LAYOUT=spot
/// ```
library;

// print() is the harness's output interface, not stray app logging.
// ignore_for_file: avoid_print

import 'dart:io';
import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;

const _photoPath = String.fromEnvironment('PHOTO');

/// `full` (default): the 10-zone single face. `spot`: one 3-spot
/// spot — five equal zones 10..6, colors gold/red/blue, no black or
/// white ring (see the library docs).
const _layoutArg = String.fromEnvironment('LAYOUT', defaultValue: 'full');

const _zones = <String, (int, int, int)>{
  'G': (255, 214, 10), // gold (10/9)
  'R': (227, 28, 35), // red (8/7)
  'B': (0, 158, 224), // blue (6/5)
  'K': (24, 24, 24), // black (4/3)
  'W': (248, 248, 242), // white (2/1)
};

String? _classify(int r, int g, int b) {
  String? best;
  var bestDistance = 80.0; // tolerance: shading/JPEG must not break it
  for (final entry in _zones.entries) {
    final (zr, zg, zb) = entry.value;
    final d = math.sqrt(
      (r - zr) * (r - zr) + (g - zg) * (g - zg) + (b - zb) * (b - zb),
    );
    if (d < bestDistance) {
      bestDistance = d;
      best = entry.key;
    }
  }
  return best;
}

String _expectedAt(double radius) {
  if (_layoutArg == 'spot') {
    if (radius <= 0.4) return 'G';
    if (radius <= 0.8) return 'R';
    return 'B';
  }
  if (radius <= 0.2) return 'G';
  if (radius <= 0.4) return 'R';
  if (radius <= 0.6) return 'B';
  if (radius <= 0.8) return 'K';
  return 'W';
}

void main() {
  test('radial zone profile', () {
    if (_photoPath.isEmpty) {
      throw ArgumentError('PHOTO is required — see the library docs');
    }
    final image = img.decodeImage(File(_photoPath).readAsBytesSync())!;
    final centerX = (image.width - 1) / 2;
    final centerY = (image.height - 1) / 2;
    final faceRadius = (math.min(image.width, image.height) - 1) / 2;

    print('rectified image: ${image.width}x${image.height}');
    print('\nradius  dominant  share   want  ok');
    var matches = 0;
    var bands = 0;
    var otherSamples = 0;
    var totalSamples = 0;
    String? previousDominant;
    final transitions = <String, double>{};
    for (var band = 1; band <= 19; band++) {
      final radius = band * 0.05;
      final counts = <String, int>{};
      const samples = 72;
      for (var s = 0; s < samples; s++) {
        final angle = 2 * math.pi * s / samples;
        final x = (centerX + radius * faceRadius * math.cos(angle)).round();
        final y = (centerY + radius * faceRadius * math.sin(angle)).round();
        if (x < 0 || y < 0 || x >= image.width || y >= image.height) continue;
        final p = image.getPixel(x, y);
        final label =
            _classify(p.r.round(), p.g.round(), p.b.round()) ?? 'other';
        counts[label] = (counts[label] ?? 0) + 1;
        totalSamples++;
        if (label == 'other') otherSamples++;
      }
      final dominant = counts.entries.isNotEmpty
          ? (counts.entries.toList()
                  ..sort((a, b) => b.value.compareTo(a.value)))
                .first
                .key
          : 'other';
      final share = counts.isNotEmpty
          ? (counts[dominant]! / counts.values.reduce((a, b) => a + b))
          : 0.0;
      final expected = _expectedAt(radius);
      final ok = dominant == expected;
      if (dominant != 'other' && dominant != previousDominant) {
        transitions[dominant] = radius;
        previousDominant = dominant;
      }
      bands++;
      if (ok) matches++;
      print(
        '${radius.toStringAsFixed(2).padLeft(6)}  '
        '${dominant.padRight(8)}  ${(100 * share).round().toString().padLeft(3)}%   '
        '$expected     ${ok ? 'ok' : 'X'}',
      );
    }
    final rate = 100 * matches / bands;
    final otherRate = 100 * otherSamples / totalSamples;
    final verdict = otherRate > 60
        ? 'TOO DIM TO JUDGE (colors off-palette) — check the ink bands: '
              'the gold→red and blue band positions above are the only signal'
        : (rate >= 90 ? 'PLAUSIBLE' : 'WRONG');
    print(
      '\nzone order: $matches/$bands bands match '
      '(${rate.round()}%), ${otherRate.round()}% of samples unclassifiable '
      '— $verdict',
    );
    if (transitions.containsKey('R')) {
      final want = _layoutArg == 'spot' ? '0.40' : '0.20';
      print(
        'gold→red transition at ${transitions['R']!.toStringAsFixed(2)} '
        '(want $want)',
      );
    }
    if (_layoutArg == 'spot') {
      if (transitions.containsKey('B')) {
        print(
          'red→blue transition at ${transitions['B']!.toStringAsFixed(2)} '
          '(want 0.80)',
        );
      }
    } else if (transitions.containsKey('W')) {
      print(
        'black→white transition at ${transitions['W']!.toStringAsFixed(2)} '
        '(want 0.80)',
      );
    }
  });
}
