import 'package:flutter_test/flutter_test.dart';

import 'package:upshot/domain/countback.dart';
import 'package:upshot/domain/rounds.dart';
import 'package:upshot/domain/scoring_session.dart';
import 'package:upshot/domain/session.dart';

void main() {
  CountbackRecord record(
    int total, {
    int xCount = 0,
    int tens = 0,
    int nines = 0,
  }) => CountbackRecord(total: total, xCount: xCount, tens: tens, nines: nines);

  group('long distance (X-ring faces, incl. 50 m compound & barebow)', () {
    const rule = CountbackRule.long;

    test('totals rank before any countback criterion', () {
      // 580 with more Xs still loses to 590 — countback only
      // orders ties.
      expect(
        compareCountback(
          record(580, xCount: 20),
          record(590, xCount: 1),
          rule: rule,
        ),
        isPositive,
      );
    });

    test('tied totals rank by Xs — Xs first, the current-rulebook order', () {
      // The reverse of the classic "10s then Xs": more Xs wins even
      // against more plain 10s.
      expect(
        compareCountback(
          record(700, xCount: 30, tens: 40),
          record(700, xCount: 20, tens: 50),
          rule: rule,
        ),
        isNegative,
      );
      expect(
        compareCountback(
          record(700, xCount: 20, tens: 50),
          record(700, xCount: 30, tens: 40),
          rule: rule,
        ),
        isPositive,
      );
    });

    test('Xs tied, 10s decide', () {
      expect(
        compareCountback(
          record(700, xCount: 20, tens: 45),
          record(700, xCount: 20, tens: 40),
          rule: rule,
        ),
        isNegative,
      );
    });

    test('Xs and 10s tied — declared equal, 9s are not a criterion', () {
      expect(
        compareCountback(
          record(700, xCount: 20, tens: 40, nines: 10),
          record(700, xCount: 20, tens: 40, nines: 2),
          rule: rule,
        ),
        isZero,
      );
    });

    test('two 70 m sessions rank by X count, then 10 count, then equal', () {
      // The issue's acceptance criteria, end to end through real
      // sessions.
      ScoringSession shoot(List<ScoredArrow> arrows) {
        var session = ScoringSession.forRound(wa720Recurve, id: 'r');
        for (final arrow in arrows) {
          session = session.addArrow(arrow);
        }
        return session;
      }

      final xHeavy = shoot([
        for (var i = 0; i < 30; i++) const ScoredArrow(value: 10, isX: true),
        for (var i = 0; i < 30; i++) const ScoredArrow(value: 10),
      ]);
      final plain = shoot([
        for (var i = 0; i < 60; i++) const ScoredArrow(value: 10),
      ]);
      // 600 each; 30 Xs beat 0 Xs.
      expect(
        compareCountback(
          CountbackRecord.fromSession(xHeavy),
          CountbackRecord.fromSession(plain),
          rule: CountbackRule.forFace(wa720Recurve.segments.single.face),
        ),
        isNegative,
      );
      // Identical rounds are equal.
      expect(
        compareCountback(
          CountbackRecord.fromSession(plain),
          CountbackRecord.fromSession(plain),
          rule: CountbackRule.forFace(wa720Recurve.segments.single.face),
        ),
        isZero,
      );
    });
  });

  group('short distance (18/25 m — no X criterion)', () {
    const rule = CountbackRule.short;

    test('tied totals rank by 10s', () {
      expect(
        compareCountback(
          record(560, tens: 20, nines: 40),
          record(560, tens: 19, nines: 41),
          rule: rule,
        ),
        isNegative,
      );
    });

    test('10s tied, 9s decide', () {
      expect(
        compareCountback(
          record(560, tens: 20, nines: 39),
          record(560, tens: 20, nines: 38),
          rule: rule,
        ),
        isNegative,
      );
    });

    test('10s and 9s tied — declared equal, Xs are not a criterion', () {
      // Phantom Xs on a short-distance face could never decide a
      // tie (#17 removed them; the rule would ignore them anyway).
      expect(
        compareCountback(
          record(560, xCount: 5, tens: 20, nines: 40),
          record(560, xCount: 0, tens: 20, nines: 40),
          rule: rule,
        ),
        isZero,
      );
    });

    test('two 18 m sessions rank by 10 count, then 9 count, then equal', () {
      ScoringSession shoot(List<int> values) {
        var session = ScoringSession.forRound(wa18mRecurve, id: 'i');
        for (final value in values) {
          session = session.addArrow(ScoredArrow(value: value));
        }
        return session;
      }

      // Both 559 over 60 arrows: 20 tens + 39 nines + one 8 versus
      // 19 tens + 41 nines — the 10 count decides.
      final tensHeavy = shoot([
        for (var i = 0; i < 20; i++) 10,
        for (var i = 0; i < 39; i++) 9,
        8,
      ]);
      final ninesHeavy = shoot([
        for (var i = 0; i < 19; i++) 10,
        for (var i = 0; i < 41; i++) 9,
      ]);
      expect(
        compareCountback(
          CountbackRecord.fromSession(tensHeavy),
          CountbackRecord.fromSession(ninesHeavy),
          rule: CountbackRule.forFace(wa18mRecurve.segments.single.face),
        ),
        isNegative,
      );
      expect(
        compareCountback(
          CountbackRecord.fromSession(ninesHeavy),
          CountbackRecord.fromSession(tensHeavy),
          rule: CountbackRule.forFace(wa18mRecurve.segments.single.face),
        ),
        isPositive,
      );
    });
  });

  group('rule derivation', () {
    test('X-ring faces are long, 60/40 cm faces short', () {
      for (final face in [metricFace122, metricFace80, compoundFace80]) {
        expect(
          CountbackRule.forFace(face),
          CountbackRule.long,
          reason: face.id,
        );
      }
      for (final face in [
        metricFace60,
        face40Single,
        face40Triple,
        face40TripleCompound,
        face40TripleTriangle,
      ]) {
        expect(
          CountbackRule.forFace(face),
          CountbackRule.short,
          reason: face.id,
        );
      }
    });
  });

  group('records from sessions', () {
    test('reads totals, Xs, 10s (X included) and 9s', () {
      var session = ScoringSession.forRound(wa720Recurve, id: 's');
      for (final arrow in const [
        ScoredArrow(value: 10, isX: true),
        ScoredArrow(value: 10),
        ScoredArrow(value: 9),
        ScoredArrow(value: 7),
      ]) {
        session = session.addArrow(arrow);
      }
      final record = CountbackRecord.fromSession(session);
      expect(record.total, 36);
      expect(record.xCount, 1);
      expect(record.tens, 2); // the X counts as a 10
      expect(record.nines, 1);
    });

    test('a session with X overridden on ranks long', () {
      // A Vegas-style 18 m session counts inner tens — and ranks by
      // them — where WA's own short-distance countback would not.
      final vegas = ScoringSession.forRound(
        wa18mRecurve,
        id: 'vegas',
        xRing: true,
      );
      expect(CountbackRule.forSession(vegas), CountbackRule.long);

      // Without the override the face decides, as ever.
      final standard = ScoringSession.forRound(wa18mRecurve, id: 'standard');
      expect(CountbackRule.forSession(standard), CountbackRule.short);
      expect(
        CountbackRule.forSession(
          ScoringSession.forRound(wa720Recurve, id: 'outdoor'),
        ),
        CountbackRule.long,
      );
    });
  });
}
