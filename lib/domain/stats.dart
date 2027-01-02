/// Grouping and trend statistics: what the position data is for.
library;

import 'dart:math' as math;

import 'equipment.dart';
import 'equipment_specs.dart';
import 'scoring_session.dart';
import 'session.dart';
import 'target_face.dart';

/// Grouping statistics for a set of positioned arrows, in
/// face-normalized units — multiply by the face radius to get
/// centimeters on the face.
class GroupStats {
  const GroupStats({
    required this.arrowCount,
    required this.centroidX,
    required this.centroidY,
    required this.meanRadius,
    required this.medianRadius,
    required this.extremeSpread,
  });

  final int arrowCount;

  /// Group center, face-normalized.
  final double centroidX;
  final double centroidY;

  /// Average distance of the arrows from their centroid: how *tight*
  /// the group is, independent of where it sits on the face.
  final double meanRadius;

  /// Median distance from the centroid: like [meanRadius], but one
  /// flyer cannot drag it — the honest "typical" arrow.
  final double medianRadius;

  /// Largest distance between any two arrows — "extreme spread",
  /// what archers measure with a ruler on the paper.
  final double extremeSpread;
}

/// Grouping stats for the positioned arrows in [arrows]; null when
/// fewer than two arrows have positions (a single arrow has no
/// spread).
GroupStats? groupStats(List<ScoredArrow> arrows) {
  final positioned = [
    for (final arrow in arrows)
      if (arrow.hasPosition) arrow,
  ];
  if (positioned.length < 2) return null;

  var sumX = 0.0;
  var sumY = 0.0;
  for (final arrow in positioned) {
    sumX += arrow.x!;
    sumY += arrow.y!;
  }
  final centroidX = sumX / positioned.length;
  final centroidY = sumY / positioned.length;

  final radii = [
    for (final arrow in positioned)
      _distance(arrow.x!, arrow.y!, centroidX, centroidY),
  ]..sort();
  final mid = radii.length ~/ 2;
  final medianRadius = radii.length.isOdd
      ? radii[mid]
      : (radii[mid - 1] + radii[mid]) / 2;

  var extremeSpread = 0.0;
  for (var i = 0; i < positioned.length; i++) {
    for (var j = i + 1; j < positioned.length; j++) {
      extremeSpread = math.max(
        extremeSpread,
        _distance(
          positioned[i].x!,
          positioned[i].y!,
          positioned[j].x!,
          positioned[j].y!,
        ),
      );
    }
  }

  return GroupStats(
    arrowCount: positioned.length,
    centroidX: centroidX,
    centroidY: centroidY,
    meanRadius: radii.fold(0.0, (sum, radius) => sum + radius) / radii.length,
    medianRadius: medianRadius,
    extremeSpread: extremeSpread,
  );
}

/// One end's grouping, split by spot (#56): on a multi-spot face
/// arrows are deliberately distributed across spots, so the
/// cross-spot spread measures the face layout, not the shooting —
/// each spot's arrows form their own group. One entry per spot in
/// face order, null where that spot has fewer than two positioned
/// arrows in this end. A single-spot face yields exactly one entry,
/// the familiar whole-end group.
class EndGroupStats {
  const EndGroupStats({required this.bySpot});

  final List<GroupStats?> bySpot;

  /// The one group on a single-spot face; null on multi-spot faces,
  /// where the groups are per spot and callers pick [bySpot].
  GroupStats? get single => bySpot.length == 1 ? bySpot.first : null;
}

/// One session's grouping, sliced per spot (#56): per scoring end
/// and across every positioned scoring arrow. On single-spot faces
/// each slice's [EndGroupStats.single] / [overall] is the familiar
/// one-group answer.
class SessionGroupStats {
  const SessionGroupStats({required this.perEnd, required this.overallBySpot});

  /// One entry per scoring end, in shooting order.
  final List<EndGroupStats> perEnd;

