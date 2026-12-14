import 'package:flutter_test/flutter_test.dart';

import 'package:archery_scorer/domain/holes.dart';
import 'package:archery_scorer/domain/session.dart';

void main() {
  group('knownHoles', () {
    test('accumulates positioned arrows across ends on the same face', () {
      final holes = knownHoles([
        ShootingEnd(
          index: 0,
          arrows: [
            const ScoredArrow(value: 10, isX: true, x: 0.1, y: 0),
            const ScoredArrow(value: 9, x: -0.2, y: 0.3),
          ],
        ),
        ShootingEnd(
          index: 1,
          arrows: [const ScoredArrow(value: 8, x: 0.4, y: -0.1)],
        ),
      ]);
      expect(holes.length, 3);
      expect(holes.first.value, 10);
      expect(holes.first.isX, isTrue);
      expect(holes.last.x, 0.4);
    });

    test('fresh face resets tracking', () {
      final holes = knownHoles([
        ShootingEnd(
          index: 0,
          arrows: [const ScoredArrow(value: 10, x: 0.1, y: 0)],
        ),
        ShootingEnd(
          index: 1,
          arrows: [const ScoredArrow(value: 9, x: 0.2, y: 0)],
        ),
        ShootingEnd(
          index: 2,
          isNewFace: true,
          arrows: [const ScoredArrow(value: 7, x: 0.3, y: 0)],
        ),
      ]);
      expect(holes.length, 1);
      expect(holes.single.value, 7);
    });

    test('value-picker arrows without positions are not tracked', () {
      final holes = knownHoles([
        ShootingEnd(
          index: 0,
          arrows: [
            const ScoredArrow(value: 10),
            const ScoredArrow(value: 9, x: 0.2, y: 0),
          ],
        ),
      ]);
      expect(holes.length, 1);
      expect(holes.single.value, 9);
    });

    test('holes remember which spot they are on', () {
      final holes = knownHoles([
        ShootingEnd(
          index: 0,
          arrows: [
            const ScoredArrow(value: 10, spot: 0, x: 0.1, y: 0),
            const ScoredArrow(value: 9, spot: 2, x: 0.1, y: 0),
          ],
        ),
      ]);
      expect(holes.map((hole) => hole.spot), [0, 2]);
    });

    test('empty session has no holes', () {
      expect(knownHoles(const []), isEmpty);
    });
  });

  group('ScoredArrow.spot', () {
    test('defaults to spot 0', () {
      expect(const ScoredArrow(value: 9, x: 0.1, y: 0).spot, 0);
    });
  });
}
