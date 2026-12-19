/// Sheet-template geometry tests (#24): the printed spot layout the
/// sheet-level calibration fits, and the ink-run-end fraction the
/// zone-color estimators derive their geometry from.
library;

import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';

import 'package:upshot/domain/rounds.dart';

void main() {
  group('sheetSpotCentersCm', () {
    test('single-spot faces center their spot at the origin', () {
      expect(face40Single.sheetSpotCentersCm, [(0.0, 0.0)]);
      expect(metricFace122.sheetSpotCentersCm, [(0.0, 0.0)]);
    });

    test('vertical stacks top to bottom, spacing 2.1 radii', () {
      // 20 cm spots: radius 10 cm, so centers 21 cm apart.
      expect(face40Triple.sheetSpotCentersCm, [
        (0.0, -21.0),
        (0.0, 0.0),
        (0.0, 21.0),
      ]);
    });

    test(
      'triangular spots form an equilateral triangle, centroid at origin',
      () {
        final centers = face40TripleTriangle.sheetSpotCentersCm;
        expect(centers.length, 3);
        // Reading order: apex, base left, base right.
        expect(centers[0].$1, 0.0);
        expect(centers[1].$1, lessThan(0.0));
        expect(centers[2].$1, greaterThan(0.0));
        // The apex is above both base spots, the base spots share a row.
        expect(centers[0].$2, lessThan(centers[1].$2));
        expect(centers[1].$2, centers[2].$2);
        // Equilateral: all three pairwise distances agree.
        final sides = {
          _distance(centers[0], centers[1]),
          _distance(centers[0], centers[2]),
          _distance(centers[1], centers[2]),
        };
        expect(sides.length, 1, reason: 'triangle must be equilateral');
        // And the side is the printed spacing: 2.1 x 10 cm.
        expect(sides.single, closeTo(21.0, 1e-9));
        // Centroid at the origin.
        final cx = (centers[0].$1 + centers[1].$1 + centers[2].$1) / 3;
        final cy = (centers[0].$2 + centers[1].$2 + centers[2].$2) / 3;
        expect(cx, closeTo(0.0, 1e-9));
        expect(cy, closeTo(0.0, 1e-9));
      },
    );
  });

  group('sheetCalibrationPointsCm', () {
    test('single-spot faces keep the unit rim extremes', () {
      expect(face40Single.sheetCalibrationPointsCm, [
        (spot: 0, x: 0.0, y: -1.0),
        (spot: 0, x: 1.0, y: 0.0),
        (spot: 0, x: 0.0, y: 1.0),
        (spot: 0, x: -1.0, y: 0.0),
      ]);
    });

    test(
      'vertical: top/bottom spots own the verticals, the middle the sides',
      () {
        // r = 10 cm, centers (0,±21) and (0,0): the four extremes
        // span the column and the side taps belong to the middle
        // spot (tie broken toward the sheet center).
        expect(face40Triple.sheetCalibrationPointsCm, [
          (spot: 0, x: 0.0, y: -31.0), // top of the top spot
          (spot: 1, x: 10.0, y: 0.0), // right of the middle spot
          (spot: 2, x: 0.0, y: 31.0), // bottom of the bottom spot
          (spot: 1, x: -10.0, y: 0.0), // left of the middle spot
        ]);
      },
    );

    test(
      'triangular: apex top, base-right right, base-left bottom and left',
      () {
        final points = face40TripleTriangle.sheetCalibrationPointsCm;
        final centers = face40TripleTriangle.sheetSpotCentersCm;
        final r = face40TripleTriangle.radiusCm;
        // Tap order: top, right, bottom, left — each extreme sits one
        // radius beyond its owning spot's center on the tapped axis.
        expect(points[0].spot, 0); // apex
        expect(points[0].x, centers[0].$1);
        expect(points[0].y, closeTo(centers[0].$2 - r, 1e-9));
        expect(points[1].spot, 2); // base right
        expect(points[1].x, closeTo(centers[2].$1 + r, 1e-9));
        expect(points[1].y, centers[2].$2);
        // The base spots tie on both shared rows; reading order wins.
        expect(points[2].spot, 1); // base left
        expect(points[2].y, closeTo(centers[1].$2 + r, 1e-9));
        expect(points[3].spot, 1); // base left
        expect(points[3].x, closeTo(centers[1].$1 - r, 1e-9));
        // Spanning the sheet: the extremes reach beyond every spot.
        final xs = [for (final p in points) p.x];
        final ys = [for (final p in points) p.y];
        expect(
          xs.reduce((a, b) => a < b ? a : b),
          lessThan(centers.map((c) => c.$1).reduce(math.min) - 1),
        );
        expect(
          xs.reduce((a, b) => a > b ? a : b),
          greaterThan(centers.map((c) => c.$1).reduce(math.max) + 1),
        );
        expect(
          ys.reduce((a, b) => a < b ? a : b),
          lessThan(centers.map((c) => c.$2).reduce(math.min) - 1),
        );
        expect(
          ys.reduce((a, b) => a > b ? a : b),
          greaterThan(centers.map((c) => c.$2).reduce(math.max) + 1),
        );
      },
    );

    test('no three calibration points are collinear (the DLT needs it)', () {
      for (final face in [
        face40Triple,
        face40TripleTriangle,
        face40TripleCompound,
      ]) {
        final points = face.sheetCalibrationPointsCm;
        for (var i = 0; i < points.length; i++) {
          for (var j = i + 1; j < points.length; j++) {
            for (var k = j + 1; k < points.length; k++) {
              final area =
                  (points[j].x - points[i].x) * (points[k].y - points[i].y) -
                  (points[k].x - points[i].x) * (points[j].y - points[i].y);
              expect(
                area.abs(),
                greaterThan(1e-6),
                reason: '$face: points $i, $j, $k are collinear',
              );
            }
          }
        }
      }
    });
  });

  group('inkRunEndRadius', () {
    test('10-zone faces end their ink at 0.6 of the radius', () {
      expect(face40Single.inkRunEndRadius, 0.6);
      expect(metricFace60.inkRunEndRadius, 0.6);
      expect(metricFace80.inkRunEndRadius, 0.6);
      expect(metricFace122.inkRunEndRadius, 0.6);
    });

    test('5-ring 3-spot and 6-ring compound faces ink to the rim', () {
      expect(face40Triple.inkRunEndRadius, 1.0);
      expect(face40TripleTriangle.inkRunEndRadius, 1.0);
      expect(face40TripleCompound.inkRunEndRadius, 1.0);
      expect(compoundFace80.inkRunEndRadius, 1.0);
    });
  });
}

double _distance((double, double) a, (double, double) b) {
  final dx = a.$1 - b.$1;
  final dy = a.$2 - b.$2;
  return math.sqrt(dx * dx + dy * dy);
}
