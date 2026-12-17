import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:upshot/domain/equipment.dart';
import 'package:upshot/domain/equipment_specs.dart';
import 'package:upshot/domain/rounds.dart';
import 'package:upshot/domain/scoring_session.dart';
import 'package:upshot/domain/session.dart';
import 'package:upshot/domain/target_face.dart';
import 'package:upshot/main.dart';
import 'package:upshot/ui/session_controller.dart';

import 'fake_repository.dart';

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
    FreePracticeSpec(distanceM: distanceM, face: face40Triple, arrowsPerEnd: 3),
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
    FreePracticeSpec(distanceM: 18, face: face, arrowsPerEnd: 3),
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

void main() {
  testWidgets('stats screen shows tiles, trends and equipment', (tester) async {
    final repository = FakeSessionRepository();
    repository.sessions['done'] = _completeRound();
    repository.sessions['free-30'] = _freePracticeSession(30, 6);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [repositoryProvider.overrideWithValue(repository)],
        child: const ArcheryScorerApp(),
      ),
    );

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

    // Equipment comparison row for the tagged profile.
    expect(find.text('Test recurve'), findsOneWidget);
    expect(find.text('avg 9.0 per arrow'), findsOneWidget);
  });

  testWidgets('summary shows distribution and group spread', (tester) async {
    final repository = FakeSessionRepository();
    repository.sessions['done'] = _completeRound();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [repositoryProvider.overrideWithValue(repository)],
        child: const ArcheryScorerApp(),
      ),
    );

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
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          repositoryProvider.overrideWithValue(FakeSessionRepository()),
        ],
        child: const ArcheryScorerApp(),
      ),
    );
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

    await tester.pumpWidget(
      ProviderScope(
        overrides: [repositoryProvider.overrideWithValue(repository)],
        child: const ArcheryScorerApp(),
      ),
    );
    await tester.tap(find.byKey(const ValueKey('home-stats')));
    await tester.pumpAndSettle();

    // The engine row: rate, counts, face size.
    expect(find.text('Recognition accuracy'), findsOneWidget);
    expect(find.text('Peak · 20 cm'), findsOneWidget);
    expect(find.text('75% kept'), findsOneWidget);
    expect(find.text('3 kept · 1 corrected'), findsOneWidget);

    // Engines with no recorded arrows show as empty rows, not
    // NaN — the comparison the section exists for.
    expect(find.text('Dart'), findsOneWidget);
    expect(find.text('OpenCV'), findsOneWidget);
    expect(find.text('no arrows yet'), findsNWidgets(2));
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

    await tester.pumpWidget(
      ProviderScope(
        overrides: [repositoryProvider.overrideWithValue(repository)],
        child: const ArcheryScorerApp(),
      ),
    );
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

    await tester.pumpWidget(
      ProviderScope(
        overrides: [repositoryProvider.overrideWithValue(repository)],
        child: const ArcheryScorerApp(),
      ),
    );
    await tester.tap(find.byKey(const ValueKey('home-stats')));
    await tester.pumpAndSettle();

    expect(find.text('Recognition accuracy'), findsNothing);
  });

  testWidgets('stats reload on revisit after sessions change', (tester) async {
    final repository = FakeSessionRepository();
    repository.sessions['done'] = _completeRound();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [repositoryProvider.overrideWithValue(repository)],
        child: const ArcheryScorerApp(),
      ),
    );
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

    await tester.pumpWidget(
      ProviderScope(
        overrides: [repositoryProvider.overrideWithValue(repository)],
        child: const ArcheryScorerApp(),
      ),
    );
    await tester.tap(find.byKey(const ValueKey('home-stats')));
    await tester.pumpAndSettle();

    // Two configurations of one bow: two comparison rows, each
    // captioned with its setup.
    expect(find.text('Test recurve'), findsNWidgets(2));
    expect(find.text('2 sessions · 40 lb'), findsOneWidget);
    expect(find.text('1 session · 34 lb'), findsOneWidget);
  });
}
