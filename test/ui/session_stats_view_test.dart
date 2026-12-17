import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:upshot/domain/equipment.dart';
import 'package:upshot/domain/equipment_specs.dart';
import 'package:upshot/domain/rounds.dart';
import 'package:upshot/domain/scoring_session.dart';
import 'package:upshot/domain/session.dart';
import 'package:upshot/ui/session_stats_view.dart';
import 'package:upshot/l10n/app_localizations.dart';

import 'fake_repository.dart';
import 'scoring_flow_test.dart' show pumpApp, startRound;

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('shows overall and per-end grouping in centimeters', (
    tester,
  ) async {
    var session = ScoringSession.forFreePractice(
      FreePracticeSpec(distanceM: 18, face: face40Triple, arrowsPerEnd: 3),
      id: 'stats-1',
      startedAt: DateTime(2026, 1, 1),
    );
    // End 1: tight cluster right of center; end 2: wide spread.
    // Each spot has a 10 cm radius (#16), so 0.05 normalized is
    // 0.5 cm.
    for (final arrow in const [
      ScoredArrow(value: 10, x: 0.08, y: 0.0),
      ScoredArrow(value: 10, x: 0.12, y: 0.0),
      ScoredArrow(value: 9, x: 0.10, y: 0.02),
      ScoredArrow(value: 9, x: -0.2, y: -0.2),
      ScoredArrow(value: 8, x: 0.2, y: 0.2),
      ScoredArrow(value: 8, x: 0.0, y: 0.0),
    ]) {
      session = session.addArrow(arrow);
    }

    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: SessionStatsScreen(session: session),
        ),
      ),
    );

    expect(find.text('Grouping — whole session'), findsOneWidget);
    // Centroid ≈ (0.05, 0.003) normalized → 0.5 cm right,
    // vertically on center (below the 1 mm threshold).
    expect(find.text('0.5 cm right'), findsOneWidget);
    // Median 0.6, mean 1.3 (dragged by the wide end's flyers),
    // extreme spread 5.7 cm.
    expect(find.text('0.6 cm'), findsOneWidget);
    expect(find.text('1.3 cm'), findsOneWidget);
    expect(find.text('5.7 cm'), findsOneWidget);
    expect(find.text('End 1'), findsOneWidget);
    expect(find.text('End 2'), findsOneWidget);
    expect(find.textContaining('median 0.2 cm'), findsOneWidget);
  });

  testWidgets('the stats view shows the setup it was shot with', (
    tester,
  ) async {
    var session = ScoringSession.forFreePractice(
      FreePracticeSpec(distanceM: 18, face: face40Single, arrowsPerEnd: 3),
      id: 'equipped',
      startedAt: DateTime(2026, 1, 1),
      equipment: const EquipmentProfile(
        id: 'e1',
        name: 'Target bow',
        type: EquipmentType.recurve,
        specs: EquipmentSpecs(
          bow: BowSpecs(drawWeightLb: 40),
          arrow: ArrowSpecs(shaft: 'X10'),
        ),
      ),
    );
    session = session.addArrow(const ScoredArrow(value: 10, x: 0.1, y: 0));
    session = session.addArrow(const ScoredArrow(value: 9, x: -0.1, y: 0));

    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: SessionStatsScreen(session: session),
        ),
      ),
    );

    // Beyond the profile name: the setup, in the reader's units.
    expect(find.textContaining('with Target bow'), findsOneWidget);
    expect(find.textContaining('40 lb'), findsOneWidget);
    expect(find.textContaining('X10'), findsOneWidget);
  });

  testWidgets('complete sessions open grouping stats from the summary', (
    tester,
  ) async {
    final repo = FakeSessionRepository();
    await repo.syncSession(
      ScoringSession.restore(
        id: 'done',
        startedAt: DateTime(2026, 1, 4),
        round: wa18mRecurve,
        scoringStarted: true,
        arrows: [
          for (var i = 0; i < 60; i++)
            ScoredArrow(value: 10, x: (i % 5) * 0.02, y: 0.01 * (i % 3)),
        ],
      ),
    );

    await pumpApp(tester, repository: repo);
    await tester.pumpAndSettle();

    final tile = find.byKey(const ValueKey('history-done'));
    await tester.scrollUntilVisible(
      tile,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.tap(tile);
    await tester.pumpAndSettle();
    expect(find.text('Round complete'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('open-session-stats')));
    await tester.pumpAndSettle();
    expect(find.text('Grouping — whole session'), findsOneWidget);
    expect(find.text('End 1'), findsOneWidget);
    expect(find.textContaining('median'), findsWidgets);

    // Position data present: the replay is reachable.
    await tester.tap(find.byKey(const ValueKey('open-replay')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('replay-scrubber')), findsOneWidget);
    expect(find.text('Arrow 0 of 60 · End 1'), findsOneWidget);
  });

  testWidgets('the live session menu opens grouping stats', (tester) async {
    await pumpApp(tester);
    await startRound(tester);

    await tester.tap(find.byKey(const ValueKey('end-session-menu')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Grouping stats'));
    await tester.pumpAndSettle();

    expect(find.text('Grouping — whole session'), findsOneWidget);
    // Nothing positioned yet: the view explains instead of showing
    // zeros, and the replay stays out of reach.
    expect(
      find.textContaining('Fewer than two positioned arrows'),
      findsOneWidget,
    );
    expect(find.text('End 1'), findsNothing);
    expect(find.text('Replay session'), findsNothing);
  });
}