  /// Across all positioned scoring arrows, one entry per spot in
  /// face order.
  final List<GroupStats?> overallBySpot;

  /// The whole-session group on a single-spot face; null on
  /// multi-spot faces.
  GroupStats? get overall =>
      overallBySpot.length == 1 ? overallBySpot.first : null;
}

/// Grouping stats for [session]'s scoring ends and its scoring
/// arrows as a whole, per spot. Practice arrows are excluded (they
/// are not part of the scored record).
SessionGroupStats sessionGroupStats(ScoringSession session) {
  List<GroupStats?> bySpot(List<ScoredArrow> arrows, int spotCount) => [
    for (var spot = 0; spot < spotCount; spot++)
      groupStats([
        for (final arrow in arrows)
          if (arrow.spot == spot) arrow,
      ]),
  ];
  return SessionGroupStats(
    perEnd: [
      // The spot split is face layout, not rule state: it reads
      // the face the end was shot on (#207 made ShootingEnd's
      // spot count purely the duplicate-spot rule's carrier).
      for (final end in session.completedEnds)
        EndGroupStats(
          bySpot: bySpot(end.arrows, session.faceForEnd(end.index).spotCount),
        ),
    ],
    overallBySpot: bySpot(session.arrows, session.maxSpotCount),
  );
}

double _distance(double x1, double y1, double x2, double y2) =>
    math.sqrt((x1 - x2) * (x1 - x2) + (y1 - y2) * (y1 - y2));

/// One session's scoring average, placed in time.
class TrendPoint {
  const TrendPoint({
    required this.date,
    required this.average,
    required this.arrowCount,
  });

  final DateTime date;
  final double average;
  final int arrowCount;
}

/// Average points per arrow over time at one shooting distance.
class DistanceTrend {
  const DistanceTrend({required this.distanceM, required this.points});

  final double distanceM;

  /// Chronological.
  final List<TrendPoint> points;

  /// Weighted by arrows per session.
  double get overallAverage => points.isEmpty
      ? 0
      : points.fold(0.0, (sum, p) => sum + p.average * p.arrowCount) /
            points.fold(0, (sum, p) => sum + p.arrowCount);
}

/// Groups scoring sessions by shooting distance into chronological
/// per-session average trends. Sessions without scoring arrows are
/// skipped.
List<DistanceTrend> distanceTrends(List<ScoringSession> sessions) {
  final byDistance = <double, List<(ScoringSession, SessionStats)>>{};
  for (final session in sessions) {
    for (var segment = 0; segment < session.segmentCount; segment++) {
      final stats = session.statsForSegment(segment);
      if (stats.arrowCount == 0) continue;
      final distance = session.round == null
          ? session.freeSpec!.distanceM
          : session.round!.segments[segment].distanceM;
      byDistance.putIfAbsent(distance, () => []).add((session, stats));
    }
  }
  final trends = [
    for (final entry in byDistance.entries)
      DistanceTrend(
        distanceM: entry.key,
        points: [
          for (final item
              in (entry.value
                ..sort((a, b) => a.$1.startedAt.compareTo(b.$1.startedAt))))
            TrendPoint(
              date: item.$1.startedAt,
              average: item.$2.average,
              arrowCount: item.$2.arrowCount,
            ),
        ],
      ),
  ]..sort((a, b) => a.distanceM.compareTo(b.distanceM));
  return trends;
}

/// Recognition outcome counts for one engine on one face size:
/// how many of its proposals were confirmed untouched versus
/// corrected, and the kept rate between them (#20). The
/// arrow-level accuracy signal for choosing an engine — the
/// run-record sidecars carry the finer-grained per-candidate
/// view; this one needs no opt-in.
class EngineAccuracy {
  const EngineAccuracy({
    required this.engine,
    required this.diameterCm,
    this.recognized = 0,
    this.corrected = 0,
  });

