import 'package:flutter_test/flutter_test.dart';

import 'package:upshot/domain/equipment.dart';
import 'package:upshot/domain/equipment_specs.dart';
import 'package:upshot/domain/rounds.dart';
import 'package:upshot/domain/scoring_session.dart';
import 'package:upshot/domain/session.dart';
import 'package:upshot/domain/stats.dart';
import 'package:upshot/domain/target_face.dart';

ScoringSession _sessionWithArrows(
  List<ScoredArrow> arrows, {
  DateTime? startedAt,
  EquipmentProfile? equipment,
  double distanceM = 18,
  TargetFace face = face40Triple,
}) {
  var session = ScoringSession.forFreePractice(
    FreePracticeSpec(distanceM: distanceM, face: face),
    id: 'test',
    equipment: equipment,
    startedAt: startedAt ?? DateTime(2026, 1, 1),
  );
  for (final arrow in arrows) {
    session = session.addArrow(arrow);
  }
  return session;
}

/// An engine proposal confirmed untouched (the clean hit).
ScoredArrow _recognized(String engine) => ScoredArrow(
  value: 9,
  x: 0.1,
  y: 0.1,
  source: ArrowSource.recognized,
  engine: engine,
);

/// An engine-attributed arrow that was not a clean hit.
ScoredArrow _corrected(String engine) => ScoredArrow(
  value: 9,
  x: 0.2,
  y: 0.2,
  source: ArrowSource.corrected,
  engine: engine,
);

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
      // Even count: the median averages the two middle radii.
      expect(stats.medianRadius, closeTo(0.5, 1e-9));
    });

    test('median radius is less dragged by a flyer than the mean', () {
      // Nine arrows in a tight cluster plus one flyer.
      final arrows = [
        for (final (dx, dy) in const [
          (0.00, 0.00),
          (0.01, 0.00),
          (-0.01, 0.00),
          (0.00, 0.01),
          (0.00, -0.01),
          (0.01, 0.01),
          (-0.01, -0.01),
          (0.01, -0.01),
          (-0.01, 0.01),
        ])
          ScoredArrow(value: 10, x: dx, y: dy),
        const ScoredArrow(value: 5, x: 0.60, y: 0.0),
      ];
      final stats = groupStats(arrows)!;
      expect(stats.arrowCount, 10);
      // Both middle radii come from the cluster, not the flyer.
      expect(stats.medianRadius, lessThan(0.09));
      expect(stats.meanRadius, greaterThan(stats.medianRadius));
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

  group('sessionGroupStats', () {
    test('single-spot faces keep the one whole-end group per slice', () {
      var session = ScoringSession.forFreePractice(
        FreePracticeSpec(distanceM: 18, face: face40Single),
        id: 'sg-0',
        startedAt: DateTime(2026, 1, 1),
      );
      for (final arrow in const [
        ScoredArrow(value: 10, x: 0.0, y: 0.0),
        ScoredArrow(value: 9, x: 0.3, y: 0.0),
        ScoredArrow(value: 9, x: 0.0, y: 0.3),
      ]) {
        session = session.addArrow(arrow);
      }
      session = session.declareEnd();
      // End 2: one positioned and two manual — too few positions
      // for end stats, but its positioned arrow still counts
      // overall.
      for (final arrow in const [
        ScoredArrow(value: 8),
        ScoredArrow(value: 8),
        ScoredArrow(value: 9, x: -0.3, y: -0.3),
      ]) {
        session = session.addArrow(arrow);
      }
      session = session.declareEnd();

      final group = sessionGroupStats(session);
      expect(group.perEnd, hasLength(2));
      expect(group.perEnd[0].single!.arrowCount, 3);
      expect(group.perEnd[1].single, isNull);
      expect(group.overallBySpot, hasLength(1));
      expect(group.overall!.arrowCount, 4);
    });

    test('multi-spot faces group per spot, per end and overall (#56)', () {
      var session = ScoringSession.forFreePractice(
        FreePracticeSpec(distanceM: 18, face: face40Triple),
        id: 'sg-1',
        startedAt: DateTime(2026, 1, 1),
      );
      // One arrow per spot, as a 3-spot end is actually shot. End 1:
      // spot 0 pair-like tight (0.0, 0.0) and (0.1, 0.0); spot 1 at
      // (0.2, 0.2); spot 2 unpositioned. End 2: spot 0 at (−0.1, 0).
      for (final arrow in const [
        ScoredArrow(value: 10, spot: 0, x: 0.0, y: 0.0),
        ScoredArrow(value: 10, spot: 1, x: 0.2, y: 0.2),
        ScoredArrow(value: 8, spot: 2),
      ]) {
        session = session.addArrow(arrow);
      }
      session = session.declareEnd();
      session = session.addArrow(
        const ScoredArrow(value: 9, spot: 0, x: -0.1, y: 0.0),
      );

      final group = sessionGroupStats(session);
      // Per end: three spots, groups only where a spot has two
      // positioned arrows — end 1 has none (one arrow per spot),
      // end 2 is partial and only counts overall.
      expect(group.perEnd, hasLength(1));
      expect(group.perEnd[0].bySpot, hasLength(3));
      expect(group.perEnd[0].single, isNull); // multi-spot: no single
      for (final spotGroup in group.perEnd[0].bySpot) {
        expect(spotGroup, isNull);
      }

      // Overall per spot: spot 0 has the two positioned arrows
      // (0,0) and (−0.1,0) — hand-computed: centroid (−0.05, 0),
      // radii 0.05 each, extreme spread 0.1. Spots 1 and 2 have
      // one and zero positioned arrows: no group.
      expect(group.overallBySpot, hasLength(3));
      final spot0 = group.overallBySpot[0]!;
      expect(spot0.arrowCount, 2);
      expect(spot0.centroidX, closeTo(-0.05, 1e-9));
      expect(spot0.centroidY, closeTo(0.0, 1e-9));
      expect(spot0.meanRadius, closeTo(0.05, 1e-9));
      expect(spot0.medianRadius, closeTo(0.05, 1e-9));
      expect(spot0.extremeSpread, closeTo(0.1, 1e-9));
      expect(group.overallBySpot[1], isNull);
      expect(group.overallBySpot[2], isNull);
      // The cross-spot convenience is absent on multi-spot faces —
      // that group would be face layout, not shooting.
      expect(group.overall, isNull);
    });

    test('practice arrows are excluded', () {
      var session = ScoringSession.forRound(
        wa18mRecurve,
        id: 'sg-2',
        practiceEnds: 1,
        practiceArrowsPerEnd: 3,
      );
      session = session.addArrow(const ScoredArrow(value: 10, x: 0.1, y: 0.1));
      session = session.addArrow(
        const ScoredArrow(value: 10, x: -0.1, y: -0.1),
      );
      session = session.beginScoring(faceChanged: false);
      for (final arrow in const [
        ScoredArrow(value: 9, x: 0.2, y: 0.0),
        ScoredArrow(value: 9, x: -0.2, y: 0.0),
        ScoredArrow(value: 8),
      ]) {
        session = session.addArrow(arrow);
      }

      final group = sessionGroupStats(session);
      expect(group.perEnd, hasLength(1));
      // The 18 m recurve face is a 3-spot: the group is spot 0's.
      expect(group.perEnd[0].bySpot[0]!.arrowCount, 2);
      expect(group.overallBySpot[0]!.arrowCount, 2);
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

    test('a multi-segment session contributes to each distance', () {
      const multi = RoundDefinition(
        id: 'multi',
        name: 'multi',
        segments: [
          RoundSegment(
            distanceM: 70,
            face: metricFace122,
            ends: 2,
            arrowsPerEnd: 3,
          ),
          RoundSegment(
            distanceM: 50,
            face: metricFace80,
            ends: 2,
            arrowsPerEnd: 2,
          ),
        ],
      );
      var session = ScoringSession.forRound(
        multi,
        id: 'multi-session',
        startedAt: DateTime(2026, 1, 1),
      );
      for (var i = 0; i < 6; i++) {
        session = session.addArrow(const ScoredArrow(value: 10));
      }
      for (var i = 0; i < 4; i++) {
        session = session.addArrow(const ScoredArrow(value: 8));
      }

      final trends = distanceTrends([session]);
      expect(trends.map((trend) => trend.distanceM), [50, 70]);
      expect(trends.first.points.single.arrowCount, 4);
      expect(trends.first.points.single.average, 8);
      expect(trends.last.points.single.arrowCount, 6);
      expect(trends.last.points.single.average, 10);
    });

    test('sessions without scoring arrows are skipped', () {
      final empty = ScoringSession.forFreePractice(
        FreePracticeSpec(distanceM: 18, face: face40Triple),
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

    test('averages are arrow-weighted across sessions', () {
      const bow = EquipmentProfile(
        id: 'r',
        name: 'Recurve',
        type: EquipmentType.recurve,
      );
      final sessions = [
        _sessionWithArrows([
          const ScoredArrow(value: 10),
          const ScoredArrow(value: 10),
          const ScoredArrow(value: 10),
        ], equipment: bow),
        _sessionWithArrows([const ScoredArrow(value: 6)], equipment: bow),
      ];

      // (30 + 6) / 4 arrows = 9 — not the unweighted (10 + 6) / 2.
      expect(equipmentComparison(sessions).single.average, 9);
    });

    test('setups of one profile compare separately', () {
      const light = EquipmentProfile(
        id: 'r',
        name: 'Recurve',
        type: EquipmentType.recurve,
        specs: EquipmentSpecs(bow: BowSpecs(drawWeightLb: 34)),
      );
      const heavy = EquipmentProfile(
        id: 'r',
        name: 'Recurve',
        type: EquipmentType.recurve,
        specs: EquipmentSpecs(bow: BowSpecs(drawWeightLb: 40)),
      );
      final sessions = [
        _sessionWithArrows([const ScoredArrow(value: 8)], equipment: light),
        _sessionWithArrows([const ScoredArrow(value: 10)], equipment: heavy),
        // Same setup again: aggregates with the first heavy session.
        _sessionWithArrows([const ScoredArrow(value: 10)], equipment: heavy),
      ];

      final usage = equipmentComparison(sessions);
      // Two configurations of one bow: two rows, same profile id.
      expect(usage.length, 2);
      expect(usage.first.profileId, usage.last.profileId);
      expect(usage.first.specs!.bow.drawWeightLb, 40);
      expect(usage.last.specs!.bow.drawWeightLb, 34);
      expect(usage.first.sessionCount, 2);
      expect(usage.first.average, 10);
      expect(usage.last.average, 8);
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

  group('engineAccuracy', () {
    test('counts kept and corrected per engine and face size', () {
      final sessions = [
        _sessionWithArrows([
          _recognized('peak'),
          _recognized('peak'),
          _corrected('peak'),
          // Manual arrows never enter the counts.
          const ScoredArrow(value: 7),
        ]),
        _sessionWithArrows(
          [_recognized('dartCv'), _corrected('dartCv')],
          face: metricFace122,
          distanceM: 70,
        ),
      ];

      final rows = engineAccuracy(sessions);

      expect(rows, hasLength(2));
      final peak = rows.singleWhere((row) => row.engine == 'peak');
      expect(peak.diameterCm, 20); // 5-ring spot diameter (#16)
      expect(peak.recognized, 2);
      expect(peak.corrected, 1);
      expect(peak.arrowCount, 3);
      expect(peak.keptRate, closeTo(2 / 3, 1e-9));
      final dart = rows.singleWhere((row) => row.engine == 'dartCv');
      expect(dart.diameterCm, 122);
      expect(dart.keptRate, 0.5);
    });

    test('manual-only sessions contribute nothing', () {
      final sessions = [
        _sessionWithArrows(const [ScoredArrow(value: 9)]),
        _sessionWithArrows(const [ScoredArrow(value: 10, isX: true)]),
      ];
      expect(engineAccuracy(sessions), isEmpty);
    });

    test('counts practice arrows — the rate measures the recognizer', () {
      // A round session still in its practice phase: no scoring
      // arrows exist, but the recognizer already ran on practice
      // photos. Dropping those would undercount the engine.
      var session = ScoringSession.forRound(
        wa18mRecurve,
        id: 'practice-photos',
        practiceEnds: 1,
        startedAt: DateTime(2026, 1, 1),
      );
      session = session.addArrow(_recognized('peak'));
      session = session.addArrow(_corrected('peak'));

      final rows = engineAccuracy([session]);

      expect(rows, hasLength(1));
      expect(rows.single.engine, 'peak');
      expect(rows.single.recognized, 1);
      expect(rows.single.corrected, 1);
      expect(rows.single.keptRate, 0.5);
    });

    test('sorts most-used engine first, face sizes ascending within', () {
      final sessions = [
        _sessionWithArrows([_corrected('dartCv'), _corrected('dartCv')]),
        _sessionWithArrows([
          _recognized('peak'),
          _recognized('peak'),
          _corrected('peak'),
        ], face: metricFace122),
        _sessionWithArrows([
          _recognized('peak'),
          _recognized('peak'),
          _corrected('peak'),
        ]),
      ];

      final rows = engineAccuracy(sessions);

      // Peak's buckets (3 arrows each) outrank Dart's 2; within
      // Peak the equal counts tie-break to face size ascending.
      expect(
        [for (final row in rows) (row.engine, row.diameterCm)],
        [('peak', 20.0), ('peak', 122.0), ('dartCv', 20.0)],
      );
    });

    test('an engine with no arrows has a kept rate of zero, not NaN', () {
      const empty = EngineAccuracy(engine: 'openCv', diameterCm: 20);
      expect(empty.keptRate, 0);
      expect(empty.keptRate.isNaN, isFalse);
    });
  });
  group('faceAggregates', () {
    test('groups by face and distance, most recently shot first', () {
      final sessions = [
        _sessionWithArrows(
          [const ScoredArrow(value: 9, x: 0.1, y: 0)],
          startedAt: DateTime(2026, 1, 1),
          distanceM: 18,
        ),
        _sessionWithArrows(
          [const ScoredArrow(value: 9, x: 0.2, y: 0)],
          startedAt: DateTime(2026, 3, 1),
          distanceM: 18,
        ),
        _sessionWithArrows(
          [const ScoredArrow(value: 9, x: 0, y: 0.1)],
          startedAt: DateTime(2026, 2, 1),
          distanceM: 25,
        ),
      ];

      final aggregates = faceAggregates(sessions);
      expect(aggregates.length, 2);
      // The 18 m group was shot most recently (March) — first card.
      expect(aggregates.first.distanceM, 18);
      expect(aggregates.first.sessions.length, 2);
      // Chronological within the group.
      expect(aggregates.first.firstDate, DateTime(2026, 1, 1));
      // The per-spot arrows accumulate across the group.
      expect(aggregates.first.arrowsBySpot[0], hasLength(2));
      expect(aggregates.first.positionedCount, 2);
      expect(aggregates.last.distanceM, 25);
    });

    test('different faces never merge — the scales differ', () {
      final sessions = [
        _sessionWithArrows([
          const ScoredArrow(value: 9, x: 0.1, y: 0),
        ], face: face40Single),
        _sessionWithArrows([
          const ScoredArrow(value: 9, x: 0.1, y: 0),
        ], face: face40Triple),
      ];
      expect(faceAggregates(sessions), hasLength(2));
    });

    test('grouping by face merges every distance of that face', () {
      final sessions = [
        _sessionWithArrows([
          const ScoredArrow(value: 9, x: 0.1, y: 0),
        ], distanceM: 18),
        _sessionWithArrows([
          const ScoredArrow(value: 9, x: 0.2, y: 0),
        ], distanceM: 25),
      ];
      final aggregates = faceAggregates(
        sessions,
        grouping: FaceAggregateGrouping.face,
      );
      expect(aggregates, hasLength(1));
      expect(aggregates.single.distanceM, isNull);
      expect(aggregates.single.positionedCount, 2);
    });

    test('equipment always splits the grouping — machine, not shooter', () {
      final recurve = EquipmentProfile(
        id: 'r',
        name: 'Recurve',
        type: EquipmentType.recurve,
      );
      final longbow = EquipmentProfile(
        id: 'l',
        name: 'Longbow',
        type: EquipmentType.longbow,
      );
      final sessions = [
        _sessionWithArrows([
          const ScoredArrow(value: 9, x: 0.1, y: 0),
        ], equipment: recurve),
        _sessionWithArrows([
          const ScoredArrow(value: 9, x: 0.2, y: 0),
        ], equipment: longbow),
        // Untagged is its own group, not a merger of the two.
        _sessionWithArrows([const ScoredArrow(value: 9, x: 0, y: 0)]),
      ];

      final aggregates = faceAggregates(sessions);
      expect(aggregates, hasLength(3));
      expect(aggregates.map((a) => a.equipment?.name).toSet(), {
        'Recurve',
        'Longbow',
        null,
      });

      // The split holds under the by-face grouping too.
      expect(
        faceAggregates(sessions, grouping: FaceAggregateGrouping.face),
        hasLength(3),
      );
    });

    test('one profile re-tuned is a different setup (the sibling rule)', () {
      const base = EquipmentProfile(
        id: 'r',
        name: 'Recurve',
        type: EquipmentType.recurve,
      );
      const retuned = EquipmentProfile(
        id: 'r',
        name: 'Recurve',
        type: EquipmentType.recurve,
        specs: EquipmentSpecs(bow: BowSpecs(drawWeightLb: 42)),
      );
      final sessions = [
        _sessionWithArrows([
          const ScoredArrow(value: 9, x: 0.1, y: 0),
        ], equipment: base),
        _sessionWithArrows([
          const ScoredArrow(value: 9, x: 0.2, y: 0),
        ], equipment: retuned),
      ];
      expect(faceAggregates(sessions), hasLength(2));
    });

    test('the drift halves split at the median arrow (#78 phase 3)', () {
      // Arrows are the weight, not sessions: 60 positioned arrows
      // across three sessions split 30/30 regardless of session
      // boundaries — a session may straddle.
      final sessions = [
        _sessionWithArrows([
          for (var i = 0; i < 10; i++)
            ScoredArrow(value: 9, x: 0.1 * i / 10, y: 0),
        ], startedAt: DateTime(2026, 1, 1)),
        _sessionWithArrows([
          for (var i = 0; i < 40; i++)
            ScoredArrow(value: 9, x: 0.1, y: 0.1 * i / 40),
        ], startedAt: DateTime(2026, 2, 1)),
        _sessionWithArrows([
          for (var i = 0; i < 10; i++) ScoredArrow(value: 9, x: -0.1, y: -0.1),
        ], startedAt: DateTime(2026, 3, 1)),
      ];
      final aggregate = faceAggregates(sessions).single;
      final halves = aggregate.arrowHalves!;

      // 60 arrows → 30/30, chronologically: the January ten and the
      // first twenty of February early; the rest late.
      expect(halves.early.fold(0, (sum, spot) => sum + spot.length), 30);
      expect(halves.late.fold(0, (sum, spot) => sum + spot.length), 30);
      // The split preserves entry order within the flat arrow list:
      // every early arrow's y sits in February's low range or
      // January's line; late contains March's -0.1 cluster.
      expect(halves.late[0].last.y, -0.1);

      // Odd counts floor the boundary: 7 arrows across two
      // sessions → 3 early, 4 late.
      final odd = faceAggregates([
        _sessionWithArrows([
          for (var i = 0; i < 3; i++) ScoredArrow(value: 9, x: 0.05 * i, y: 0),
        ], startedAt: DateTime(2026, 1, 1)),
        _sessionWithArrows([
          for (var i = 0; i < 4; i++) ScoredArrow(value: 9, x: 0.05 * i, y: 0),
        ], startedAt: DateTime(2026, 2, 1)),
      ]).single;
      expect(odd.arrowHalves!.early[0], hasLength(3));
      expect(odd.arrowHalves!.late[0], hasLength(4));
    });

    test('nothing to split leaves the halves null', () {
      // One positioned arrow — an empty half is not a reading.
      final single = faceAggregates([
        _sessionWithArrows([const ScoredArrow(value: 9, x: 0.1, y: 0)]),
      ]).single;
      expect(single.arrowHalves, isNull);

      // A lone session, however many arrows: the drift reading is
      // cross-session — its own first arrows against its last is
      // not a season's drift.
      final lone = faceAggregates([
        _sessionWithArrows([
          for (var i = 0; i < 30; i++)
            ScoredArrow(value: 9, x: 0.05 * (i % 5), y: 0.02 * i),
        ]),
      ]).single;
      expect(lone.arrowHalves, isNull);

      // None at all.
      final none = faceAggregates([
        _sessionWithArrows([const ScoredArrow(value: 9)]),
        _sessionWithArrows([const ScoredArrow(value: 9)]),
      ]);
      expect(none, isEmpty);
    });

    test('sessions without positioned arrows are filtered', () {
      final sessions = _sessionWithArrows([
        const ScoredArrow(value: 9),
        const ScoredArrow(value: 10),
      ]);
      expect(faceAggregates([sessions]), isEmpty);
    });
  });
}
