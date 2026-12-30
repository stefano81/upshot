import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:upshot/domain/equipment.dart';
import 'package:upshot/domain/equipment_specs.dart';
import 'package:upshot/domain/rounds.dart';
import 'package:upshot/domain/scoring_session.dart';
import 'package:upshot/domain/session.dart';
import 'package:upshot/domain/target_face.dart';

import 'fake_repository.dart';
import 'scoring_flow_test.dart' show pumpApp;

const _recurve = EquipmentProfile(
  id: 'r',
  name: 'Test recurve',
  type: EquipmentType.recurve,
);

/// A complete 18 m round with positioned arrows: 20 ends × 3 arrows
/// scoring 9, one arrow per spot (the round's face is a triple —
/// piling them onto one spot would trigger the duplicate-spot
/// miss rule), each end spread over x ∈ {0, 0.1, 0.2} → extreme
/// spread 0.2 normalized = 2.0 cm on the 10 cm spot radius (#16).
ScoringSession _completeRound() {
  var session = ScoringSession.forRound(
    wa18mRecurve,
    id: 'done',
    equipment: _recurve,
    startedAt: DateTime(2026, 1, 1),
  );
  for (var end = 0; end < 20; end++) {
    for (var arrow = 0; arrow < 3; arrow++) {
      session = session.addArrow(
        ScoredArrow(value: 9, spot: arrow % 3, x: 0.1 * arrow, y: 0.05 * end),
      );
    }
  }
  return session;
}

ScoringSession _freePracticeSession(double distanceM, int arrows) {
  var session = ScoringSession.forFreePractice(
    FreePracticeSpec(distanceM: distanceM, face: face40Triple),
    id: 'free-$distanceM',
    startedAt: DateTime(2026, 1, 2),
  );
  for (var i = 0; i < arrows; i++) {
    session = session.addArrow(const ScoredArrow(value: 10, isX: true));
  }
  return session;
}

/// A free-practice session whose arrows came from photo scoring:
/// [recognized] proposals confirmed untouched, [corrected] ones
/// the user had to fix — the two counts behind the kept rate.
ScoringSession _engineSession(
  String id,
  TargetFace face, {
  required String engine,
  int recognized = 0,
  int corrected = 0,
}) {
  var session = ScoringSession.forFreePractice(
    FreePracticeSpec(distanceM: 18, face: face),
    id: id,
    startedAt: DateTime(2026, 1, 3),
  );
  for (var i = 0; i < recognized; i++) {
    session = session.addArrow(
      ScoredArrow(
        value: 9,
        x: 0.1,
        y: 0.1,
        source: ArrowSource.recognized,
        engine: engine,
      ),
    );
  }
  for (var i = 0; i < corrected; i++) {
    session = session.addArrow(
      ScoredArrow(
        value: 9,
        x: 0.2,
        y: 0.2,
        source: ArrowSource.corrected,
        engine: engine,
      ),
    );
  }
  return session;
}

/// A one-distance positioned session for the drift card: 24 arrows
/// biased [biasX] with a fixed spread, dated [when].
ScoringSession _driftSession(String id, DateTime when, double biasX) {
  var session = ScoringSession.forFreePractice(
    FreePracticeSpec(distanceM: 18, face: face40Triple),
    id: id,
    startedAt: when,
  );
  for (var i = 0; i < 24; i++) {
    session = session.addArrow(
      ScoredArrow(
        value: 9,
        spot: i % 3,
        x: biasX + 0.08 * (i % 3),
        y: 0.06 * (i ~/ 3) - 0.3,
      ),
    );
  }
  return session;
}

