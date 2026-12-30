import 'package:flutter_test/flutter_test.dart';

import 'package:upshot/domain/session.dart';

ScoredArrow arrow(int value, {bool isX = false}) =>
    ScoredArrow(value: value, isX: isX);

/// A positioned arrow on [spot] — what tap-on-target and photo
/// scoring record.
ScoredArrow spotArrow(int value, int spot, {bool isX = false}) =>
    ScoredArrow(value: value, isX: isX, spot: spot, x: 0.1, y: 0.1);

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

  group('duplicate-spot rule', () {
    test('single-spot faces are untouched, whatever overlaps', () {
      final end = ShootingEnd(
        index: 0,
        arrows: [spotArrow(9, 0), spotArrow(9, 0), spotArrow(8, 0)],
      );
      expect(end.total, 26);
      expect(end.effectiveArrows[1].notation, '9');
    });

    test('20 cm field face: only the lowest of several arrows scores', () {
      final end = ShootingEnd(
        index: 0,
        sameFaceLowestOnly: true,
        arrows: [spotArrow(6, 0), spotArrow(4, 0), spotArrow(5, 0)],
      );
      expect(end.total, 4);
      expect(
        [for (final arrow in end.effectiveArrows) arrow.notation],
        ['M', '4', 'M'],
      );
    });

    test('20 cm field face: misses do not drag hits down', () {
      final end = ShootingEnd(
        index: 0,
        sameFaceLowestOnly: true,
        arrows: [spotArrow(6, 0), arrow(0), spotArrow(5, 0)],
      );
      expect(end.total, 5);
      expect(
        [for (final arrow in end.effectiveArrows) arrow.notation],
        ['M', 'M', '5'],
      );
    });

    test('20 cm field face: value-only arrows obey the rule too', () {
      // No positions: the face itself is the shared spot.
      final end = ShootingEnd(
        index: 0,
        sameFaceLowestOnly: true,
        arrows: [arrow(6), arrow(3), arrow(5)],
      );
      expect(end.total, 3);
      expect(
        [for (final arrow in end.effectiveArrows) arrow.notation],
        ['M', '3', 'M'],
      );
    });

    test('same-face mode does not leak onto other ends', () {
      final end = ShootingEnd(
        index: 0,
        sameFaceLowestOnly: false,
        arrows: [spotArrow(6, 0), spotArrow(5, 0)],
      );
      expect(end.total, 11);
    });

    test('two positioned arrows on one spot keep only the lower', () {
      final end = ShootingEnd(
        index: 0,
        spotCount: 3,
        arrows: [spotArrow(10, 0), spotArrow(9, 0), spotArrow(8, 1)],
      );
      expect(end.total, 17); // 9 + 8; the 10 on spot 0 scores M
      expect(end.effectiveArrows.first.notation, 'M');
      expect(end.countValue(10), 0);
      expect(end.countValue(0), 1);
    });

    test('an X paired with a plain 10 on one spot is the X that turns M', () {
      final end = ShootingEnd(
        index: 0,
        spotCount: 3,
        arrows: [spotArrow(10, 1, isX: true), spotArrow(10, 1)],
      );
      expect(end.total, 10);
      expect(end.xCount, 0);
      expect(end.effectiveArrows.first.isX, isFalse);
    });

    test('equal scores on one spot: the earliest keeps its value', () {
      final end = ShootingEnd(
        index: 0,
        spotCount: 3,
        arrows: [spotArrow(9, 2), spotArrow(9, 2), spotArrow(9, 1)],
      );
      expect(end.total, 18);
      expect(end.effectiveArrows[1].notation, 'M');
      expect(end.effectiveArrows[0].notation, '9');
    });

    test('three arrows on one spot: only the lowest counts', () {
      final end = ShootingEnd(
        index: 0,
        spotCount: 3,
        arrows: [spotArrow(10, 0), spotArrow(9, 0), spotArrow(7, 0)],
      );
      expect(end.total, 7);
      expect(end.countValue(0), 2);
    });

    // The training-end boundary: the rule presumes one arrow per
    // spot, so an end past the spot count (free practice stacking
    // on one spot) keeps every score. Three arrows — the spot
    // count — still compete; the fourth is the training signal.
    test('an end past the spot count keeps every score', () {
      final four = ShootingEnd(
        index: 0,
        spotCount: 3,
        arrows: [
          spotArrow(10, 0),
          spotArrow(9, 0),
          spotArrow(8, 1),
          spotArrow(9, 2),
        ],
      );
      expect(four.total, 36);
      expect(four.effectiveArrows[0].notation, '10');
      expect(four.countValue(0), 0);

      // The same end minus one arrow is a competition-shaped end
      // again: the two arrows sharing spot 0 compete as before.
      final three = ShootingEnd(
        index: 0,
        spotCount: 3,
        arrows: [spotArrow(10, 0), spotArrow(9, 0), spotArrow(8, 1)],
      );
      expect(three.total, 17);
      expect(three.effectiveArrows[0].notation, 'M');
    });

    test(
      'penalized arrows keep position, spot and provenance; raw stays raw',
      () {
        final end = ShootingEnd(
          index: 0,
          spotCount: 3,
          arrows: [
            const ScoredArrow(
              value: 10,
              isX: true,
              spot: 2,
              x: 0.3,
              y: -0.4,
              source: ArrowSource.recognized,
              engine: 'peak',
            ),
            spotArrow(8, 2),
          ],
        );
        final effective = end.effectiveArrows.first;
        expect(effective.value, 0);
        expect(effective.x, 0.3);
        expect(effective.y, -0.4);
        expect(effective.spot, 2);
        expect(effective.source, ArrowSource.recognized);
        expect(effective.engine, 'peak');
        expect(end.arrows.first.value, 10);
        expect(end.arrows.first.isX, isTrue);
      },
    );

    test('unpositioned arrows never trigger the rule', () {
      final end = ShootingEnd(
        index: 0,
        spotCount: 3,
        // Value-pad entry: no position, spot defaults to 0.
        arrows: const [ScoredArrow(value: 10), ScoredArrow(value: 9)],
      );
      expect(end.total, 19);
    });

    test('positioned plus value-pad arrows on the same spot: no penalty', () {
      final end = ShootingEnd(
        index: 0,
        spotCount: 3,
        arrows: const [
          ScoredArrow(value: 9),
          ScoredArrow(value: 10, spot: 0, x: 0.2, y: 0),
        ],
      );
      expect(end.total, 19);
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

    test('aggregates effective scores across multi-spot ends', () {
      final stats = SessionStats([
        ShootingEnd(
          index: 0,
          spotCount: 3,
          arrows: [spotArrow(10, 0), spotArrow(9, 0), spotArrow(8, 1)],
        ),
        ShootingEnd(
          index: 1,
          spotCount: 3,
          arrows: [spotArrow(10, 0), spotArrow(9, 1), spotArrow(9, 2)],
        ),
      ]);
      // End 1: 9 + 8 (the 10 shares spot 0). End 2: all spots differ.
      expect(stats.total, 45);
      expect(stats.distribution[0], 1);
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

  group('scorecard order (#39)', () {
    test('descending, X above a plain 10, equal values stable', () {
      // 9, 10, X, 7 → X, 10, 9, 7 (the issue's example).
      final sorted = scorecardOrder([
        arrow(9),
        arrow(10),
        arrow(10, isX: true),
        arrow(7),
      ]);
      expect([for (final a in sorted) a.notation], ['X', '10', '9', '7']);
    });

    test('equal values keep entry order and the record rides along', () {
      // Two 9s distinguished by position: the first-entered stays
      // first. Position, spot and provenance move with the sort.
      final sorted = scorecardOrder([
        const ScoredArrow(value: 9, x: 0.1, y: 0, spot: 2),
        const ScoredArrow(value: 9, x: 0.2, y: 0, spot: 1),
        const ScoredArrow(value: 10, x: 0.3, y: 0),
      ]);
      expect(sorted[0].value, 10);
      expect(sorted[1].x, 0.1); // entry order among the equal 9s
      expect(sorted[1].spot, 2);
      expect(sorted[2].x, 0.2);
      expect(sorted[2].spot, 1);
    });

    test('a penalized arrow keeps its recorded value in the order', () {
      // The duplicate-spot rule is applied at read time; the sort
      // sees raw values, so a to-be-penalized 10 ranks with the 10s
      // and renders as M wherever it lands.
      final sorted = scorecardOrder([arrow(9), arrow(10), arrow(7)]);
      expect([for (final a in sorted) a.value], [10, 9, 7]);
    });

    test('misses sort last; short lists pass through', () {
      expect(
        [
          for (final a in scorecardOrder([arrow(0), arrow(9)])) a.notation,
        ],
        ['9', 'M'],
      );
      final single = [arrow(9)];
      expect(scorecardOrder(single), same(single));
      expect(scorecardOrder(const []), isEmpty);
    });
  });
}