  /// `RecognitionEngineId.name` — the engine behind these arrows.
  final String engine;

  /// Diameter of the face these arrows were recognized on, cm:
  /// the recognition scale (a hole spans far fewer pixels on a
  /// 122 cm face than a 40 cm one).
  final double diameterCm;

  /// Engine proposals confirmed by tapping them, untouched.
  final int recognized;

  /// Engine-attributed arrows that were not clean hits: promoted
  /// known-hole matches and hand-positioned taps after a
  /// recognition run — deliberately the engine's misses (see
  /// `_handleScoringTap` in the photo scoring view).
  final int corrected;

  /// Engine-attributed arrows: [recognized] + [corrected].
  int get arrowCount => recognized + corrected;

  /// [recognized] / [arrowCount]. 0 when there are no arrows —
  /// an engine with none renders as empty, never NaN.
  double get keptRate => arrowCount == 0 ? 0 : recognized / arrowCount;
}

/// Per-engine recognition accuracy across [sessions]: one
/// [EngineAccuracy] per engine × face size with engine-attributed
/// arrows. Manual arrows never enter the counts (no engine ran),
/// so manual-only sessions contribute nothing. Practice arrows
/// *do* count — unlike the score-shaped stats, this measures the
/// recognizer, not the archer, and a practice photo is a full
/// recognition run. Rows sort by arrow count (most-used engine
/// first), face sizes ascending within an engine.
List<EngineAccuracy> engineAccuracy(List<ScoringSession> sessions) {
  // (engine id, face diameter) → [recognized, corrected]. Record
  // keys give the pair structural equality for free.
  final counts = <(String, double), List<int>>{};
  for (final session in sessions) {
    void tally(ScoredArrow arrow, double diameter) {
      final engine = arrow.engine;
      if (engine == null) return;
      final count = counts.putIfAbsent((engine, diameter), () => [0, 0]);
      switch (arrow.source) {
        case ArrowSource.recognized:
          count[0]++;
        case ArrowSource.corrected:
          count[1]++;
        case ArrowSource.manual:
          break; // engine ids ride only on recognized/corrected
      }
    }

    for (var segment = 0; segment < session.segmentCount; segment++) {
      final diameter = session.round == null
          ? session.freeSpec!.face.diameterCm
          : session.round!.segments[segment].face.diameterCm;
      for (final arrow in session.arrowsForSegment(segment)) {
        tally(arrow, diameter);
      }
    }
    for (final arrow in session.practiceArrows) {
      tally(arrow, session.practiceFace.diameterCm);
    }
  }
  return [
    for (final entry in counts.entries)
      EngineAccuracy(
        engine: entry.key.$1,
        diameterCm: entry.key.$2,
        recognized: entry.value[0],
        corrected: entry.value[1],
      ),
  ]..sort((a, b) {
    final byArrows = b.arrowCount.compareTo(a.arrowCount);
    if (byArrows != 0) return byArrows;
    final byEngine = a.engine.compareTo(b.engine);
    if (byEngine != 0) return byEngine;
    return a.diameterCm.compareTo(b.diameterCm);
  });
}

/// Aggregate scoring average for one equipment profile.
class EquipmentUsage {
  const EquipmentUsage({
    required this.profileId,
    required this.name,
    required this.average,
    required this.arrowCount,
    required this.sessionCount,
    this.specs,
  });

  /// The profile's identity — setups of one profile compare as
  /// siblings, not as the same row.
  final String profileId;

  final String name;
  final double average;
  final int arrowCount;
  final int sessionCount;

  /// The setup these sessions were shot with (the profile's specs
  /// at tagging time).
  final EquipmentSpecs? specs;
}

