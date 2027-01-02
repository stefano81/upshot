import 'package:flutter_test/flutter_test.dart';

import 'package:upshot/domain/equipment.dart';
import 'package:upshot/domain/holes.dart';
import 'package:upshot/domain/rounds.dart';
import 'package:upshot/domain/scoring_session.dart';
import 'package:upshot/domain/session.dart';

void main() {
  group('ScoringSession (round)', () {
    test('completes at the round arrow count and ignores further arrows', () {
      var session = ScoringSession.forRound(wa18mRecurve, id: 'test');
      expect(session.phase, SessionPhase.scoring);
      expect(session.totalEnds, 20);
      for (var i = 0; i < 60; i++) {
        session = session.addArrow(const ScoredArrow(value: 10));
      }
      expect(session.phase, SessionPhase.complete);
      expect(session.stats.total, 600);
      expect(session.addArrow(const ScoredArrow(value: 9)).arrows.length, 60);
    });

    test('multi-segment rounds advance geometry and end indices', () {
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
      var session = ScoringSession.forRound(multi, id: 'test');
      expect(session.totalEnds, 4);
      expect(session.segmentCount, 2);
      expect(session.arrowsPerEnd, 3);
      expect(session.face, metricFace122);
      expect(session.distanceM, 70);

      for (var i = 0; i < 3; i++) {
        session = session.addArrow(const ScoredArrow(value: 10));
      }
      expect(session.completedEndCount, 1);
      expect(session.currentSegmentIndex, 0);

      for (var i = 0; i < 3; i++) {
        session = session.addArrow(const ScoredArrow(value: 9));
      }
      // The first segment's budget is exhausted: the next end is
      // the second segment's first, with its own face/distance/count.
      expect(session.completedEndCount, 2);
      expect(session.currentSegmentIndex, 1);
      expect(session.arrowsPerEnd, 2);
      expect(session.face, metricFace80);
      expect(session.distanceM, 50);
      expect(session.currentEndIndex, 2);
      expect(session.currentEndId, 'test:s2');
      expect(session.faceForEnd(2), metricFace80);
      expect(session.distanceForEnd(2), 50);

      for (var i = 0; i < 2; i++) {
        session = session.addArrow(const ScoredArrow(value: 8));
      }
      expect(session.completedEndCount, 3);
      for (var i = 0; i < 2; i++) {
        session = session.addArrow(const ScoredArrow(value: 7));
      }
      expect(session.isComplete, isTrue);
      expect(session.completedEnds, hasLength(4));
      expect(session.stats.total, 87);
      expect(session.statsForSegment(0).arrowCount, 6);
      expect(session.statsForSegment(1).arrowCount, 4);
      expect(session.arrowsForSegment(0), hasLength(6));
      expect(session.arrowsForSegment(1), hasLength(4));
      expect(session.endRecords, hasLength(4));
    });

    test('multi-segment restore lands on the right segment', () {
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
      var session = ScoringSession.forRound(multi, id: 'test');
      for (var i = 0; i < 7; i++) {
        session = session.addArrow(const ScoredArrow(value: 9));
      }
      final restored = ScoringSession.restore(
        id: 'test',
        startedAt: session.startedAt,
        round: multi,
        arrows: session.arrows,
      );
      expect(restored.currentSegmentIndex, 1);
      expect(restored.currentEndIndex, 2);
      expect(restored.currentEndArrows, hasLength(1));
      expect(restored.face, metricFace80);
      expect(restored.distanceM, 50);
      expect(restored.arrowsPerEnd, 2);
    });

    test('carries the equipment tag through transitions', () {
      const bow = EquipmentProfile(
        id: 'x',
        name: 'My bow',
        type: EquipmentType.recurve,
      );
      final session = ScoringSession.forFreePractice(
        id: 'test',
        const FreePracticeSpec(distanceM: 18, face: face40Triple),
        equipment: bow,
      );
      expect(session.equipment?.name, 'My bow');
      expect(
        session.addArrow(const ScoredArrow(value: 10)).equipment,
        same(bow),
      );
    });
  });

  group('ScoringSession (free practice)', () {
    test('ends close on declare, not on a count', () {
      var session = ScoringSession.forFreePractice(
        id: 'test',
        const FreePracticeSpec(distanceM: 18, face: face40Triple),
      );
      // No title from the domain for free practice (#114): the
      // label is the UI's to compose, from these pieces.
      expect(session.roundName, isNull);
      expect(session.freeSpec!.distanceM, 18);
      expect(session.freeSpec!.face.name, face40Triple.name);
      // No count discipline either (#106): arrows accumulate
      // freely, no auto-advance at any number.
      expect(session.arrowsPerEnd, isNull);
      session = session.addArrow(const ScoredArrow(value: 10, isX: true));
      session = session.addArrow(const ScoredArrow(value: 10));
      expect(session.completedEndCount, 0);
      expect(session.currentEndArrows.length, 2);
      session = session.addArrow(const ScoredArrow(value: 9));
      expect(session.completedEndCount, 0);
      // The declare closes the end at whatever it holds.
      session = session.declareEnd();
      expect(session.completedEndCount, 1);
      expect(session.currentEndArrows, isEmpty);
      expect(session.completedEnds.single.total, 29);
      // An empty end declares nothing.
      expect(session.declareEnd().completedEndCount, 1);
    });

    test('undo crosses end boundaries within the phase', () {
      var session = ScoringSession.forFreePractice(
        id: 'test',
        const FreePracticeSpec(distanceM: 18, face: face40Triple),
      );
      session = session.addArrow(const ScoredArrow(value: 10));
      session = session.addArrow(const ScoredArrow(value: 9));
      session = session.declareEnd();
      session = session.addArrow(const ScoredArrow(value: 8));
      expect(session.completedEndCount, 1);
      // Undo within the current end: pops the 8, the boundary
      // holds.
      session = session.undo();
      expect(session.completedEndCount, 1);
      expect(session.currentEndArrows, isEmpty);
      // ...and across the boundary: the declared end reopens,
      // its boundary going with the arrow it closed on (#106) —
      // the 9 goes, the 10 stays as the reopened end's arrow.
      session = session.undo();
      expect(session.completedEndCount, 0);
      expect([for (final a in session.currentEndArrows) a.value], [10]);
      expect(session.stats.total, 10); // partial end included in stats
    });
  });

  group('duplicate-spot rule (scoring-phase wiring)', () {
    test('free practice on a 3-spot face never applies the rule (#207)', () {
      var session = ScoringSession.forFreePractice(
        id: 'test',
        const FreePracticeSpec(distanceM: 18, face: face40Triple),
      );
      session = session.addArrow(
        const ScoredArrow(value: 10, spot: 0, x: 0, y: 0),
      );
      session = session.addArrow(
        const ScoredArrow(value: 9, spot: 0, x: 0.1, y: 0),
      );
      session = session.addArrow(
        const ScoredArrow(value: 8, spot: 1, x: 0, y: 0),
      );
      session = session.declareEnd();
      expect(session.completedEndCount, 1);
      // Every arrow keeps its score, however they share spots —
      // the persistence view carries the same decision.
      expect(session.completedEnds.single.total, 27);
      expect(session.stats.total, 27);
      expect(session.endRecords.single.end.total, 27);
      expect(session.completedEnds.single.spotCount, 1);
    });

    test('round scoring ends on a 3-spot face apply the rule', () {
      var session = ScoringSession.forRound(wa18mRecurve, id: 'test');
      session = session.addArrow(
        const ScoredArrow(value: 10, spot: 0, x: 0, y: 0),
      );
      session = session.addArrow(
        const ScoredArrow(value: 9, spot: 0, x: 0.1, y: 0),
      );
      session = session.addArrow(
        const ScoredArrow(value: 8, spot: 1, x: 0, y: 0),
      );
      expect(session.completedEndCount, 1);
      expect(session.completedEnds.single.total, 17);
      expect(session.stats.total, 17);
      expect(session.endRecords.single.end.total, 17);
      expect(session.completedEnds.single.spotCount, 3);
    });

    test('undo restores the surviving score with no extra state', () {
      var session = ScoringSession.forRound(wa18mRecurve, id: 'test');
      session = session.addArrow(
        const ScoredArrow(value: 10, spot: 0, x: 0, y: 0),
      );
      session = session.addArrow(
        const ScoredArrow(value: 9, spot: 0, x: 0.1, y: 0),
      );
      expect(session.stats.total, 9); // the 10 is penalized
      session = session.undo();
      expect(session.stats.total, 10); // pure re-derivation
      expect(session.currentEndArrows.single.value, 10); // raw intact
    });

    test('practice ends on a 3-spot face never apply the rule', () {
      const triple = RoundDefinition(
        id: 'triple',
        name: 'triple',
        segments: [
          RoundSegment(
            distanceM: 18,
            face: face40Triple,
            ends: 2,
            arrowsPerEnd: 3,
          ),
        ],
      );
      var session = ScoringSession.forRound(
        triple,
        id: 'test',
        practiceEnds: 1,
        practiceArrowsPerEnd: 3,
      );
      session = session.addArrow(
        const ScoredArrow(value: 10, spot: 0, x: 0, y: 0),
      );
      session = session.addArrow(
        const ScoredArrow(value: 9, spot: 0, x: 0.1, y: 0),
      );
      session = session.addArrow(
        const ScoredArrow(value: 8, spot: 1, x: 0, y: 0),
      );
      // Practice: recorded, unscored, and unpenalized.
      expect(session.practiceEnds.single.total, 27);
      expect(session.stats.total, 0);
      // The scoring phase on the same face does penalize.
      session = session.beginScoring(faceChanged: true);
      session = session.addArrow(
        const ScoredArrow(value: 10, spot: 0, x: 0, y: 0),
      );
      session = session.addArrow(
        const ScoredArrow(value: 9, spot: 0, x: 0.1, y: 0),
      );
      expect(session.stats.total, 9);
    });

    test('a restored free-practice 3-spot session stays unpenalized', () {
      final session = ScoringSession.restore(
        id: 'free-restore',
        startedAt: DateTime(2026, 12, 31),
        freeSpec: const FreePracticeSpec(distanceM: 18, face: face40Triple),
        scoringStarted: true,
        arrows: const [
          ScoredArrow(value: 10, isX: true, spot: 0, x: 0, y: 0),
          ScoredArrow(value: 9, spot: 0, x: 0.1, y: 0),
          ScoredArrow(value: 8, spot: 1, x: 0, y: 0),
        ],
        freeEndLengths: const [3],
      );
      expect(session.completedEnds.single.total, 27);
      expect(session.completedEnds.single.spotCount, 1);
      expect(session.stats.xCount, 1);
    });
  });

  group('mid-session new paper', () {
    test('marks from the current end when it is empty', () {
      var session = ScoringSession.forRound(wa18mRecurve, id: 'test');
      for (var i = 0; i < 6; i++) {
        session = session.addArrow(const ScoredArrow(value: 9));
      }
      // Two ends done, the third is empty.
      session = session.markNewFace();
      expect(session.newFaceFromEnd, 2);
      expect(session.currentEndIsNewFace, isTrue);
    });

    test('marks from the next end when the current one has arrows', () {
      var session = ScoringSession.forRound(wa18mRecurve, id: 'test');
      for (var i = 0; i < 7; i++) {
        session = session.addArrow(const ScoredArrow(value: 9));
      }
      // Two ends done, one arrow in the third.
      session = session.markNewFace();
      expect(session.newFaceFromEnd, 3);
      expect(session.currentEndIsNewFace, isFalse);
    });

    test('hole tracking resets at the marked end', () {
      var session = ScoringSession.forRound(wa18mRecurve, id: 'test');
      for (var i = 0; i < 6; i++) {
        session = session.addArrow(ScoredArrow(value: 9, x: 0.1 * i, y: 0));
      }
      session = session.markNewFace();
      // Two more ends on the fresh paper.
      for (var i = 0; i < 6; i++) {
        session = session.addArrow(ScoredArrow(value: 9, x: -0.1 * i, y: 0.2));
      }
      final holes = knownHoles(session.endsForHoleTracking);
      // Only the arrows after the marker: the six on the fresh
      // paper, none of the six before it.
      expect(holes, hasLength(6));
      expect(holes.every((hole) => hole.y > 0), isTrue);
    });

    test('an earlier marker is never pushed later', () {
      var session = ScoringSession.forRound(wa18mRecurve, id: 'test');
      for (var i = 0; i < 6; i++) {
        session = session.addArrow(const ScoredArrow(value: 9));
      }
      session = session.markNewFace(); // from end 2
      for (var i = 0; i < 3; i++) {
        session = session.addArrow(const ScoredArrow(value: 9));
      }
      session = session.markNewFace(); // would be 3 — stays 2
      expect(session.newFaceFromEnd, 2);
    });

    test('undo keeps the marker: paper reality survives arrow edits', () {
      var session = ScoringSession.forRound(wa18mRecurve, id: 'test');
      for (var i = 0; i < 6; i++) {
        session = session.addArrow(const ScoredArrow(value: 9));
      }
      session = session.markNewFace();
      session = session.undo();
      expect(session.newFaceFromEnd, 2);
    });

    test('the practice phase carries no mid-session marker', () {
      var session = ScoringSession.forRound(
        wa18mRecurve,
        id: 'test',
        practiceEnds: 2,
      );
      session = session.addArrow(const ScoredArrow(value: 9));
      expect(session.markNewFace().newFaceFromEnd, isNull);
    });
  });

  group('practice phase', () {
    test('practice arrows are recorded but never scored', () {
      var session = ScoringSession.forRound(
        wa18mRecurve,
        id: 'test',
        practiceEnds: 2,
        practiceArrowsPerEnd: 3,
      );
      expect(session.phase, SessionPhase.practice);
      session = session.addArrow(const ScoredArrow(value: 10));
      session = session.addArrow(const ScoredArrow(value: 9));
      session = session.addArrow(const ScoredArrow(value: 8));
      expect(session.completedPracticeEndCount, 1);
      expect(session.currentPracticeEndArrows, isEmpty);
      expect(session.stats.total, 0);
      expect(session.completedEndCount, 0);
    });

    test('scoring never starts on its own, even past the configured count', () {
      var session = ScoringSession.forRound(
        wa18mRecurve,
        id: 'test',
        practiceEnds: 1,
        practiceArrowsPerEnd: 3,
      );
      for (var i = 0; i < 6; i++) {
        // twice the configured practice amount
        session = session.addArrow(const ScoredArrow(value: 10));
      }
      expect(session.phase, SessionPhase.practice);
      expect(session.completedPracticeEndCount, 2);
    });

    test('beginScoring is the explicit transition; undo does not cross it', () {
      var session = ScoringSession.forRound(
        wa18mRecurve,
        id: 'test',
        practiceEnds: 2,
        practiceArrowsPerEnd: 3,
      );
      session = session.addArrow(const ScoredArrow(value: 10));
      session = session.beginScoring(faceChanged: false);
      expect(session.phase, SessionPhase.scoring);
      expect(session.currentEndIndex, 0);
      session = session.addArrow(const ScoredArrow(value: 9));
      expect(session.stats.total, 9);
      session = session.undo();
      expect(session.stats.total, 0);
      // Practice history is intact behind the boundary.
      expect(session.practiceArrows.length, 1);
      // Beginning twice is a no-op.
      expect(
        session.beginScoring(faceChanged: true).phase,
        SessionPhase.scoring,
      );
    });

    test('practice holes carry over when faces were not changed', () {
      var session = ScoringSession.forRound(
        wa18mRecurve,
        id: 'test',
        practiceEnds: 1,
        practiceArrowsPerEnd: 3,
      );
      session = session.addArrow(const ScoredArrow(value: 10, x: 0.1, y: 0));
      session = session.beginScoring(faceChanged: false);
      session = session.addArrow(const ScoredArrow(value: 9, x: 0.2, y: 0.1));
      expect(knownHoles(session.endsForHoleTracking).length, 2);
    });

    test('practice holes are dropped when faces were changed', () {
      var session = ScoringSession.forRound(
        wa18mRecurve,
        id: 'test',
        practiceEnds: 1,
        practiceArrowsPerEnd: 3,
      );
      session = session.addArrow(const ScoredArrow(value: 10, x: 0.1, y: 0));
      session = session.beginScoring(faceChanged: true);
      session = session.addArrow(const ScoredArrow(value: 9, x: 0.2, y: 0.1));
      final holes = knownHoles(session.endsForHoleTracking);
      expect(holes.length, 1);
      expect(holes.single.value, 9);
    });
  });

  group('scorecard order (#39)', () {
    test('a completed end reads high-to-low; the end in progress keeps entry order', () {
      var session = ScoringSession.forFreePractice(
        FreePracticeSpec(distanceM: 18, face: metricFace80),
        id: 'sc-1',
      );
      session = session.addArrow(const ScoredArrow(value: 9));
      session = session.addArrow(const ScoredArrow(value: 10, isX: true));
      session = session.addArrow(const ScoredArrow(value: 10));
      session = session.declareEnd();
      // The end completed: it reads like the scorecard.
      expect(
        [for (final a in session.completedEnds.single.arrows) a.notation],
        ['X', '10', '9'],
      );
      // The raw list and the end in progress keep entry order —
      // that is what undo pops and what the slot rhythm follows.
      expect([for (final a in session.arrows) a.value], [9, 10, 10]);

      session = session.addArrow(const ScoredArrow(value: 7));
      session = session.addArrow(const ScoredArrow(value: 8));
      expect([for (final a in session.currentEndArrows) a.value], [7, 8]);
    });

    test('undo after an end completes removes the last-entered arrow, not the lowest', () {
      var session = ScoringSession.forFreePractice(
        FreePracticeSpec(distanceM: 18, face: metricFace80),
        id: 'sc-2',
      );
      session = session.addArrow(const ScoredArrow(value: 9));
      session = session.addArrow(const ScoredArrow(value: 10));
      session = session.addArrow(const ScoredArrow(value: 7));
      session = session.declareEnd();
      expect(
        [for (final a in session.completedEnds.single.arrows) a.value],
        [10, 9, 7],
      );
      // The completed end *displays* 10, 9, 7 — but undo (the
      // hold's mis-tap fix) pops the last-entered 7, which sorts
      // last here anyway... the declare went with it: the end
      // reopens (#106).
      session = session.undo();
      expect(session.completedEnds, isEmpty);
      expect([for (final a in session.currentEndArrows) a.value], [9, 10]);

      // ...and when the mis-tap sorted high, undo still removes
      // the arrow that was actually entered last. Finish the
      // interrupted end (8), then a fresh end: 7, 8, mis-tapped X.
      // That end displays X, 8, 7 — undo removes the X, not the 7
      // it now sorts above.
      session = session.addArrow(const ScoredArrow(value: 8));
      session = session.declareEnd();
      session = session.addArrow(const ScoredArrow(value: 7));
      session = session.addArrow(const ScoredArrow(value: 8));
      session = session.addArrow(const ScoredArrow(value: 10, isX: true));
      session = session.declareEnd();
      expect(
        [for (final a in session.completedEnds.last.arrows) a.notation],
        ['X', '8', '7'],
      );
      session = session.undo();
      expect([for (final a in session.currentEndArrows) a.value], [7, 8]);
    });

    test('practice ends read scorecard order too', () {
      var session = ScoringSession.forRound(
        wa18mRecurve,
        id: 'sc-3',
        practiceEnds: 1,
        practiceArrowsPerEnd: 3,
      );
      session = session.addArrow(const ScoredArrow(value: 8));
      session = session.addArrow(const ScoredArrow(value: 10));
      session = session.addArrow(const ScoredArrow(value: 9));
      expect(
        [for (final a in session.practiceEnds.single.arrows) a.value],
        [10, 9, 8],
      );
    });
  });

  group('X-ring override', () {
    test('null follows the face: none at 18 m, ring at 70 m', () {
      final indoor = ScoringSession.forRound(wa18mRecurve, id: 'x-def');
      expect(indoor.xRing, isNull);
      expect(indoor.hasXRing, isFalse); // 40 cm 3-spot has no ring (#17)

      final outdoor = ScoringSession.forRound(wa720Recurve, id: 'x-out');
      expect(outdoor.xRing, isNull);
      expect(outdoor.hasXRing, isTrue); // 122 cm face
    });

    test('an explicit override wins in both directions', () {
      // Vegas-style rulesets count inner tens at 18 m.
      final vegas = ScoringSession.forRound(
        wa18mRecurve,
        id: 'x-vegas',
        xRing: true,
      );
      expect(vegas.hasXRing, isTrue);

      final strict = ScoringSession.forRound(
        wa720Recurve,
        id: 'x-strict',
        xRing: false,
      );
      expect(strict.hasXRing, isFalse);
    });

    test('the override rides along arrows, undo and restore', () {
      var session = ScoringSession.forRound(
        wa18mRecurve,
        id: 'x-carry',
        xRing: true,
      );
      session = session.addArrow(const ScoredArrow(value: 10, isX: true));
      session = session.undo();
      expect(session.hasXRing, isTrue);

      final restored = ScoringSession.restore(
        id: 'x-carry',
        startedAt: DateTime(2026, 12, 20),
        round: wa18mRecurve,
        xRing: true,
      );
      expect(restored.hasXRing, isTrue);
    });

    test('free practice carries the override too', () {
      final session = ScoringSession.forFreePractice(
        FreePracticeSpec(distanceM: 18, face: face40Single),
        id: 'x-free',
        xRing: true,
      );
      expect(session.hasXRing, isTrue);
    });

    test('the auto-begin flag is creation state, not derived (#77)', () {
      // Off by default; on when chosen; restore preserves it.
      expect(
        ScoringSession.forRound(wa18mRecurve, id: 'a').autoBeginScoring,
        isFalse,
      );
      expect(
        ScoringSession.forRound(
          wa18mRecurve,
          id: 'a',
          practiceEnds: 2,
          autoBeginScoring: true,
        ).autoBeginScoring,
        isTrue,
      );
      expect(
        ScoringSession.restore(
          id: 'a',
          startedAt: DateTime(2026, 12, 21),
          round: wa18mRecurve,
          practiceEndsTotal: 2,
          autoBeginScoring: true,
        ).autoBeginScoring,
        isTrue,
      );
      // Free practice has no boundary to arm.
      expect(
        ScoringSession.forFreePractice(
          FreePracticeSpec(
            distanceM: 18,
            face: wa18mRecurve.segments.single.face,
          ),
          id: 'a',
        ).autoBeginScoring,
        isFalse,
      );
    });
  });

  group('ended sessions (#164)', () {
    test('ending freezes the score and blocks every transition', () {
      var session = ScoringSession.forRound(wa18mRecurve, id: 'ended');
      session = session.addArrow(const ScoredArrow(value: 9));
      final ended = session.end();

      expect(ended.ended, isTrue);
      expect(ended.phase, SessionPhase.complete);
      expect(ended.stats.total, 9);
      expect(ended.addArrow(const ScoredArrow(value: 10)).arrows, hasLength(1));
      expect(ended.undo().arrows, hasLength(1));
      expect(ended.declareEnd().freeEndLengths, isEmpty);
      expect(ended.beginScoring(faceChanged: true).scoringStarted, isTrue);
      expect(ended.markNewFace().newFaceFromEnd, isNull);
      expect(ended.end(), same(ended));
    });

    test('ending during practice is final too', () {
      var session = ScoringSession.forRound(
        wa18mRecurve,
        id: 'practice-ended',
        practiceEnds: 2,
      );
      session = session.addArrow(const ScoredArrow(value: 8));
      final ended = session.end();
      expect(ended.inPractice, isTrue);
      expect(ended.phase, SessionPhase.complete);
      expect(
        ended.addArrow(const ScoredArrow(value: 7)).practiceArrows,
        hasLength(1),
      );
    });

    test('restore preserves the ended state', () {
      final restored = ScoringSession.restore(
        id: 'restored-ended',
        startedAt: DateTime(2026, 12, 28),
        round: wa18mRecurve,
        scoringStarted: true,
        arrows: const [ScoredArrow(value: 10)],
        ended: true,
      );
      expect(restored.ended, isTrue);
      expect(restored.phase, SessionPhase.complete);
      expect(
        restored.addArrow(const ScoredArrow(value: 9)).arrows,
        hasLength(1),
      );
    });
  });

  group('field practice (#26)', () {
    test('a 20 cm free-practice end keeps every score (#207)', () {
      var session = ScoringSession.forFreePractice(
        const FreePracticeSpec(distanceM: 20, face: fieldFace20),
        id: 'field-20',
      );
      session = session.addArrow(const ScoredArrow(value: 6, x: 0.05, y: 0));
      session = session.addArrow(const ScoredArrow(value: 5, x: 0.15, y: 0));
      session = session.addArrow(const ScoredArrow(value: 4, x: 0.25, y: 0));
      session = session.declareEnd();

      expect(session.completedEnds, hasLength(1));
      final end = session.completedEnds.single;
      // Free practice carries no competition spot discipline: the
      // same-face lane never rides a free-practice end.
      expect(end.sameFaceLowestOnly, isFalse);
      expect(end.total, 15);
      expect(
        [for (final arrow in end.effectiveArrows) arrow.notation],
        ['6', '5', '4'],
      );
      expect(session.stats.total, 15);
    });

    test('a field round applies the same-face rule to scoring ends', () {
      // No seeded round shoots a field face yet (#154–#160); this
      // pins the round lane the free-practice suspension (#207)
      // must not lose — field rounds, when they land, score by
      // Book 4 §9.6.2.2.
      const fieldRound = RoundDefinition(
        id: 'field-20-round',
        name: 'field 20 cm',
        segments: [
          RoundSegment(
            distanceM: 20,
            face: fieldFace20,
            ends: 2,
            arrowsPerEnd: 3,
          ),
        ],
      );
      var session = ScoringSession.forRound(fieldRound, id: 'field-round');
      session = session.addArrow(const ScoredArrow(value: 6, x: 0.05, y: 0));
      session = session.addArrow(const ScoredArrow(value: 4, x: 0.25, y: 0));
      session = session.addArrow(const ScoredArrow(value: 5, x: 0.15, y: 0));
      expect(session.completedEnds.single.sameFaceLowestOnly, isTrue);
      expect(session.completedEnds.single.total, 4);
    });

    test('field 80 cm practice scores 6..1 end-to-end', () {
      var session = ScoringSession.forFreePractice(
        const FreePracticeSpec(
          distanceM: 40,
          face: fieldFace80,
          arrowsPerEnd: 3,
        ),
        id: 'field-80',
      );
      for (final value in [6, 4, 1]) {
        session = session.addArrow(ScoredArrow(value: value));
      }
      expect(session.completedEnds, hasLength(1));
      expect(session.stats.total, 11);
      expect(session.completedEnds.single.sameFaceLowestOnly, isFalse);
      expect(session.currentEndIndex, 1);
    });

    test('restored field free practice stays unpenalized (#207)', () {
      final session = ScoringSession.restore(
        id: 'field-restore',
        startedAt: DateTime(2026, 12, 26),
        freeSpec: const FreePracticeSpec(distanceM: 20, face: fieldFace20),
        scoringStarted: true,
        arrows: const [
          ScoredArrow(value: 6, x: 0.05, y: 0),
          ScoredArrow(value: 2, x: 0.65, y: 0),
        ],
        freeEndLengths: const [2],
      );
      expect(session.completedEnds.single.total, 8);
      expect(session.completedEnds.single.sameFaceLowestOnly, isFalse);
    });
  });
}
