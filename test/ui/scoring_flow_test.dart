import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:archery_scorer/main.dart';

Future<void> pumpApp(WidgetTester tester) async {
  await tester.pumpWidget(const ProviderScope(child: ArcheryScorerApp()));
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
    expect(find.text('Free practice'), findsOneWidget);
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
}