/// Compares scoring averages across equipment *setups*. Sessions
/// are grouped by profile identity plus its specs at tagging
/// time, so re-tuning one bow mid-history splits into its own
/// row — the score-shift-vs-setup-change correlation the profiles
/// exist for. Sessions without equipment are skipped.
List<EquipmentUsage> equipmentComparison(List<ScoringSession> sessions) {
  final bySetup = <String, List<ScoringSession>>{};
  final profiles = <String, EquipmentProfile>{};
  for (final session in sessions) {
    if (session.stats.arrowCount == 0) continue;
    final profile = session.equipment;
    if (profile == null) continue;
    final key = '${profile.id}:${encodeEquipmentSpecs(profile.specs) ?? '-'}';
    bySetup.putIfAbsent(key, () => []).add(session);
    profiles[key] = profile;
  }
  return [
    for (final entry in bySetup.entries)
      EquipmentUsage(
        profileId: profiles[entry.key]!.id,
        name: profiles[entry.key]!.name,
        // Arrow-weighted, matching the distance trends on the same
        // screen: a 3-arrow practice must not pull on a 60-arrow
        // round's average as if it were its equal.
        average:
            entry.value.fold<double>(
              0,
              (sum, s) => sum + s.stats.average * s.stats.arrowCount,
            ) /
            entry.value.fold(0, (sum, s) => sum + s.stats.arrowCount),
        arrowCount: entry.value.fold(0, (sum, s) => sum + s.stats.arrowCount),
        sessionCount: entry.value.length,
        specs: profiles[entry.key]!.specs,
      ),
  ]..sort((a, b) => b.arrowCount.compareTo(a.arrowCount));
}

/// How the impact-pattern cards group sessions (#78 phase 2): by
/// face and distance — the same-sight-mark reading, the default —
/// or by face alone, every distance that face was shot at (the
/// face-level reading; both are honest within one face, whose
/// spot-local coordinates share scale — only cross-face is not).
///
/// Equipment always splits the grouping on top of either mode:
/// mixing a compound's impacts with a longbow's is never a reading
/// — the distributions differ by machine, not by shooter. The
/// split uses the equipment comparison's sibling rule: one profile
/// re-tuned (different specs) is a different setup, because that
/// is exactly the tuning comparison the bias reading exists for.
enum FaceAggregateGrouping { faceAndDistance, face }

/// One impact-pattern aggregate (#78 phase 2): the sessions that
/// shot [face] at [distanceM] — null when grouping by face alone —
/// the cross-session unit the persistent-bias reading needs. A
/// single session is noise; months of the same sight mark are not.
class FaceAggregate {
  const FaceAggregate({
    required this.face,
    this.distanceM,
    this.equipment,
    required this.sessions,
  });

  final TargetFace face;

  /// The distance the sessions were shot at; null when [sessions]
  /// spans every distance this face was used at.
  final double? distanceM;

  /// The setup the sessions were tagged with; null when untagged.
  /// Part of the grouping key, not a display filter.
  final EquipmentProfile? equipment;

  /// Chronological, oldest first.
  final List<ScoringSession> sessions;

  /// The aggregate's positioned scoring arrows, per spot in face
  /// order — what the density view and the grouping stats consume.
  List<List<ScoredArrow>> get arrowsBySpot {
    final spots = List.generate(face.spotCount, (_) => <ScoredArrow>[]);
    for (final session in sessions) {
      for (final arrow in session.arrows) {
        if (!arrow.hasPosition) continue;
        if (arrow.spot >= 0 && arrow.spot < spots.length) {
          spots[arrow.spot].add(arrow);
        }
      }
    }
    return spots;
  }

  /// Positioned arrows across every spot.
  int get positionedCount =>
      arrowsBySpot.fold(0, (sum, spot) => sum + spot.length);

  /// The aggregate's span, oldest session first — the aggregation
  /// period, stated rather than implied.
  DateTime? get firstDate => sessions.isEmpty ? null : sessions.first.startedAt;

