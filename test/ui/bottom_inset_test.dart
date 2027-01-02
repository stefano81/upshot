import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:upshot/domain/session_reflection.dart';
import 'package:upshot/l10n/delegates.dart';
import 'package:upshot/ui/session_controller.dart';
import 'package:upshot/ui/session_reflection_screen.dart';
import 'package:upshot/ui/system_insets.dart';

import 'fake_repository.dart';
import 'scoring_flow_test.dart' show openRound, pumpApp, startRound;

const _navigationBarHeight = 48.0;
const _testSurface = Size(360, 640);

/// Simulates Android three-button navigation on an edge-to-edge window.
void _useThreeButtonNavigation(WidgetTester tester) {
  tester.view.physicalSize = _testSurface;
  tester.view.devicePixelRatio = 1.0;
  tester.view.padding = const FakeViewPadding(bottom: _navigationBarHeight);
  tester.view.viewPadding = const FakeViewPadding(bottom: _navigationBarHeight);
  addTearDown(tester.view.reset);
}

double _safeBottom(WidgetTester tester) =>
    tester.view.physicalSize.height / tester.view.devicePixelRatio -
    _navigationBarHeight;

/// Brings [target] into view and scrolls its nearest scrollable to the end,
/// where a bottom-inset regression would leave it under the system bar.
Future<void> _scrollToEnd(
  WidgetTester tester,
  Finder target, {
  Finder? scrollable,
}) async {
  final scrollableFinder =
      scrollable ??
      find.ancestor(of: target, matching: find.byType(Scrollable)).first;
  await tester.scrollUntilVisible(target, 200, scrollable: scrollableFinder);
  await tester.pumpAndSettle();
  final position = tester.state<ScrollableState>(scrollableFinder).position;
  position.jumpTo(position.maxScrollExtent);
  await tester.pumpAndSettle();
}

void _expectClearsNavigationBar(WidgetTester tester, Finder target) {
  expect(tester.getRect(target).bottom, lessThanOrEqualTo(_safeBottom(tester)));
}

void main() {
  testWidgets('withSystemBottomInset adds the bottom system inset', (
    tester,
  ) async {
    late EdgeInsets resolved;
    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(
          padding: EdgeInsets.only(bottom: _navigationBarHeight),
        ),
        child: Builder(
          builder: (context) {
            resolved = withSystemBottomInset(context, const EdgeInsets.all(16));
            return const SizedBox.shrink();
          },
        ),
      ),
    );

    expect(resolved, const EdgeInsets.fromLTRB(16, 16, 16, 64));
  });

  testWidgets('the session-setup list clears a three-button bar', (
    tester,
  ) async {
    _useThreeButtonNavigation(tester);
    await pumpApp(tester);
    await tester.tap(find.byKey(const ValueKey('home-new-session')));
    await tester.pumpAndSettle();

    final lastRound = find.text('Kings of Archery 30 — Compound');
    await _scrollToEnd(
      tester,
      lastRound,
      scrollable: find.byType(Scrollable).first,
    );
    expect(lastRound, findsOneWidget);
    final lastTile = find.ancestor(
      of: lastRound,
      matching: find.byType(ListTile),
    );
    _expectClearsNavigationBar(tester, lastTile);
  });

  testWidgets('round setup Start clears a three-button navigation bar', (
    tester,
  ) async {
    _useThreeButtonNavigation(tester);
    await pumpApp(tester);
    await tester.tap(find.byKey(const ValueKey('home-new-session')));
    await tester.pumpAndSettle();
    await openRound(tester, 'WA Indoor 18 m — Recurve');

    final start = find.widgetWithText(FilledButton, 'Start');
    expect(start, findsOneWidget);
    await _scrollToEnd(tester, start);
    _expectClearsNavigationBar(tester, start);
  });

  testWidgets('free-practice Start clears a three-button navigation bar', (
    tester,
  ) async {
    _useThreeButtonNavigation(tester);
    await pumpApp(tester);
    await tester.tap(find.byKey(const ValueKey('home-new-session')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('free-practice-tile')));
    await tester.pumpAndSettle();

    final start = find.widgetWithText(FilledButton, 'Start');
    expect(start, findsOneWidget);
    await _scrollToEnd(tester, start);
    _expectClearsNavigationBar(tester, start);
  });

  testWidgets('blank-bale Start clears a three-button navigation bar', (
    tester,
  ) async {
    _useThreeButtonNavigation(tester);
    await pumpApp(tester);
    await tester.tap(find.byKey(const ValueKey('home-new-session')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('blank-bale-tile')));
    await tester.pumpAndSettle();

    final start = find.widgetWithText(FilledButton, 'Start');
    expect(start, findsOneWidget);
    await _scrollToEnd(tester, start);
    _expectClearsNavigationBar(tester, start);
  });

  testWidgets('photo sheet actions clear a three-button navigation bar', (
    tester,
  ) async {
    _useThreeButtonNavigation(tester);
    await pumpApp(tester);
    await startRound(tester);

    await tester.tap(find.byKey(const ValueKey('capture-photo')));
    await tester.pumpAndSettle();

    final lastAction = find.byKey(const ValueKey('pick-photo'));
    expect(lastAction, findsOneWidget);
    _expectClearsNavigationBar(tester, lastAction);
  });

  testWidgets('reflection summary content clears a three-button bar', (
    tester,
  ) async {
    _useThreeButtonNavigation(tester);
    final repo = FakeSessionRepository();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [repositoryProvider.overrideWithValue(repo)],
        child: MaterialApp(
          localizationsDelegates: appLocalizationDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const Scaffold(body: SessionReflectionCard(sessionId: 's1')),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await repo.saveSessionReflection(
      SessionReflection(
        sessionId: 's1',
        feeling: ReflectionFeeling.great,
        fitness: ReflectionFitness.high,
        mainFocus: ReflectionFocus.technique,
        notes: 'Good session overall',
        createdAt: DateTime(2027),
        modifiedAt: DateTime(2027),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Session Reflection'));
    await tester.pumpAndSettle();

    final lastContent = find.text('Good session overall');
    expect(lastContent, findsOneWidget);
    await _scrollToEnd(tester, lastContent);
    _expectClearsNavigationBar(tester, lastContent);
  });
}
