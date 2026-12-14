import 'package:flutter_test/flutter_test.dart';

import 'package:archery_scorer/domain/session.dart';

ScoredArrow arrow(int value, {bool isX = false}) =>
    ScoredArrow(value: value, isX: isX);

void main() {
  group('ShootingEnd', () {
    test('totals count X as 10', () {
      final end = ShootingEnd(
        index: 0,
        arrows: [arrow(10, isX: true), arrow(10), arrow(9)],
      );
      expect(end.total, 29);
      expect(end.xCount, 1);
      expect(end.countValue(10), 2);
      expect(end.countValue(9), 1);
    });

    test('misses score zero', () {
      final end = ShootingEnd(index: 0, arrows: [arrow(0), arrow(10)]);
      expect(end.total, 10);
      expect(end.countValue(0), 1);
    });
  });

  group('SessionStats', () {
    test('aggregates across ends', () {
      final stats = SessionStats([
        ShootingEnd(
          index: 0,
          arrows: [arrow(10, isX: true), arrow(10), arrow(9)],
        ),
        ShootingEnd(index: 1, arrows: [arrow(9), arrow(8), arrow(0)]),
      ]);
      expect(stats.endCount, 2);
      expect(stats.arrowCount, 6);
      expect(stats.total, 46);
      expect(stats.xCount, 1);
      expect(stats.countValue(9), 2);
      expect(stats.average, closeTo(46 / 6, 1e-9));
    });

    test('empty session has zero average, no division by zero', () {
      const stats = SessionStats([]);
      expect(stats.average, 0);
      expect(stats.total, 0);
      expect(stats.arrowCount, 0);
    });
  });

  group('ScoredArrow', () {
    test('position is optional', () {
      expect(const ScoredArrow(value: 9).hasPosition, isFalse);
      expect(const ScoredArrow(value: 9, x: 0.1, y: -0.2).hasPosition, isTrue);
    });

    test('notation', () {
      expect(arrow(10, isX: true).notation, 'X');
      expect(arrow(0).notation, 'M');
      expect(arrow(7).notation, '7');
    });

    test('defaults to manual source', () {
      expect(const ScoredArrow(value: 9).source, ArrowSource.manual);
    });
  });
}
