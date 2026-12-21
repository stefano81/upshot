/// The KDE behind the density view (#78): peak placement, cluster
/// resolution, small-n refusal, normalization, and symmetry — the
/// math pinned before any pixels exist.
library;

import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:upshot/domain/density.dart';
import 'package:upshot/domain/session.dart';

ScoredArrow _at(double x, double y) => ScoredArrow(value: 10, x: x, y: y);

void main() {
  test('a single arrow peaks at its own position', () {
    final field = spotDensity([for (var i = 0; i < 8; i++) _at(0.1, -0.05)])!;
    // All arrows coincide: the peak is at (0.1, -0.05) and the field
    // falls off in every direction.
    final peak = field.at(0.1, -0.05);
    expect(peak, greaterThan(field.at(0.4, -0.05)));
    expect(peak, greaterThan(field.at(0.1, 0.3)));
    expect(peak, greaterThan(field.at(-0.3, -0.05)));
    // Saturated: eight coincident arrows are the hot pole.
    expect(peak, greaterThan(0.99));
  });

  test('two clusters stay resolved — a valley between the peaks', () {
    final field = spotDensity([
      // A left cluster and a right cluster, a rim's third apart.
      for (var i = 0; i < 6; i++) _at(-0.35, 0),
      for (var i = 0; i < 6; i++) _at(0.35, 0),
    ])!;
    final left = field.at(-0.35, 0);
    final right = field.at(0.35, 0);
    final valley = field.at(0, 0);
    expect(left, greaterThan(0.9));
    expect(right, greaterThan(0.9));
    // The midpoint sits well below either peak — two groups, not
    // one smeared blob.
    expect(valley, lessThan(left * 0.55));
    expect(valley, lessThan(right * 0.55));
  });

  test('fewer than the minimum arrows refuses to estimate', () {
    expect(spotDensity([_at(0, 0), _at(0.1, 0), _at(0, 0.1)]), isNull);
    expect(spotDensity(const []), isNull);
  });

  test('unpositioned arrows do not count toward the minimum', () {
    final arrows = <ScoredArrow>[
      for (var i = 0; i < 4; i++) _at(0.05 * i, 0),
      const ScoredArrow(value: 9),
      const ScoredArrow(value: 8),
    ];
    expect(spotDensity(arrows), isNull);
  });

  test('normalization clips at the percentile, keeping light regions', () {
    final field = spotDensity([
      // One tight hot cluster plus scattered loners.
      for (var i = 0; i < 12; i++) _at(0, 0),
      _at(0.6, 0.6),
      _at(-0.6, -0.5),
    ])!;
    // The loners stay visible (nonzero) instead of washing out
    // against the saturated cluster…
    expect(field.at(0.6, 0.6), greaterThan(0.05));
    // …and the field never exceeds 1.
    var max = 0.0;
    for (var y = 0; y < field.resolution; y++) {
      for (var x = 0; x < field.resolution; x++) {
        max = math.max(max, field.valueAt(x, y));
      }
    }
    expect(max, lessThanOrEqualTo(1));
  });

  test('the field is symmetric under mirrored arrows', () {
    final arrows = [for (var i = 0; i < 8; i++) _at(0.2 * i / 8, 0.15)];
    final mirrored = [for (final a in arrows) _at(-a.x!, -a.y!)];
    final field = spotDensity(arrows)!;
    final mirror = spotDensity(mirrored)!;
    // Point reflection: both axes flip.
    for (var y = 0; y < field.resolution; y++) {
      for (var x = 0; x < field.resolution; x++) {
        expect(
          field.valueAt(x, y),
          closeTo(
            mirror.valueAt(field.resolution - 1 - x, field.resolution - 1 - y),
            1e-6,
          ),
        );
      }
    }
  });
}
