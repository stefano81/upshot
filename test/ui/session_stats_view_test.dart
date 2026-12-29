import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:upshot/domain/equipment.dart';
import 'package:upshot/domain/equipment_specs.dart';
import 'package:upshot/domain/rounds.dart';
import 'package:upshot/domain/scoring_session.dart';
import 'package:upshot/domain/session.dart';
import 'package:upshot/l10n/delegates.dart';
import 'package:upshot/ui/session_controller.dart';
import 'package:upshot/ui/session_stats_view.dart';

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
      FreePracticeSpec(distanceM: 18, face: face40Single),
      id: 'stats-1',
      startedAt: DateTime(2026, 1, 1),
    );
    // End 1: tight cluster right of center; end 2: wide spread.
    // The face has a 20 cm radius, so 0.05 normalized is 1 cm.
    for (final arrow in const [
      ScoredArrow(value: 10, x: 0.08, y: 0.0),
      ScoredArrow(value: 10, x: 0.12, y: 0.0),
      ScoredArrow(value: 9, x: 0.10, y: 0.02),
    ]) {
      session = session.addArrow(arrow);
    }
    session = session.declareEnd();
    for (final arrow in const [
      ScoredArrow(value: 9, x: -0.2, y: -0.2),
      ScoredArrow(value: 8, x: 0.2, y: 0.2),
      ScoredArrow(value: 8, x: 0.0, y: 0.0),
    ]) {
      session = session.addArrow(arrow);
    }
    session = session.declareEnd();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          repositoryProvider.overrideWithValue(FakeSessionRepository()),
        ],
        child: MaterialApp(
          localizationsDelegates: appLocalizationDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: SessionStatsScreen(session: session),
        ),
      ),
    );

    expect(find.text('Grouping — whole session'), findsOneWidget);
    // Centroid ≈ (0.05, 0.003) normalized → 1.0 cm right,
    // vertically on center (below the 1 mm threshold).
    expect(find.text('1.0 cm right'), findsOneWidget);
    // Median 1.2, mean 2.6 (dragged by the wide end's flyers),
    // extreme spread 11.3 cm.
    expect(find.text('1.2 cm'), findsOneWidget);
    expect(find.text('2.6 cm'), findsOneWidget);
    expect(find.text('11.3 cm'), findsOneWidget);
    // The face section (#78) pushes the per-end rows below the fold
    // on the test surface — scroll to them before expecting.
    await tester.scrollUntilVisible(
      find.text('End 1'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    expect(find.text('End 1'), findsOneWidget);
    expect(find.text('End 2'), findsOneWidget);
    expect(find.textContaining('median 0.4 cm'), findsOneWidget);
  });

  // #56: on a multi-spot face the cross-spot group is face layout,
  // not shooting — the whole-session and per-end groups split per
  // spot, each block labeled. Numbers hand-computed per spot.
  testWidgets('a 3-spot session shows per-spot grouping', (tester) async {
    var session = ScoringSession.forFreePractice(
      FreePracticeSpec(distanceM: 18, face: face40Triple),
      id: 'stats-3',
      startedAt: DateTime(2026, 1, 1),
    );
    // Each spot has a 10 cm radius (#16). End 1 puts two arrows on
    // spot 0 (a duplicate-spot end — grouping reads positions, the
    // penalty is derived elsewhere); end 2 spreads one per spot.
    for (final arrow in const [
      ScoredArrow(value: 10, spot: 0, x: 0.0, y: 0.0),
      ScoredArrow(value: 9, spot: 0, x: 0.1, y: 0.0),
      ScoredArrow(value: 9, spot: 1, x: 0.2, y: 0.2),
    ]) {
      session = session.addArrow(arrow);
    }
    session = session.declareEnd();
    for (final arrow in const [
      ScoredArrow(value: 10, spot: 0, x: 0.2, y: 0.0),
      ScoredArrow(value: 8, spot: 1, x: 0.2, y: 0.6),
      ScoredArrow(value: 8, spot: 2),
    ]) {
      session = session.addArrow(arrow);
    }
    session = session.declareEnd();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          repositoryProvider.overrideWithValue(FakeSessionRepository()),
        ],
        child: MaterialApp(
          localizationsDelegates: appLocalizationDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: SessionStatsScreen(session: session),
        ),
      ),
    );

    // The face section (#78) pushes the grouping rows below the
    // fold on the test surface — scroll to them first.
    await tester.scrollUntilVisible(
      find.text('Spot 1'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();

    // Whole session, per spot: spot 0's three arrows sit at
    // (0,0), (0.1,0), (0.2,0) — median radius 1.0 cm, mean 0.7 cm,
    // spread 2.0 cm, center 1.0 cm right. Spot 1's two arrows sit
    // at (0.2,0.2) and (0.2,0.6) — median radius 2.0 cm, spread
    // 4.0 cm, center 2.0 cm right · 4.0 cm low. Spot 2 has one
    // positioned arrow: no block at all.
    expect(find.text('Spot 1'), findsOneWidget);
    expect(find.text('Spot 2'), findsOneWidget);
    expect(find.text('Spot 3'), findsNothing);
    expect(find.text('1.0 cm'), findsOneWidget);
    expect(find.text('0.7 cm'), findsOneWidget);
    // Spot 0's spread and spot 1's median and mean all read 2.0 cm.
    expect(find.text('2.0 cm'), findsNWidgets(3));
    expect(find.text('4.0 cm'), findsOneWidget);
    expect(find.textContaining('4.0 cm low'), findsOneWidget);

    // Per end: end 1's spot-0 pair groups (median 0.5 cm, spread
    // 1.0 cm); end 2 has one arrow per spot — the quiet dash.
    await tester.scrollUntilVisible(
      find.text('End 1'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('median 0.5 cm'), findsOneWidget);
    expect(find.text('—'), findsOneWidget);
    expect(find.text('End 1'), findsOneWidget);
    expect(find.text('End 2'), findsOneWidget);
  });

  testWidgets('the stats view shows the setup it was shot with', (
    tester,
  ) async {
    var session = ScoringSession.forFreePractice(
      FreePracticeSpec(distanceM: 18, face: face40Single),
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
        overrides: [
          repositoryProvider.overrideWithValue(FakeSessionRepository()),
        ],
        child: MaterialApp(
          localizationsDelegates: appLocalizationDelegates,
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
    await tester.scrollUntilVisible(
      find.text('End 1'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    expect(find.text('End 1'), findsOneWidget);
    expect(find.textContaining('median'), findsWidgets);

    // Position data present: the replay is reachable — above the
    // scrolled-to per-end rows, so scroll back up (negative delta)
    // to it.
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('open-replay')),
      -200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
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

  // #78: the face section reads the impacts three ways — the
  // familiar points, the per-spot grouping circles, and the kernel
  // density field on a neutralized face.
  testWidgets('the face section offers points, grouping, and density', (
    tester,
  ) async {
    var session = ScoringSession.forFreePractice(
      FreePracticeSpec(distanceM: 18, face: face40Single),
      id: 'views',
      startedAt: DateTime(2026, 1, 1),
    );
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
        overrides: [
          repositoryProvider.overrideWithValue(FakeSessionRepository()),
        ],
        child: MaterialApp(
          localizationsDelegates: appLocalizationDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: SessionStatsScreen(session: session),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Default: the familiar marker face.
    expect(find.byKey(const ValueKey('stats-face-view')), findsOneWidget);
    expect(find.byKey(const ValueKey('target-view')), findsOneWidget);
    expect(find.byKey(const ValueKey('impact-density-view')), findsNothing);

    // Density: the neutralized face with the kernel field — the
    // async image decode lands within a settle.
    await tester.tap(find.text('Density'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('impact-density-view')), findsOneWidget);

    // Grouping: back to the face view, now with the per-spot
    // circles.
    await tester.tap(find.text('Grouping'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('target-view')), findsOneWidget);
    expect(find.byKey(const ValueKey('impact-density-view')), findsNothing);
  });

  testWidgets('a position-less session shows no face section', (tester) async {
    var session = ScoringSession.forFreePractice(
      FreePracticeSpec(distanceM: 18, face: face40Single),
      id: 'manual',
      startedAt: DateTime(2026, 1, 1),
    );
    session = session.addArrow(const ScoredArrow(value: 10));
    session = session.addArrow(const ScoredArrow(value: 9));

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          repositoryProvider.overrideWithValue(FakeSessionRepository()),
        ],
        child: MaterialApp(
          localizationsDelegates: appLocalizationDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: SessionStatsScreen(session: session),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('stats-face-view')), findsNothing);
    expect(
      find.textContaining('Fewer than two positioned arrows'),
      findsOneWidget,
    );
  });

  // Small-n honesty: below the kernel threshold the density view
  // renders the spot's points on the neutralized face — never a
  // kernel costume for three arrows.
  testWidgets('the density view falls back to points under the threshold', (
    tester,
  ) async {
    var session = ScoringSession.forFreePractice(
      FreePracticeSpec(distanceM: 18, face: face40Single),
      id: 'small-n',
      startedAt: DateTime(2026, 1, 1),
    );
    for (final arrow in const [
      ScoredArrow(value: 10, x: 0.0, y: 0.0),
      ScoredArrow(value: 9, x: 0.1, y: 0.0),
      ScoredArrow(value: 8, x: 0.0, y: 0.1),
    ]) {
      session = session.addArrow(arrow);
    }

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          repositoryProvider.overrideWithValue(FakeSessionRepository()),
        ],
        child: MaterialApp(
          localizationsDelegates: appLocalizationDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: SessionStatsScreen(session: session),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Density'));
    await tester.pumpAndSettle();
    // The view renders (no density image, no hang) — the fallback
    // is per-spot, inside the same painter.
    expect(find.byKey(const ValueKey('impact-density-view')), findsOneWidget);
  });

  testWidgets('a multi-segment session shows per-segment sections', (
    tester,
  ) async {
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
    var session = ScoringSession.forRound(multi, id: 'multi-stats');
    for (var i = 0; i < 6; i++) {
      session = session.addArrow(const ScoredArrow(value: 10));
    }
    for (var i = 0; i < 4; i++) {
      session = session.addArrow(const ScoredArrow(value: 8));
    }

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          repositoryProvider.overrideWithValue(FakeSessionRepository()),
        ],
        child: MaterialApp(
          localizationsDelegates: appLocalizationDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: SessionStatsScreen(session: session),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('segment-stats-0')), findsOneWidget);
    expect(find.byKey(const ValueKey('segment-stats-1')), findsOneWidget);
    expect(find.textContaining('WA 122 cm (10-zone) · 70 m'), findsOneWidget);
    expect(find.textContaining('WA 80 cm (10-zone) · 50 m'), findsOneWidget);
    expect(find.textContaining('60 pts'), findsOneWidget);
    expect(find.textContaining('32 pts'), findsOneWidget);
  });
}
