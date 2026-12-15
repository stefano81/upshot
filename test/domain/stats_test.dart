import 'package:flutter_test/flutter_test.dart';

import 'package:archery_scorer/domain/equipment.dart';
import 'package:archery_scorer/domain/rounds.dart';
import 'package:archery_scorer/domain/scoring_session.dart';
import 'package:archery_scorer/domain/session.dart';
import 'package:archery_scorer/domain/stats.dart';

ScoringSession _sessionWithArrows(
  List<ScoredArrow> arrows, {
  DateTime? startedAt,
  EquipmentProfile? equipment,
  double distanceM = 18,
}) {
  var session = ScoringSession.forFreePractice(
    FreePracticeSpec(distanceM: distanceM, face: face40Triple, arrowsPerEnd: 3),
    id: 'test',
    equipment: equipment,
    startedAt: startedAt ?? DateTime(2026, 1, 1),
  );
  for (final arrow in arrows) {
    session = session.addArrow(arrow);
  }
  return session;
}

void main() {
  group('groupStats', () {
    test('centroid, mean radius and extreme spread of a triangle', () {
      final stats = groupStats(const [
        ScoredArrow(value: 10, x: 0.0, y: 0.0),
        ScoredArrow(value: 10, x: 0.3, y: 0.0),
        ScoredArrow(value: 10, x: 0.15, y: 0.4),
      ])!;
      expect(stats.arrowCount, 3);
      expect(stats.centroidX, closeTo(0.15, 1e-9));
      expect(stats.centroidY, closeTo(0.4 / 3, 1e-9));
      // Extreme spread is the longest side: sqrt(0.15² + 0.4²).
      expect(stats.extremeSpread, closeTo(0.4272, 0.001));
      // Mean radius: each corner's distance to the centroid.
      expect(stats.meanRadius, greaterThan(0));
      expect(stats.meanRadius, lessThan(stats.extremeSpread));
    });

    test('two arrows at unit distance', () {
      final stats = groupStats(const [
        ScoredArrow(value: 9, x: 0.0, y: 0.0),
        ScoredArrow(value: 9, x: 0.6, y: 0.8),
      ])!;
      expect(stats.extremeSpread, closeTo(1.0, 1e-9));
      expect(stats.centroidX, closeTo(0.3, 1e-9));
      expect(stats.centroidY, closeTo(0.4, 1e-9));
      expect(stats.meanRadius, closeTo(0.5, 1e-9));
    });

    test('positionless arrows are ignored; under two is null', () {
      expect(
        groupStats(const [
          ScoredArrow(value: 9, x: 0.1, y: 0.1),
          ScoredArrow(value: 9),
        ]),
        isNull,
      );
      expect(
        groupStats(const [ScoredArrow(value: 9), ScoredArrow(value: 8)]),
        isNull,
      );
    });
  });

  group('distanceTrends', () {
    test('groups by distance, chronological, weighted overall average', () {
      final sessions = [
        _sessionWithArrows(
          [const ScoredArrow(value: 9), const ScoredArrow(value: 9)],
          startedAt: DateTime(2026, 1, 2),
          distanceM: 18,
        ),
        _sessionWithArrows(
          [const ScoredArrow(value: 10), const ScoredArrow(value: 8)],
          startedAt: DateTime(2026, 1, 1),
          distanceM: 18,
        ),
        _sessionWithArrows(
          [const ScoredArrow(value: 7)],
          startedAt: DateTime(2026, 1, 1),
          distanceM: 30,
        ),
      ];

      final trends = distanceTrends(sessions);
      expect(trends.length, 2);
      expect(trends.first.distanceM, 18); // sorted by distance
      // Chronological within the distance.
      expect(trends.first.points.first.average, 9);
      expect(trends.first.points.last.average, 9); // 10+8 / 2
      expect(trends.first.overallAverage, 9);
      expect(trends.last.distanceM, 30);
      expect(trends.last.points.single.average, 7);
    });

    test('sessions without scoring arrows are skipped', () {
      final empty = ScoringSession.forFreePractice(
        FreePracticeSpec(distanceM: 18, face: face40Triple, arrowsPerEnd: 3),
        id: 'e',
        startedAt: DateTime(2026, 1, 1),
      );
      expect(distanceTrends([empty]), isEmpty);
    });
  });

  group('equipmentComparison', () {
    test('aggregates per profile, skips untagged and empty sessions', () {
      const recurve = EquipmentProfile(
        id: 'r',
        name: 'Recurve',
        type: EquipmentType.recurve,
      );
      const compound = EquipmentProfile(
        id: 'c',
        name: 'Compound',
        type: EquipmentType.compound,
      );
      final sessions = [
        _sessionWithArrows([
          const ScoredArrow(value: 10),
          const ScoredArrow(value: 8),
        ], equipment: recurve),
        _sessionWithArrows([const ScoredArrow(value: 9)], equipment: recurve),
        _sessionWithArrows([
          const ScoredArrow(value: 10),
          const ScoredArrow(value: 10),
        ], equipment: compound),
        _sessionWithArrows([const ScoredArrow(value: 10)]), // no equipment
      ];

      final usage = equipmentComparison(sessions);
      expect(usage.length, 2);
      // Sorted by arrow count: recurve (3) before compound (2).
      expect(usage.first.name, 'Recurve');
      expect(usage.first.sessionCount, 2);
      expect(usage.first.arrowCount, 3);
      // Mean of session averages: (9 + 9) / 2.
      expect(usage.first.average, 9);
      expect(usage.last.name, 'Compound');
      expect(usage.last.average, 10);
    });
  });

  group('SessionStats.distribution', () {
    test('counts values, X as ten, omits zeros', () {
      final stats = SessionStats([
        ShootingEnd(
          index: 0,
          arrows: [
            const ScoredArrow(value: 10, isX: true),
            const ScoredArrow(value: 10),
            const ScoredArrow(value: 9),
          ],
        ),
        ShootingEnd(index: 1, arrows: [const ScoredArrow(value: 0)]),
      ]);
      expect(stats.distribution, {10: 2, 9: 1, 0: 1});
    });
  });
}
