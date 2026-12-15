import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:archery_scorer/db/repository.dart';
import 'package:archery_scorer/domain/equipment.dart';
import 'package:archery_scorer/domain/scoring_session.dart';
import 'package:archery_scorer/main.dart';
import 'package:archery_scorer/ui/session_controller.dart';

/// Timer-free repository for widget tests: drift's real-async
/// internals do not run under flutter_test's fake-async clock, so the
/// UI tests fake persistence (the drift implementation is covered by
/// test/db/repository_test.dart).
class _FakeRepository implements SessionRepository {
  final _equipment = <EquipmentProfile>[];
  final _equipmentController =
      StreamController<List<EquipmentProfile>>.broadcast();
  final _summariesController =
      StreamController<List<SessionSummary>>.broadcast();
  final sessions = <String, ScoringSession>{};

  @override
  Stream<List<EquipmentProfile>> watchEquipment() =>
      _equipmentController.stream;

  @override
  Future<void> upsertEquipment(EquipmentProfile profile) async {
    _equipment.add(profile);
    _equipmentController.add(List.unmodifiable(_equipment));
  }

  @override
  Future<void> syncSession(ScoringSession session) async {
    sessions[session.id] = session;
    _summariesController.add(_summaries());
  }

  @override
  Future<ScoringSession?> loadSession(String id) async => sessions[id];

  @override
  Stream<List<SessionSummary>> watchSessionSummaries() =>
      _summariesController.stream;

  List<SessionSummary> _summaries() => [
    for (final session in sessions.values)
      SessionSummary(
        id: session.id,
        date: DateTime.now(),
        title: session.title,
        total: session.stats.total,
        xCount: session.stats.xCount,
        arrowCount: session.stats.arrowCount,
        roundArrowCount: session.round?.arrowCount,
        scoringStarted: session.scoringStarted,
      ),
  ];
}

Future<void> pumpApp(WidgetTester tester) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [repositoryProvider.overrideWithValue(_FakeRepository())],
      child: const ArcheryScorerApp(),
    ),
  );
}

