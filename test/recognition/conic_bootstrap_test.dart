import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:upshot/recognition/conic_bootstrap.dart';
import 'package:upshot/recognition/conic_geometry.dart';

/// Photos whose R-B ring sits at the 0.8 coverage gate: its robust
/// fit reads 0.79–0.85 depending on the RANSAC draw, so the Python
/// reference (torch generator) dropped the ring where the Dart port
/// (dart:math generator) keeps it. Only the transform is compared.
const _marginalCoverage = {'fita/101.jpeg'};

/// Golden rows from the Python bootstrap
/// (`training/experiments/task_b_conic_fixtures.py`): the ring points
/// it fitted, and the transform, gates and layout displacements it
/// produced.
List<Map<String, Object?>> _golden() {
  final text = File('test/recognition/fixtures/conic_bootstrap_golden.json')
      .readAsStringSync();
  return [
    for (final row in jsonDecode(text) as List<Object?>)
      row! as Map<String, Object?>,
  ];
}

Point2 _point(Object? raw) {
  final pair = raw! as List<Object?>;
  return ((pair[0]! as num).toDouble(), (pair[1]! as num).toDouble());
}

Map<String, List<Point2>> _rings(Map<String, Object?> row) => {
  for (final entry in (row['rings']! as Map<String, Object?>).entries)
    entry.key: [for (final p in entry.value! as List<Object?>) _point(p)],
};

LayoutDisplacements _layout(Map<String, Object?> row) => [
  for (final d in row['displacements']! as List<Object?>)
    (
      ((d! as List<Object?>)[0]! as num).toDouble(),
      (d as List<Object?>)[1]! as String,
    ),
];

double _radius(List<double> m, Point2 p) {
  final w = m[6] * p.$1 + m[7] * p.$2 + m[8];
  final x = (m[0] * p.$1 + m[1] * p.$2 + m[2]) / w;
  final y = (m[3] * p.$1 + m[4] * p.$2 + m[5]) / w;
  return math.sqrt(x * x + y * y);
}

void main() {
  final rows = _golden();

  group('conicBootstrap against the Python reference', () {
    for (final row in rows) {
      test('${row['id']} (${row['route']})', () {
        final result = conicBootstrap(_rings(row), (_) => _layout(row));
        expect(result, isNotNull);
        expect(result!.route.name, row['route']);

        // The transform is gauge-free up to a rotation of the face
        // about its centre, so compare where each ring point lands in
        // radius, not the matrix entries.
        final reference = [
          for (final v in row['estimate']! as List<Object?>)
            (v! as num).toDouble(),
        ];
        var worst = 0.0;
        for (final points in _rings(row).values) {
          for (final p in points) {
            worst = math.max(
              worst,
              (_radius(result.estimate, p) - _radius(reference, p)).abs(),
            );
          }
        }
        expect(worst, lessThan(0.01), reason: 'radial disagreement');
        if (_marginalCoverage.contains(row['id'])) return;

        final gates = (row['gates']! as Map<String, Object?>).map(
          (key, value) => MapEntry(key, (value! as num).toDouble()),
        );
        expect(result.gates['inc_p95'], closeTo(gates['inc_p95']!, 1e-4));
        expect(result.gates['stability'], closeTo(gates['stability']!, 1e-4));
        // The recorded displacements are rounded to 1e-5.
        expect(
          result.gates['layout_median'],
          closeTo(gates['layout_median']!, 1e-4),
        );
        expect(result.gates['inner_p95'], closeTo(gates['inner_p95']!, 1e-4));
        expect(result.gates['n_rings'], gates['n_rings']);
        // Python recorded its own (tighter) limits; apply Dart's to its gates.
        final limits = conicGateLimits(gates['n_rings']!);
        expect(
          result.accepted,
          gates['inc_p95']! <= limits.incidenceP95 &&
              gates['stability']! <= limits.stability &&
              gates['layout_median']! <= maxLayoutMedian &&
              gates['inner_p95']! <= maxInnerLayoutP95,
        );
      });
    }
  });

  test('a single ring and no pooled evidence is refused', () {
    final rings = _rings(rows.first);
    final only = {'K-W': rings['K-W']!, 'G-R': <Point2>[], 'R-B': <Point2>[]};
    expect(conicBootstrap(only, (_) => const []), isNull);
  });

  test('exact rings keep their points and count every ring', () {
    // Noise-free concentric circles: the residual scale is at rounding
    // level, so the 3·scale band must be floored or it drops every
    // point and the ring count over-reports what the fit used.
    Map<String, List<Point2>> circles() => {
      for (final entry in const {
        'K-W': 800.0,
        'R-B': 400.0,
        'G-R': 200.0,
      }.entries)
        entry.key: [
          for (var i = 0; i < 120; i++)
            (
              1000 + entry.value * math.cos(2 * math.pi * i / 120),
              1000 + entry.value * math.sin(2 * math.pi * i / 120),
            ),
        ],
    };
    final result = conicBootstrap(circles(), (_) => const []);
    expect(result, isNotNull);
    expect(result!.gates['n_rings'], 3);
    expect(result.gates['n_points'], 360);
  });

  test('rings that are not at their claimed radii are refused', () {
    // Concentric circles at 800 and 600 labelled as the 0.8 and 0.4
    // boundaries: a pair, but not this target's rings.
    Map<String, List<Point2>> circles() => {
      for (final entry in const {'K-W': 800.0, 'R-B': 600.0}.entries)
        entry.key: [
          for (var i = 0; i < 120; i++)
            (
              1000 + entry.value * math.cos(2 * math.pi * i / 120),
              1000 + entry.value * math.sin(2 * math.pi * i / 120),
            ),
        ],
    };
    expect(conicBootstrap(circles(), (_) => const []), isNull);
  });

  test('thin evidence keeps the vetted limits', () {
    final strong = conicGateLimits(4);
    final thin = conicGateLimits(2);
    expect(strong.incidenceP95, maxIncidenceP95);
    expect(strong.stability, maxStability);
    expect(thin.incidenceP95, 0.015);
    expect(thin.stability, 0.02);
    expect(conicGateLimits(3).stability, maxStability);
  });
}