  /// The group's positioned arrows split chronologically at the
  /// median arrow (#78 phase 3) — the drift halves the impact
  /// patterns render side by side. Arrows are the weight, not
  /// sessions (a 60-arrow round and a 6-arrow practice must not
  /// count equally), so a session may straddle the boundary; the
  /// halves are arrow sets, never session sets. Null when there is
  /// nothing to split — fewer than two positioned arrows leaves an
  /// empty half.
  ({List<List<ScoredArrow>> early, List<List<ScoredArrow>> late})?
  get arrowHalves {
    // The drift reading is cross-session: a lone session's first
    // arrows against its last is not a season's drift.
    if (sessions.length < 2) return null;
    // Chronological flat list, spot-tagged: sessions are ordered
    // (the grouping keeps them so), arrows within in entry order.
    final flat = <(int, ScoredArrow)>[];
    for (final session in sessions) {
      for (final arrow in session.arrows) {
        if (!arrow.hasPosition) continue;
        if (arrow.spot >= 0 && arrow.spot < face.spotCount) {
          flat.add((arrow.spot, arrow));
        }
      }
    }
    if (flat.length < 2) return null;
    final boundary = flat.length ~/ 2;
    List<List<ScoredArrow>> bySpot(int from, int to) {
      final spots = List.generate(face.spotCount, (_) => <ScoredArrow>[]);
      for (var i = from; i < to; i++) {
        spots[flat[i].$1].add(flat[i].$2);
      }
      return spots;
    }

    return (early: bySpot(0, boundary), late: bySpot(boundary, flat.length));
  }
}

/// The impact-pattern aggregates over [sessions]: one per (face,
/// distance) or per face, per [grouping] — only groups with at
/// least one positioned arrow (a card of nothing is not a reading),
/// most recently shot first.
List<FaceAggregate> faceAggregates(
  List<ScoringSession> sessions, {
  FaceAggregateGrouping grouping = FaceAggregateGrouping.faceAndDistance,
}) {
  final groups = <String, FaceAggregate>{};

  void addToGroup(ScoringSession session) {
    // Chronological input keeps the per-group lists ordered; the
    // caller's allSessionsProvider loads oldest first.
    final equipment = session.equipment;
    final equipmentKey = equipment == null
        ? '-'
        : '${equipment.id}:${encodeEquipmentSpecs(equipment.specs) ?? '-'}';
    final key =
        '${grouping == FaceAggregateGrouping.faceAndDistance ? '${session.face.id}@${session.distanceM}' : session.face.id}@$equipmentKey';
    final group = groups.putIfAbsent(
      key,
      () => FaceAggregate(
        face: session.face,
        distanceM: grouping == FaceAggregateGrouping.faceAndDistance
            ? session.distanceM
            : null,
        equipment: equipment,
        sessions: [],
      ),
    );
    group.sessions.add(session);
  }

  for (final session in sessions) {
    if (session.round == null || session.round!.segments.length == 1) {
      addToGroup(session);
      continue;
    }
    // A multi-segment session contributes each segment's arrows to
    // that segment's face/distance group, not the whole session to
    // whichever face happens to be current.
    for (var segment = 0; segment < session.segmentCount; segment++) {
      final arrows = session.arrowsForSegment(segment);
      if (!arrows.any((arrow) => arrow.hasPosition)) continue;
      final definition = session.round!.segments[segment];
      var view = ScoringSession.forFreePractice(
        FreePracticeSpec(
          distanceM: definition.distanceM,
          face: definition.face,
        ),
        id: session.id,
        equipment: session.equipment,
        startedAt: session.startedAt,
      );
      for (final arrow in arrows) {
        view = view.addArrow(arrow);
      }
      addToGroup(view);
    }
  }
  final withArrows = groups.values.where((group) => group.positionedCount > 0);
  return [
    for (final group
        in withArrows.toList()..sort(
          (a, b) =>
              b.sessions.last.startedAt.compareTo(a.sessions.last.startedAt),
        ))
      group,
  ];
}