/// Opens a round from the start screen, optionally with practice ends.
Future<void> startRound(
  WidgetTester tester, {
  bool withPractice = false,
}) async {
  await tester.tap(find.text('WA Indoor 18 m — Recurve'));
  await tester.pumpAndSettle();
  if (!withPractice) {
    await tester.tap(
      find.descendant(
        of: find.byType(SegmentedButton<int>),
        matching: find.text('None'),
      ),
    );
    await tester.pump();
  }
  await tester.tap(find.text('Start'));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('start screen lists rounds and the equipment picker', (
    tester,
  ) async {
    await pumpApp(tester);
    expect(find.text('WA Indoor 18 m — Recurve'), findsOneWidget);
    expect(find.text('WA 720 — Recurve 70 m'), findsOneWidget);
    expect(find.text('None'), findsOneWidget);
  });

  testWidgets('practice ends precede scoring and need an explicit start', (
    tester,
  ) async {
    await pumpApp(tester);
    await startRound(tester, withPractice: true);

    expect(find.text('Practice end 1/2'), findsOneWidget);
    expect(find.text('Begin scoring'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('pad-10')));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('pad-10')));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('pad-9')));
    await tester.pumpAndSettle();

    // Still practice: the boundary is never crossed automatically.
    expect(find.text('Practice end 2/2'), findsOneWidget);

    await tester.tap(find.text('Begin scoring'));
    await tester.pumpAndSettle();
    expect(find.text('Faces changed after practice?'), findsOneWidget);
    await tester.tap(find.text('Changed'));
    await tester.pumpAndSettle();
    expect(find.text('End 1/20'), findsOneWidget);
  });

  testWidgets('score an end with auto-advance and undo', (tester) async {
    await pumpApp(tester);
    await startRound(tester);

    expect(find.text('End 1/20'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('pad-X')));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('pad-10')));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('pad-9')));
    await tester.pumpAndSettle();

    expect(find.text('End 2/20'), findsOneWidget);
    expect(find.text('End 1'), findsOneWidget);

    // Undo crosses back into the just-saved end.
    await tester.tap(find.text('Undo last'));
    await tester.pumpAndSettle();
    expect(find.text('End 1/20'), findsOneWidget);
  });

  testWidgets('completing a round shows the summary', (tester) async {
    await pumpApp(tester);
    await startRound(tester);

    for (var i = 0; i < 60; i++) {
      await tester.tap(find.byKey(const ValueKey('pad-10')));
    }
    await tester.pumpAndSettle();

    expect(find.text('Round complete'), findsOneWidget);
    expect(find.text('600'), findsOneWidget);

    await tester.tap(find.text('New session'));
    await tester.pumpAndSettle();
    expect(find.text('Rounds'), findsOneWidget);
  });

  testWidgets('adding equipment persists and auto-selects', (tester) async {
    await pumpApp(tester);
    await tester.tap(find.byKey(const ValueKey('add-equipment')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('equipment-name')),
      'My recurve',
    );
    await tester.tap(find.byKey(const ValueKey('equipment-save')));
    await tester.pumpAndSettle();

    // Auto-selected in the dropdown after saving.
    expect(find.text('My recurve'), findsOneWidget);
  });

  testWidgets('free practice from the setup sheet', (tester) async {
    await pumpApp(tester);
    // The tile is below the fold on the 800x600 test surface.
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('free-practice-tile')),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('free-practice-tile')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Start'));
    await tester.pumpAndSettle();

    expect(find.text('End 1'), findsOneWidget);
  });

  testWidgets('tap-on-target input scores through the target view', (
    tester,
  ) async {
    await pumpApp(tester);
    await startRound(tester);

    // Switch to target input.
    await tester.tap(find.byKey(const ValueKey('input-mode-toggle')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('target-view')), findsOneWidget);

    // Tap three arrows around the middle spot's center. The exact
    // values are layout-dependent; the precise coordinate→score math
    // is covered by target_face_view_test.dart.
    final rect = tester.getRect(find.byKey(const ValueKey('target-view')));
    await tester.tapAt(rect.center);
    await tester.pump();
    await tester.tapAt(rect.center + const Offset(6, 0));
    await tester.pump();
    await tester.tapAt(rect.center + const Offset(-40, 30));
    await tester.pump();

    // The end auto-advanced (toast with its total).
    expect(find.textContaining('End 1:'), findsOneWidget);
    await tester.pumpAndSettle();
    expect(find.text('End 2/20'), findsOneWidget);

    // The line-breaker toggle exists and flips (target mode only).
    expect(find.byKey(const ValueKey('line-breaker-toggle')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('line-breaker-toggle')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('target-view')), findsOneWidget);

    // Switching back to the pad shows the completed end in the strip.
    await tester.tap(find.byKey(const ValueKey('input-mode-toggle')));
    await tester.pumpAndSettle();
    expect(find.text('End 1'), findsOneWidget);
  });

  testWidgets('ended sessions appear in history and resume', (tester) async {
    await pumpApp(tester);
    await startRound(tester);

    // Score one end of 29.
    await tester.tap(find.byKey(const ValueKey('pad-X')));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('pad-10')));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('pad-9')));
    await tester.pumpAndSettle();

    // End the session via the app bar menu.
    await tester.tap(find.byKey(const ValueKey('end-session-menu')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('End session'));
    await tester.pumpAndSettle();

    // The history tile is below the fold.
    final historyTile = find.textContaining('29 pts · X 1');
    await tester.scrollUntilVisible(
      historyTile,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    expect(historyTile, findsOneWidget);

    // Tapping it resumes the session exactly where it stopped.
    await tester.tap(historyTile);
    await tester.pumpAndSettle();
    expect(find.text('End 2/20'), findsOneWidget);
    expect(find.text('End 1'), findsOneWidget);
  });
}