void main() {
  testWidgets('stats screen shows tiles, trends and equipment', (tester) async {
    final repository = FakeSessionRepository();
    repository.sessions['done'] = _completeRound();
    repository.sessions['free-30'] = _freePracticeSession(30, 6);

    await pumpApp(tester, repository: repository);

    await tester.tap(find.byKey(const ValueKey('home-stats')));
    await tester.pumpAndSettle();

    // Overview tiles.
    expect(find.text('Sessions'), findsOneWidget);
    expect(find.text('2'), findsOneWidget);
    expect(find.text('Avg / arrow'), findsOneWidget);

    // One trend row per distance, sorted ascending; the arrows tile
    // counts both sessions (60 + 6).
    expect(find.text('18 m'), findsOneWidget);
    expect(find.text('30 m'), findsOneWidget);
    expect(find.text('66'), findsOneWidget);

    // Equipment comparison row for the tagged profile — below the
    // impact-pattern cards on the test surface, so scroll to it.
    await tester.scrollUntilVisible(
      find.text('Test recurve'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    expect(find.text('Test recurve'), findsOneWidget);
    expect(find.text('avg 9.0 per arrow'), findsOneWidget);
  });

  // #193: blank-bale sessions carry positions, not scores — they
  // never enter the scoring aggregates.
  testWidgets('blank bale sessions stay out of the scoring trends', (
    tester,
  ) async {
    final repository = FakeSessionRepository();
    repository.sessions['done'] = _completeRound();
    var blank = ScoringSession.forFreePractice(
      FreePracticeSpec(distanceM: 30, face: blankBale122),
      id: 'blank',
      startedAt: DateTime(2026, 1, 4),
    );
    for (var i = 0; i < 6; i++) {
      blank = blank.addArrow(ScoredArrow(value: 0, x: 0.12 * i - 0.3, y: 0.05));
    }
    repository.sessions['blank'] = blank;

    await pumpApp(tester, repository: repository);

    await tester.tap(find.byKey(const ValueKey('home-stats')));
    await tester.pumpAndSettle();

    // The blank session's distance never becomes a trend row, and
    // its zero-valued arrows never drag an average down.
    expect(find.text('30 m'), findsNothing);
    expect(find.text('avg 0.0'), findsNothing);
    expect(find.text('66'), findsNothing);
  });

  // #78 phase 2: the impact-pattern cards group by face and
  // distance — the same-sight-mark reading — and re-group by face.
  testWidgets('impact patterns group by face & distance, regroup by face', (
    tester,
  ) async {
    final repository = FakeSessionRepository();
    repository.sessions['done'] = _completeRound();
    var s25 = ScoringSession.forFreePractice(
      FreePracticeSpec(distanceM: 25, face: face40Triple),
      id: 'free-25',
      startedAt: DateTime(2026, 1, 4),
    );
    for (var i = 0; i < 6; i++) {
      s25 = s25.addArrow(
        ScoredArrow(value: 9, spot: i % 3, x: 0.1 * (i % 3), y: 0.05),
      );
    }
    repository.sessions['free-25'] = s25;

    await pumpApp(tester, repository: repository);
    await tester.tap(find.byKey(const ValueKey('home-stats')));
    await tester.pumpAndSettle();

    // The section sits below the trends — drag near it (raw: the
    // card labels start beyond the list's cache extent, so
    // dragUntilVisible cannot target them directly), then settle
    // onto the toggle.
    await tester.drag(find.byType(Scrollable).first, const Offset(0, -300));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('impact-grouping')),
      100,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();

    // Default grouping — face & distance: two cards, the most
    // recently shot first (the Jan 4 free practice, 25 m).
    expect(find.text('20 cm · 3-spot · 25 m · No equipment'), findsOneWidget);
    expect(find.byKey(const ValueKey('impact-density-view')), findsOneWidget);

    // The second card waits below the fold — drag down to it (raw
    // drags: dragUntilVisible needs its target built, and a lazy
    // list disposes what a big card pushes out of the cache).
    await tester.drag(find.byType(Scrollable).first, const Offset(0, -600));
    await tester.pumpAndSettle();
    expect(find.text('20 cm · 3-spot · 18 m · Test recurve'), findsOneWidget);

    // Re-group by face: drag back up to the toggle — still two
    // cards, because equipment always splits (a compound's impacts
    // and a longbow's differ by machine, not shooter; untagged is
    // its own group). The distance leaves the labels.
    await tester.drag(find.byType(Scrollable).first, const Offset(0, 800));
    await tester.pumpAndSettle();
    await tester.drag(find.byType(Scrollable).first, const Offset(0, 800));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const ValueKey('impact-grouping')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Face'));
    await tester.pumpAndSettle();
    // The untagged group leads (most recently shot, Jan 4); the
    // recurve card follows below the fold.
    expect(find.text('20 cm · 3-spot · No equipment'), findsOneWidget);
    await tester.drag(find.byType(Scrollable).first, const Offset(0, -600));
    await tester.pumpAndSettle();
    expect(find.text('20 cm · 3-spot · Test recurve'), findsOneWidget);
    expect(find.text('20 cm · 3-spot · 25 m'), findsNothing);
    expect(find.text('20 cm · 3-spot · 18 m'), findsNothing);
  });

  // #78 phase 3: with two or more sessions in a group, the card
  // shows the drift — first and second halves side by side at one
  // shared scale; a lone-session card keeps the plain face.
  testWidgets('a multi-session group shows the drift halves', (tester) async {
    final repository = FakeSessionRepository();
    repository.sessions['jan'] = _driftSession(
      'jan',
      DateTime(2026, 1, 10),
      -0.2,
    );
    repository.sessions['feb'] = _driftSession(
      'feb',
      DateTime(2026, 2, 10),
      -0.02,
    );

    await pumpApp(tester, repository: repository);
    await tester.tap(find.byKey(const ValueKey('home-stats')));
    await tester.pumpAndSettle();

    await tester.drag(find.byType(Scrollable).first, const Offset(0, -300));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('impact-grouping')),
      100,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();

    // One card (same face, distance, and equipment), both halves
    // rendered at the shared scale.
    expect(find.text('20 cm · 3-spot · 18 m · No equipment'), findsOneWidget);
    expect(find.text('First half'), findsOneWidget);
    expect(find.text('Second half'), findsOneWidget);
    expect(find.byKey(const ValueKey('impact-density-view')), findsNWidgets(2));
  });

  testWidgets('summary shows distribution and group spread', (tester) async {
    final repository = FakeSessionRepository();
    repository.sessions['done'] = _completeRound();

    await pumpApp(tester, repository: repository);

    // Open the completed session from history; it is complete, so the
    // summary view shows.
    await tester.scrollUntilVisible(
      find.textContaining('540 pts'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('540 pts'));
    await tester.pumpAndSettle();

    expect(find.text('Round complete'), findsOneWidget);
    expect(find.text('540'), findsOneWidget);

    // Distribution: 60 arrows of 9 → column '9' with count 60 on cap.
    expect(find.text('Arrow values'), findsOneWidget);
    expect(find.text('9'), findsWidgets);
    expect(find.text('60'), findsOneWidget);

    // Every end has the same spread: 0.2 × 10 cm spot radius.
    expect(find.text('avg group spread 2.0 cm'), findsOneWidget);
    expect(find.text('2.0 cm'), findsWidgets); // per-end rows
  });

  testWidgets('stats screen handles no data', (tester) async {
    await pumpApp(tester);
    await tester.tap(find.byKey(const ValueKey('home-stats')));
    await tester.pumpAndSettle();
    expect(find.text('No scored sessions yet'), findsOneWidget);
  });

  testWidgets('stats screen shows per-engine recognition accuracy', (
    tester,
  ) async {
    final repository = FakeSessionRepository();
    repository.sessions['photo'] = _engineSession(
      'photo',
      face40Triple,
      engine: 'peak',
      recognized: 3,
      corrected: 1,
    );

    await pumpApp(tester, repository: repository);
    await tester.tap(find.byKey(const ValueKey('home-stats')));
    await tester.pumpAndSettle();

    // The engine row: rate, counts, face size — the section sits
    // below the impact-pattern cards, so scroll to it.
    await tester.scrollUntilVisible(
      find.text('Recognition accuracy'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    expect(find.text('Recognition accuracy'), findsOneWidget);
    expect(find.text('Peak · 20 cm'), findsOneWidget);
    expect(find.text('75% kept'), findsOneWidget);
    expect(find.text('3 kept · 1 corrected'), findsOneWidget);

    // Engines with no recorded arrows show as empty rows, not
    // NaN — the comparison the section exists for.
    expect(find.text('Hybrid'), findsOneWidget);
    expect(find.text('AI'), findsOneWidget);
    expect(find.text('Dart'), findsOneWidget);
    expect(find.text('OpenCV'), findsOneWidget);
    expect(find.text('no arrows yet'), findsNWidgets(4));
  });

  testWidgets('recognition section counts practice-only sessions', (
    tester,
  ) async {
    // A round session still in its practice phase: no scoring
    // arrows, but the recognizer ran on practice photos. The
    // section shows without the score tiles.
    var session = ScoringSession.forRound(
      wa18mRecurve,
      id: 'practice-photos',
      practiceEnds: 1,
      startedAt: DateTime(2026, 1, 3),
    );
    session = session.addArrow(
      const ScoredArrow(
        value: 9,
        x: 0.1,
        y: 0.1,
        source: ArrowSource.recognized,
        engine: 'peak',
      ),
    );
    final repository = FakeSessionRepository();
    repository.sessions['practice-photos'] = session;

    await pumpApp(tester, repository: repository);
    await tester.tap(find.byKey(const ValueKey('home-stats')));
    await tester.pumpAndSettle();

    expect(find.text('Recognition accuracy'), findsOneWidget);
    expect(find.text('Peak · 20 cm'), findsOneWidget);
    expect(find.text('No scored sessions yet'), findsNothing);
    expect(find.text('Sessions'), findsNothing);
  });

  testWidgets('recognition section hidden without engine arrows', (
    tester,
  ) async {
    final repository = FakeSessionRepository();
    repository.sessions['done'] = _completeRound();
    repository.sessions['free-30'] = _freePracticeSession(30, 6);

    await pumpApp(tester, repository: repository);
    await tester.tap(find.byKey(const ValueKey('home-stats')));
    await tester.pumpAndSettle();

    expect(find.text('Recognition accuracy'), findsNothing);
  });

  testWidgets('stats reload on revisit after sessions change', (tester) async {
    final repository = FakeSessionRepository();
    repository.sessions['done'] = _completeRound();

    await pumpApp(tester, repository: repository);
    await tester.tap(find.byKey(const ValueKey('home-stats')));
    await tester.pumpAndSettle();
    // One session's worth of tiles.
    expect(find.text('Sessions'), findsOneWidget);

    // Leave, delete the session, come back: the stats must reflect
    // it — not serve the first load forever.
    await tester.pageBack();
    await tester.pumpAndSettle();
    await repository.deleteSession('done');
    await tester.tap(find.byKey(const ValueKey('home-stats')));
    await tester.pumpAndSettle();
    expect(find.text('No scored sessions yet'), findsOneWidget);
  });

  testWidgets('setups of one profile compare with their summaries', (
    tester,
  ) async {
    const light = EquipmentProfile(
      id: 'r',
      name: 'Test recurve',
      type: EquipmentType.recurve,
      specs: EquipmentSpecs(bow: BowSpecs(drawWeightLb: 34)),
    );
    const heavy = EquipmentProfile(
      id: 'r',
      name: 'Test recurve',
      type: EquipmentType.recurve,
      specs: EquipmentSpecs(bow: BowSpecs(drawWeightLb: 40)),
    );
    ScoringSession shotWith(EquipmentProfile equipment, String id) {
      var session = ScoringSession.forRound(
        wa18mRecurve,
        id: id,
        equipment: equipment,
        startedAt: DateTime(2026, 1, 1),
      );
      for (var i = 0; i < 6; i++) {
        session = session.addArrow(const ScoredArrow(value: 9));
      }
      return session;
    }

    final repository = FakeSessionRepository();
    repository.sessions['light'] = shotWith(light, 'light');
    repository.sessions['heavy-1'] = shotWith(heavy, 'heavy-1');
    repository.sessions['heavy-2'] = shotWith(heavy, 'heavy-2');

    await pumpApp(tester, repository: repository);
    await tester.tap(find.byKey(const ValueKey('home-stats')));
    await tester.pumpAndSettle();

    // Two configurations of one bow: two comparison rows, each
    // captioned with its setup.
    expect(find.text('Test recurve'), findsNWidgets(2));
    expect(find.text('2 sessions · 40 lb'), findsOneWidget);
    expect(find.text('1 session · 34 lb'), findsOneWidget);
  });
}
