/// Photo content stats for the recognition debugging effort
/// (tooling, not app code): prints what is *in* a photo as numbers
/// and an ASCII map, so the structure is readable without eyes on
/// the image.
///
/// - fraction of pixels near each WA zone color (gold, red, blue,
///   black, white) and near the synthetic boss tan;
/// - per-color bounding boxes and centroids;
/// - a coarse grid map: each cell is the average color of its block,
///   classified to the nearest WA color (G/R/B/K/W) or '.' when
///   nothing is close.
///
/// Usage:
/// ```
/// flutter test tool/photo_stats_test.dart --dart-define=PHOTO=debug_photos/x.jpg
/// ```
library;

// print() is the harness's output interface, not stray app logging.
// ignore_for_file: avoid_print

import 'dart:io';
import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;

const _photoPath = String.fromEnvironment('PHOTO');
const _gridArg = String.fromEnvironment('GRID', defaultValue: '48');
const _centerArg = String.fromEnvironment('CENTER', defaultValue: '');

const _zones = <String, (int, int, int)>{
  'G': (255, 214, 10), // gold (10/9)
  'R': (227, 28, 35), // red (8/7)
  'B': (0, 158, 224), // blue (6/5)
  'K': (24, 24, 24), // black (4/3)
  'W': (248, 248, 242), // white (2/1)
  'T': (112, 102, 92), // synthetic boss tan (reference only)
};

void main() {
  test('photo content stats', () {
    if (_photoPath.isEmpty) {
      throw ArgumentError('PHOTO is required');
    }
    final image = img.decodeImage(File(_photoPath).readAsBytesSync())!;
    print('image: ${image.width}x${image.height}');

    final counts = <String, int>{};
    final sums = <String, ({int x, int y, int n})>{};
    var total = 0;
    for (final p in image) {
      total++;
      final label = _classify(p.r.round(), p.g.round(), p.b.round());
      if (label == null) continue;
      counts[label] = (counts[label] ?? 0) + 1;
      final s = sums.putIfAbsent(label, () => (x: 0, y: 0, n: 0));
      sums[label] = (x: s.x + p.x, y: s.y + p.y, n: s.n + 1);
    }
    print('\npixel classification (share of image, centroid):');
    final order = counts.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    for (final entry in order) {
      final s = sums[entry.key]!;
      print(
        '  ${entry.key}: ${(100 * entry.value / total).toStringAsFixed(1)}%  '
        'centroid (${(s.x / s.n).toStringAsFixed(0)}, '
        '${(s.y / s.n).toStringAsFixed(0)})',
      );
    }

    // Bounding boxes per color.
    print('\nbounding boxes (minX,minY - maxX,maxY):');
    final boxes = <String, List<int>>{};
    for (final p in image) {
      final label = _classify(p.r.round(), p.g.round(), p.b.round());
      if (label == null) continue;
      final box = boxes.putIfAbsent(label, () => [p.x, p.y, p.x, p.y]);
      box[0] = math.min(box[0], p.x);
      box[1] = math.min(box[1], p.y);
      box[2] = math.max(box[2], p.x);
      box[3] = math.max(box[3], p.y);
    }
    final sortedBoxes = boxes.keys.toList()..sort();
    for (final label in sortedBoxes) {
      final b = boxes[label]!;
      print(
        '  $label: (${b[0]},${b[1]}) - (${b[2]},${b[3]})  '
        '${b[2] - b[0] + 1}x${b[3] - b[1] + 1}',
      );
    }

    // The ASCII map: each cell averaged, then classified.
    final grid = int.parse(_gridArg);
    final cellWidth = image.width / grid;
    final cellHeight = image.height / grid;
    final buffer = StringBuffer(
      '\nASCII map ($grid x $grid; '
      'G=gold R=red B=blue K=black W=white .=other):\n',
    );
    for (var gy = 0; gy < grid; gy++) {
      final row = StringBuffer();
      for (var gx = 0; gx < grid; gx++) {
        var r = 0.0, g = 0.0, b = 0.0;
        var n = 0;
        final x0 = (gx * cellWidth).floor();
        final x1 = math.min(image.width, ((gx + 1) * cellWidth).ceil());
        final y0 = (gy * cellHeight).floor();
        final y1 = math.min(image.height, ((gy + 1) * cellHeight).ceil());
        for (var y = y0; y < y1; y++) {
          for (var x = x0; x < x1; x++) {
            final p = image.getPixel(x, y);
            r += p.r;
            g += p.g;
            b += p.b;
            n++;
          }
        }
        final label = _classify(
          (r / n).round(),
          (g / n).round(),
          (b / n).round(),
        );
        row.write(label ?? '.');
      }
      buffer.writeln(row);
    }
    print(buffer);

    // Radial color profile around each CENTER: for each radius, the
    // share of the ring's pixels nearest each WA color — zone
    // boundaries appear as transitions, so the face radius can be
    // read off. Multiple centers separated by ';' (one per spot on
    // multi-spot sheets).
    if (_centerArg.isNotEmpty) {
      for (final center in _centerArg.split(';')) {
        final parts = center.split(',').map(double.parse).toList();
        final (cx, cy) = (parts[0], parts[1]);
        final maxR = math.sqrt(cx * cx + cy * cy).ceil();
        print(
          '\nradial profile around ($cx, $cy): '
          'radius, then per-color share of that ring',
        );
        print('  r    G     R     B     K     W    .');
        for (var r = 8; r <= maxR; r += 8) {
          final counts = <String, int>{};
          var n = 0;
          for (var i = 0; i < 720; i++) {
            final a = 2 * math.pi * i / 720;
            final x = (cx + r * math.cos(a)).round();
            final y = (cy + r * math.sin(a)).round();
            if (x < 0 || y < 0 || x >= image.width || y >= image.height) {
              continue;
            }
            final p = image.getPixel(x, y);
            final label = _classify(p.r.round(), p.g.round(), p.b.round());
            counts[label ?? '.'] = (counts[label ?? '.'] ?? 0) + 1;
            n++;
          }
          if (n == 0) continue;
          String share(String k) =>
              (100 * (counts[k] ?? 0) / n).toStringAsFixed(0).padLeft(3);
          final interesting =
              (counts['G'] ?? 0) + (counts['R'] ?? 0) + (counts['B'] ?? 0) >
              n * 0.15;
          if (interesting || r % 40 == 0) {
            print(
              '  ${r.toString().padLeft(3)}  '
              '${share('G')}  ${share('R')}  ${share('B')}  '
              '${share('K')}  ${share('W')}  ${share('.')}',
            );
          }
        }
      }
    }
  }, timeout: const Timeout(Duration(minutes: 5)));
}

String? _classify(int r, int g, int b) {
  String? best;
  var bestDistance = 80.0; // tolerance: shading/JPEG must not break it
  for (final entry in _zones.entries) {
    if (entry.key == 'T') continue; // tan is reference, not a zone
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
