import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_symbols_icons/material_symbols_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:upshot/db/repository.dart';
import 'package:upshot/domain/equipment.dart';
import 'package:upshot/domain/equipment_specs.dart';
import 'package:upshot/domain/rounds.dart';
import 'package:upshot/domain/scoring_session.dart';
import 'package:upshot/domain/session.dart';
import 'package:upshot/main.dart';
import 'package:upshot/photos/photo_store.dart';
import 'package:upshot/photos/run_record.dart';
import 'package:upshot/ui/equipment_icon.dart';
import 'package:upshot/ui/magnifier_lens.dart';
import 'package:upshot/ui/new_session_screen.dart';
import 'package:upshot/ui/session_controller.dart';
import 'package:upshot/ui/target_face_view.dart';
import 'package:upshot/ui/wa_colors.dart';

import 'fake_repository.dart';

/// Timer-free repository for widget tests: drift's real-async
/// internals do not run under flutter_test's fake-async clock, so the
/// UI tests fake persistence (the drift implementation is covered by
/// test/db/repository_test.dart).
/// The startup splash holds its floor on fake time; pumpApp
/// settles through it, so callers see the app underneath.
///
/// [extraOverrides] is dynamically typed because Riverpod 3 keeps
/// `Override` unnameable outside its own libraries — callers pass
/// real `overrideWithValue(...)` results.
Future<FakeSessionRepository> pumpApp(
  WidgetTester tester, {
  FakeSessionRepository? repository,
  List<dynamic> extraOverrides = const [],
}) async {
  final repo = repository ?? FakeSessionRepository();
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        repositoryProvider.overrideWithValue(repo),
        ...extraOverrides,
      ],
      child: const ArcheryScorerApp(),
    ),
  );
  await tester.pumpAndSettle();
  return repo;
}

/// Opens a round from the New Session picker. The structural
/// summaries (#138) make tiles taller, so on the small test surface
/// the requested round may be below the fold.
Future<void> openRound(WidgetTester tester, String name) async {
  final round = find.text(name);
  await tester.scrollUntilVisible(
    round,
    200,
    scrollable: find.byType(Scrollable).first,
  );
  await tester.pumpAndSettle();
  await tester.tap(round);
  await tester.pumpAndSettle();
}

/// Opens a round from the home screen, optionally with practice
/// ends and the auto-transition armed (#77).
Future<void> startRound(
  WidgetTester tester, {
  bool withPractice = false,
  bool autoBegin = false,
}) async {
  await tester.tap(find.byKey(const ValueKey('home-new-session')));
  await tester.pumpAndSettle();
  await openRound(tester, 'WA Indoor 18 m — Recurve');
  if (!withPractice) {
    await tester.tap(
      find.descendant(
        of: find.byType(SegmentedButton<int>),
        matching: find.text('None'),
      ),
    );
    await tester.pump();
  }
  if (autoBegin) {
    await tester.ensureVisible(find.byKey(const ValueKey('auto-begin-switch')));
    // Settle the scroll before tapping — one pump leaves the sheet
    // mid-animation and the tap lands off the switch.
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('auto-begin-switch')));
    await tester.pump();
  }
  // The setup sheet scrolls on small surfaces; bring the button
  // into view before tapping.
  await tester.ensureVisible(find.text('Start'));
  await tester.pump();
  await tester.tap(find.text('Start'));
  await tester.pumpAndSettle();
}

/// Ends the live session through the menu and its confirmation (#164),
/// leaving the read-only summary on screen.
Future<void> endSessionFinal(WidgetTester tester) async {
  await tester.tap(find.byKey(const ValueKey('end-session-menu')));
  await tester.pumpAndSettle();
  await tester.tap(find.text('End session'));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(const ValueKey('end-session-confirm')));
  await tester.pumpAndSettle();
}

/// Starts a blank-bale session (#193) from the New Session screen:
/// the seeded defaults — 18 m, the 122 cm bale, ends of 3.
Future<void> startBlankBale(WidgetTester tester) async {
  await tester.tap(find.byKey(const ValueKey('home-new-session')));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(const ValueKey('blank-bale-tile')));
  await tester.pumpAndSettle();
  await tester.ensureVisible(find.text('Start'));
  await tester.pump();
  await tester.tap(find.text('Start'));
  await tester.pumpAndSettle();
}

/// The #132 matrix buckets. Kept here so coordinate-mapping tests can
/// run at the same logical sizes as the emulator probe.
const _matrixBuckets = <String, Size>{
  '360x640': Size(360, 640),
  '360x760': Size(360, 760),
  '360x800': Size(360, 800),
  '360x780': Size(360, 780),
  '384x832': Size(384, 832),
  '393x873': Size(393, 873),
  '408x900': Size(408, 900),
  '411x914': Size(411, 914),
};

/// #61's contract: a lens release at the crosshair persists exactly
/// what a plain tap at that point persists, down to the stored
/// face-space coordinates. Parameterized over the #132 buckets.
Future<void> _expectLensEquivalence(WidgetTester tester) async {
  final repo = await pumpApp(tester);
  await startRound(tester);
  await tester.tap(find.byKey(const ValueKey('input-mode-toggle')));
  await tester.pumpAndSettle();
  final rect = tester.getRect(find.byKey(const ValueKey('target-view')));
  // A point off-center — the movement is the point of the test.
  final point = rect.center + const Offset(4, 42);

  // Session 1: the plain tap.
  await tester.tapAt(point);
  await tester.pumpAndSettle();
  final tapped = repo.sessions.values.single.currentEndArrows.single;

  // Between sessions: end through the menu (a second pumpApp
  // would reuse the container and its live session), then Done
  // back to home. The input mode is an app preference — it
  // survives the switch, no second toggle.
  await endSessionFinal(tester);
  await tester.tap(find.byKey(const ValueKey('ended-done')));
  await tester.pumpAndSettle();
  await startRound(tester);
  await tester.pumpAndSettle();

  // Session 2: press-and-hold away from the point, drag the
  // crosshair onto it, release.
  final gesture = await tester.startGesture(rect.center);
  await tester.pump(const Duration(milliseconds: 600));
  expect(find.byType(MagnifierLens), findsOneWidget);
  await gesture.moveBy(point - rect.center);
  await tester.pump();
  await gesture.up();
  await tester.pumpAndSettle();
  final lensed = repo.sessions.values.last.currentEndArrows.single;

  expect(lensed.value, tapped.value);
  expect(lensed.isX, tapped.isX);
  expect(lensed.spot, tapped.spot);
  // Target-mode arrows are always positioned; a null here is a
  // test failure by construction.
  expect(lensed.x, closeTo(tapped.x!, 1e-9));
  expect(lensed.y, closeTo(tapped.y!, 1e-9));
  expect(lensed.source, ArrowSource.manual);
}

void main() {
  testWidgets('home shows the action cards; setup lists rounds', (
    tester,
  ) async {
    await pumpApp(tester);

    // The home cards.
    expect(find.byKey(const ValueKey('home-new-session')), findsOneWidget);
    expect(find.byKey(const ValueKey('home-manage-equipment')), findsOneWidget);
    expect(find.byKey(const ValueKey('home-stats')), findsOneWidget);

    // One tap deeper: the session setup with its rounds and the
    // equipment picker.
    await tester.tap(find.byKey(const ValueKey('home-new-session')));
    await tester.pumpAndSettle();
    expect(find.text('None'), findsOneWidget);
    // Free practice and blank bale (#193) sit above the catalogue.
    expect(find.text('Free practice'), findsOneWidget);
    expect(find.text('Blank bale'), findsOneWidget);
    // Rounds grouped by venue, not interleaved. The blank-bale tile
    // pushed the indoor group below the fold on the test surface —
    // scroll to it like a user would.
    expect(find.text('Outdoor'), findsOneWidget);
    expect(find.text('WA 720 — Recurve 70 m'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('WA Indoor 18 m — Recurve'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    expect(find.text('WA Indoor 18 m — Recurve'), findsOneWidget);
    expect(find.text('Indoor'), findsOneWidget);
  });

  testWidgets('free practice sits above Rounds at 360x640', (tester) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await pumpApp(tester);

    await tester.tap(find.byKey(const ValueKey('home-new-session')));
    await tester.pumpAndSettle();

    final freePractice = find.byKey(const ValueKey('free-practice-tile'));
    expect(freePractice, findsOneWidget);
    final freeRect = tester.getRect(freePractice);
    expect(freeRect.top, greaterThanOrEqualTo(0));
    expect(freeRect.bottom, lessThanOrEqualTo(640));

    final equipment = tester.getRect(
      find.byKey(const ValueKey('equipment-dropdown')),
    );
    expect(equipment.bottom, lessThanOrEqualTo(freeRect.top));

    final rounds = find.text('Rounds');
    expect(rounds, findsOneWidget);
    expect(freeRect.top, lessThan(tester.getTopLeft(rounds).dy));
  });

  testWidgets('round picker and setup explain the format', (tester) async {
    await pumpApp(tester);

    await tester.tap(find.byKey(const ValueKey('home-new-session')));
    await tester.pumpAndSettle();

    // The picker carries the structural summary.
    expect(
      find.textContaining('12 × 6 = 72 arrows · 70 m · WA 122 cm'),
      findsOneWidget,
    );

    await openRound(tester, 'WA 720 — Recurve 70 m');

    // The setup sheet adds the plain-language explanation.
    expect(find.textContaining('international outdoor 720'), findsOneWidget);
  });

  testWidgets(
    'the home subtitle waits for history, then names the last session',
    (tester) async {
      final controller = StreamController<List<SessionSummary>>.broadcast();
      addTearDown(controller.close);
      await pumpApp(
        tester,
        extraOverrides: [
          sessionSummariesProvider.overrideWith((ref) => controller.stream),
        ],
      );

      // Loading: no subtitle at all — never a flash of the empty text
      // at a shooter whose history is still on its way in.
      expect(
        find.byKey(const ValueKey('home-last-session-subtitle')),
        findsNothing,
      );

      controller.add([
        SessionSummary(
          id: 's1',
          date: DateTime.now().subtract(const Duration(minutes: 5)),
          roundName: 'WA Indoor 18 m — Recurve',
          freeDistanceM: null,
          freeFaceName: null,
          total: 300,
          xCount: 0,
          hasXRing: false,
          arrowCount: 30,
          roundArrowCount: 30,
          scoringStarted: true,
        ),
      ]);
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey('home-last-session-subtitle')),
        findsOneWidget,
      );
      expect(find.text('last session 5 min ago'), findsOneWidget);
    },
  );

  testWidgets('an empty history leaves the app bar to the empty-state card', (
    tester,
  ) async {
    await pumpApp(tester);

    // No subtitle in the app bar — the card below owns the message.
    expect(
      find.byKey(const ValueKey('home-last-session-subtitle')),
      findsNothing,
    );
    expect(find.text('No sessions yet'), findsOneWidget);
    expect(
      find.text('Your scored rounds and practice logs will appear here'),
      findsOneWidget,
    );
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

  testWidgets('the armed transition fires the confirm at the boundary (#77)', (
    tester,
  ) async {
    await pumpApp(tester);
    await startRound(tester, withPractice: true, autoBegin: true);

    // Two configured practice ends of three arrows — the sixth
    // arrow completes the boundary.
    for (var i = 0; i < 6; i++) {
      await tester.tap(find.byKey(const ValueKey('pad-10')));
      await tester.pump();
    }
    await tester.pumpAndSettle();

    // No Begin-scoring tap: the faces-changed confirm fired itself.
    expect(find.text('Faces changed after practice?'), findsOneWidget);
    await tester.tap(find.text('Changed'));
    await tester.pumpAndSettle();
    expect(find.text('End 1/20'), findsOneWidget);
  });

  testWidgets('dismissing the auto-confirm keeps practicing, once (#77)', (
    tester,
  ) async {
    await pumpApp(tester);
    await startRound(tester, withPractice: true, autoBegin: true);

    for (var i = 0; i < 6; i++) {
      await tester.tap(find.byKey(const ValueKey('pad-10')));
      await tester.pump();
    }
    await tester.pumpAndSettle();
    expect(find.text('Faces changed after practice?'), findsOneWidget);

    // The escape hatch: keep practicing — no transition, and the
    // extra end (past the configured count) is what's next.
    await tester.tap(find.text('Keep practicing'));
    await tester.pumpAndSettle();
    expect(find.text('Faces changed after practice?'), findsNothing);
    expect(find.text('Begin scoring'), findsOneWidget);
    expect(find.text('Practice end 3'), findsOneWidget);

    // An extra practice end does not re-fire the confirm — the
    // boundary is the configured count, not "any completed end".
    for (var i = 0; i < 3; i++) {
      await tester.tap(find.byKey(const ValueKey('pad-9')));
      await tester.pump();
    }
    await tester.pumpAndSettle();
    expect(find.text('Faces changed after practice?'), findsNothing);
    expect(find.text('Practice end 4'), findsOneWidget);

    // And the manual path still carries the transition.
    await tester.tap(find.text('Begin scoring'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Same faces'));
    await tester.pumpAndSettle();
    expect(find.text('End 1/20'), findsOneWidget);
  });

  testWidgets('new paper marks from the next end, confirmed', (tester) async {
    final repository = await pumpApp(tester);
    await startRound(tester);

    // One full end shot.
    for (var i = 0; i < 3; i++) {
      await tester.tap(find.byKey(const ValueKey('pad-9')));
      await tester.pump();
    }
    await tester.pumpAndSettle();
    expect(find.text('End 2/20'), findsOneWidget);

    // The session menu offers the action; the dialog confirms it.
    await tester.tap(find.byKey(const ValueKey('end-session-menu')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('New paper from next end'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('confirm-new-paper')));
    await tester.pumpAndSettle();

    // Marker from end 2 (the current, empty end), persisted.
    expect(repository.sessions.values.single.newFaceFromEnd, 1);

    // Cancel keeps nothing.
    await tester.tap(find.byKey(const ValueKey('end-session-menu')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('New paper from next end'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('cancel-new-paper')));
    await tester.pumpAndSettle();
    expect(repository.sessions.values.single.newFaceFromEnd, 1);
  });

  testWidgets('the new-paper action stays out of the practice phase', (
    tester,
  ) async {
    await pumpApp(tester);
    await startRound(tester, withPractice: true);

    await tester.tap(find.byKey(const ValueKey('end-session-menu')));
    await tester.pumpAndSettle();
    expect(find.text('New paper from next end'), findsNothing);
  });

  testWidgets('score an end with auto-advance and undo', (tester) async {
    await pumpApp(tester);
    await startRound(tester);

    expect(find.text('End 1/20'), findsOneWidget);
    // No X key on the 18 m face (#17) — the end is 10, 10, 9.
    await tester.tap(find.byKey(const ValueKey('pad-10')));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('pad-10')));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('pad-9')));
    await tester.pumpAndSettle();

    expect(find.text('End 2/20'), findsOneWidget);
    expect(find.text('End 1'), findsOneWidget);

    // Undo crosses back into the just-saved end.
    await tester.tap(find.byKey(const ValueKey('undo-last')));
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
    // Ending the round lands on home; the rounds live one card
    // deeper now.
    expect(find.byKey(const ValueKey('home-new-session')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('home-new-session')));
    await tester.pumpAndSettle();
    expect(find.text('Rounds'), findsOneWidget);
  });

  group('the round summary ranks against the best stored round (#19)', () {
    /// A completed 18 m round stored under the given id.
    Future<FakeSessionRepository> seedRepo(String id, List<int> values) async {
      final repo = FakeSessionRepository();
      await repo.syncSession(
        ScoringSession.restore(
          id: id,
          startedAt: DateTime(2026, 1, 1),
          round: wa18mRecurve,
          scoringStarted: true,
          arrows: [for (final value in values) ScoredArrow(value: value)],
        ),
      );
      return repo;
    }

    Future<void> shootEnds(WidgetTester tester, List<int> values) async {
      for (final value in values) {
        await tester.tap(find.byKey(ValueKey('pad-$value')));
        await tester.pump();
      }
      await tester.pumpAndSettle();
      expect(find.text('Round complete'), findsOneWidget);
    }

    testWidgets('a better total is a new personal best', (tester) async {
      final repo = await seedRepo('prior', [
        for (var i = 0; i < 59; i++) 10,
        9, // 599
      ]);
      await pumpApp(tester, repository: repo);
      await startRound(tester);
      await shootEnds(tester, [for (var i = 0; i < 60; i++) 10]);

      expect(find.byKey(const ValueKey('personal-best')), findsOneWidget);
      expect(find.text('New personal best'), findsOneWidget);
    });

    testWidgets('an identical round ties — equal by countback', (tester) async {
      final repo = await seedRepo('prior', [for (var i = 0; i < 60; i++) 10]);
      await pumpApp(tester, repository: repo);
      await startRound(tester);
      await shootEnds(tester, [for (var i = 0; i < 60; i++) 10]);

      expect(find.text('Ties your best — equal by countback'), findsOneWidget);
    });

    testWidgets('a tied total with fewer 10s is behind on countback', (
      tester,
    ) async {
      // Both 559 over 60 arrows; the stored round has 20 tens,
      // this one 19 — the short-distance 10 count decides.
      final repo = await seedRepo('prior', [
        for (var i = 0; i < 20; i++) 10,
        for (var i = 0; i < 39; i++) 9,
        8,
      ]);
      await pumpApp(tester, repository: repo);
      await startRound(tester);
      await shootEnds(tester, [
        for (var i = 0; i < 19; i++) 10,
        for (var i = 0; i < 41; i++) 9,
      ]);

      expect(find.text('Ties your best — behind on countback'), findsOneWidget);
    });

    testWidgets('a tied total with more 10s is ahead on countback', (
      tester,
    ) async {
      final repo = await seedRepo('prior', [
        for (var i = 0; i < 19; i++) 10,
        for (var i = 0; i < 41; i++) 9,
      ]);
      await pumpApp(tester, repository: repo);
      await startRound(tester);
      await shootEnds(tester, [
        for (var i = 0; i < 20; i++) 10,
        for (var i = 0; i < 39; i++) 9,
        8,
      ]);

      expect(find.text('Ties your best — ahead on countback'), findsOneWidget);
    });

    testWidgets('a worse total shows the best to beat', (tester) async {
      final repo = await seedRepo('prior', [for (var i = 0; i < 60; i++) 10]);
      await pumpApp(tester, repository: repo);
      await startRound(tester);
      await shootEnds(tester, [for (var i = 0; i < 59; i++) 10, 9]);

      expect(find.text('Personal best 600'), findsOneWidget);
    });
  });

  testWidgets('adding equipment persists and auto-selects', (tester) async {
    await pumpApp(tester);
    await tester.tap(find.byKey(const ValueKey('home-new-session')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('add-equipment')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('equipment-name')),
      'My recurve',
    );
    await tester.tap(find.byKey(const ValueKey('equipment-save')));
    await tester.pumpAndSettle();

    // Auto-selected in the dropdown after saving, with its type icon.
    expect(find.text('My recurve'), findsOneWidget);
    expect(
      find.byWidgetPredicate(
        (widget) =>
            widget is EquipmentTypeIcon && widget.type == EquipmentType.recurve,
      ),
      findsOneWidget,
    );
  });

  testWidgets('every equipment type gets its own icon', (tester) async {
    await pumpApp(tester);
    await tester.tap(find.byKey(const ValueKey('home-new-session')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('add-equipment')));
    await tester.pumpAndSettle();

    // The closed type picker shows the default (recurve) glyph.
    expect(
      find.byWidgetPredicate(
        (widget) =>
            widget is EquipmentTypeIcon && widget.type == EquipmentType.recurve,
      ),
      findsWidgets,
    );
    expect(tester.takeException(), isNull);

    // Open the type menu: every type renders a glyph, and the SVG
    // assets actually load (a missing asset would throw).
    await tester.tap(find.text('Recurve'));
    await tester.pumpAndSettle();
    for (final type in EquipmentType.values) {
      expect(
        find.byWidgetPredicate(
          (widget) => widget is EquipmentTypeIcon && widget.type == type,
        ),
        findsWidgets,
      );
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('free practice from the setup sheet', (tester) async {
    await pumpApp(tester);
    await tester.tap(find.byKey(const ValueKey('home-new-session')));
    await tester.pumpAndSettle();
    // The tile is below the fold on the 800x600 test surface.
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('free-practice-tile')),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('free-practice-tile')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Start'));
    await tester.pump();
    await tester.tap(find.text('Start'));
    await tester.pumpAndSettle();

    expect(find.text('End 1'), findsOneWidget);
  });

  testWidgets('tap-on-target input scores through the target view', (
    tester,
  ) async {
    final repo = await pumpApp(tester);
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

    // Manual input records its provenance (photo recognition will add
    // recognized/corrected).
    final persisted = repo.sessions.values.single;
    expect(
      persisted.currentEndArrows.map((a) => a.source),
      everyElement(ArrowSource.manual),
    );

    // The end completed and is held on screen behind its countdown
    // bar before the panel advances.
    expect(find.text('End 1/20'), findsOneWidget);
    expect(find.byKey(const ValueKey('end-hold-countdown')), findsOneWidget);
    await tester.pumpAndSettle();
    expect(find.text('End 2/20'), findsOneWidget);

    // Switching back to the pad shows the completed end in the strip.
    await tester.tap(find.byKey(const ValueKey('input-mode-toggle')));
    await tester.pumpAndSettle();
    expect(find.text('End 1'), findsOneWidget);
  });

  // #193: blank bale — position-only arrows against a bale with an
  // aiming point, no scoring surfaces anywhere.
  testWidgets('a blank bale session records positions without scores', (
    tester,
  ) async {
    final repo = await pumpApp(tester);
    await startBlankBale(tester);

    // The target is the only input: no pad to switch to, no photo
    // capture (ring recognition has nothing to recognize).
    expect(find.byKey(const ValueKey('target-view')), findsOneWidget);
    expect(find.byKey(const ValueKey('input-mode-toggle')), findsNothing);
    expect(find.byKey(const ValueKey('capture-photo')), findsNothing);
    expect(find.byKey(const ValueKey('pad-10')), findsNothing);

    // Three taps around the aiming point fill the seeded end of 3.
    final rect = tester.getRect(find.byKey(const ValueKey('target-view')));
    await tester.tapAt(rect.center + const Offset(20, 10));
    await tester.pump();
    await tester.tapAt(rect.center + const Offset(-30, 5));
    await tester.pump();
    await tester.tapAt(rect.center + const Offset(5, -25));
    await tester.pumpAndSettle();

    // Every arrow keeps its position and carries no score.
    final persisted = repo.sessions.values.single;
    expect(persisted.arrows, hasLength(3));
    expect(persisted.arrows.map((arrow) => arrow.value), everyElement(0));
    expect(persisted.arrows.every((arrow) => arrow.hasPosition), isTrue);
    expect(
      persisted.arrows.map((arrow) => arrow.source),
      everyElement(ArrowSource.manual),
    );

    // The readout is arrows and group spread, never totals or
    // averages; the slots carry position dots, not notation.
    expect(find.text('Arrows'), findsOneWidget);
    expect(find.text('Spread'), findsOneWidget);
    expect(find.text('Total'), findsNothing);
    expect(find.text('M'), findsNothing);

    // The end filled and advanced behind its countdown hold.
    expect(find.text('End 2'), findsOneWidget);
  });

  // #61: the magnifier lens. The contract is equivalence — a lens
  // release at the crosshair scores exactly what a tap at that
  // position scores, down to the stored face-space point. Two
  // sessions in one app (the end-session menu between them), one
  // tap and one lens-drag to the same spot, must persist the same
  // arrow.
  testWidgets('the lens places exactly where the crosshair lands', (
    tester,
  ) async {
    await _expectLensEquivalence(tester);
  });

  // #132: the same coordinate contract at every matrix bucket. The
  // target view lays out at the bucket's logical size, so this is
  // the check that the lens and tap share one coordinate mapping
  // across the supported range.
  for (final entry in _matrixBuckets.entries) {
    testWidgets('lens coordinate equivalence at ${entry.key}', (tester) async {
      tester.view.physicalSize = entry.value;
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      await _expectLensEquivalence(tester);
    });
  }

  // Device feedback on #61: the framework's 500ms long-press
  // deadline read as lag before the lens appeared. The detector
  // opens at 300ms now — still far beyond a tap's lifetime, so a
  // quick tap never triggers it.
  testWidgets('the lens opens before the framework deadline', (tester) async {
    await pumpApp(tester);
    await startRound(tester);
    await tester.tap(find.byKey(const ValueKey('input-mode-toggle')));
    await tester.pumpAndSettle();
    final rect = tester.getRect(find.byKey(const ValueKey('target-view')));
    final gesture = await tester.startGesture(rect.center);
    // Short of 300ms: still just a finger on the glass.
    await tester.pump(const Duration(milliseconds: 250));
    expect(find.byType(MagnifierLens), findsNothing);
    // Past 300ms, still well short of the framework's 500ms.
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.byType(MagnifierLens), findsOneWidget);
    await gesture.up();
    await tester.pumpAndSettle();
  });

  testWidgets('two arrows on one spot of a triple face score one M', (
    tester,
  ) async {
    await pumpApp(tester);
    await startRound(tester);
    await tester.tap(find.byKey(const ValueKey('input-mode-toggle')));
    await tester.pumpAndSettle();

    // The WA 18 m round shoots a triple face. Two taps into the
    // middle spot's gold put two positioned arrows on one spot —
    // the duplicate-spot rule keeps only the lowest and marks the
    // others M. Exact ring values are layout-dependent; the count
    // of penalized slots is not.
    final rect = tester.getRect(find.byKey(const ValueKey('target-view')));
    await tester.tapAt(rect.center);
    await tester.pump();
    await tester.tapAt(rect.center + const Offset(6, 0));
    await tester.pump();

    expect(find.text('M'), findsOneWidget);
    expect(find.textContaining('was '), findsOneWidget);

    // Undo removes the second arrow and the survivor regains its
    // score: the rule is derived at read time, nothing was
    // overwritten to restore.
    await tester.tap(find.byKey(const ValueKey('undo-last')));
    await tester.pump();
    expect(find.text('M'), findsNothing);
    expect(find.textContaining('was '), findsNothing);

    // Re-shoot and complete the end, all three on the same spot:
    // two penalties, held on screen behind the countdown bar. A
    // plain pump — settling would run the hold's 800 ms to its
    // end and dismiss it.
    await tester.tapAt(rect.center + const Offset(6, 0));
    await tester.pump();
    await tester.tapAt(rect.center + const Offset(-6, 6));
    await tester.pump();
    expect(find.byKey(const ValueKey('end-hold-countdown')), findsOneWidget);
    expect(find.textContaining('was '), findsNWidgets(2));
    await tester.pumpAndSettle();

    // The strip (pad mode) carries the penalized chips — the
    // struck-through originals are the visible cue.
    await tester.tap(find.byKey(const ValueKey('input-mode-toggle')));
    await tester.pumpAndSettle();
    expect(find.text('End 1'), findsOneWidget);
    expect(
      find.byWidgetPredicate(
        (widget) =>
            widget is Text &&
            (widget.style?.decoration?.contains(TextDecoration.lineThrough) ??
                false),
      ),
      findsNWidgets(2),
    );
  });

  // The training-end exemption: free practice stacking arrows on
  // one spot of a triple face is a drill, not a rule violation —
  // once the end carries more arrows than the face has spots,
  // every arrow keeps its score.
  testWidgets('free practice past the spot count keeps every score', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final repo = await pumpApp(tester);

    // Free practice on the seeded triple face, ends of six.
    await tester.tap(find.byKey(const ValueKey('home-new-session')));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('free-practice-tile')),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('free-practice-tile')));
    await tester.pumpAndSettle();
    final slider = find.byKey(const ValueKey('arrows-per-end-slider'));
    await tester.drag(slider, const Offset(400, 0));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Start'));
    await tester.pump();
    await tester.tap(find.text('Start'));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('input-mode-toggle')));
    await tester.pumpAndSettle();

    // Two pairs of taps onto shared spots — four arrows on a
    // three-spot face. Exact ring values are layout-dependent; the
    // absence of penalties is not.
    final rect = tester.getRect(find.byKey(const ValueKey('target-view')));
    await tester.tapAt(rect.center);
    await tester.pump();
    await tester.tapAt(rect.center + const Offset(6, 0));
    await tester.pump();
    await tester.tapAt(rect.center + const Offset(6, 0));
    await tester.pump();
    await tester.tapAt(rect.center);
    await tester.pump();

    expect(find.text('M'), findsNothing);
    expect(find.textContaining('was '), findsNothing);
    expect(repo.sessions.values.single.currentEndArrows, hasLength(4));

    // The fourth arrow was the boundary: behind it, three arrows
    // on one spot of a three-spot face is a competition-shaped end
    // again, and the rule re-arms — derived at read time, like the
    // rule itself, so undo needs no restore. All three taps share
    // one spot, so two of the three score M.
    await tester.tap(find.byKey(const ValueKey('undo-last')));
    await tester.pump();
    expect(find.text('M'), findsNWidgets(2));
    expect(find.textContaining('was '), findsNWidgets(2));
  });

  testWidgets('ended sessions are final and read-only in history', (
    tester,
  ) async {
    final repo = await pumpApp(tester);
    await startRound(tester);

    // Score one end of 29 (10, 10, 9 — no X ring at 18 m, #17).
    await tester.tap(find.byKey(const ValueKey('pad-10')));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('pad-10')));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('pad-9')));
    await tester.pumpAndSettle();

    // Cancel keeps the session live.
    await tester.tap(find.byKey(const ValueKey('end-session-menu')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('End session'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('end-session-cancel')));
    await tester.pumpAndSettle();
    expect(find.text('End 2/20'), findsOneWidget);
    expect(repo.sessions.values.single.ended, isFalse);

    // Confirming ends it for good and opens the read-only summary.
    await endSessionFinal(tester);
    expect(find.text('Session ended'), findsOneWidget);
    expect(find.text('Ended · 1/20 ends'), findsOneWidget);
    expect(find.byKey(const ValueKey('ended-done')), findsOneWidget);
    final ended = repo.sessions.values.single;
    expect(ended.ended, isTrue);
    expect(ended.addArrow(const ScoredArrow(value: 10)).arrows.length, 3);
    expect(ended.undo().arrows.length, 3);

    // Done returns home; the history tile shows the final state.
    await tester.tap(find.byKey(const ValueKey('ended-done')));
    await tester.pumpAndSettle();
    final historyTile = find.textContaining('29 pts');
    await tester.scrollUntilVisible(
      historyTile,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    expect(historyTile, findsOneWidget);
    expect(find.text('Ended · 1/20 ends'), findsOneWidget);

    // Tapping it opens the summary, not a resumable scoring screen.
    await tester.tap(historyTile);
    await tester.pumpAndSettle();
    expect(find.text('Session ended'), findsOneWidget);
    expect(find.text('End 2/20'), findsNothing);
    expect(find.byKey(const ValueKey('ended-done')), findsOneWidget);

    // Back from the read-only summary returns home; it does not
    // resurrect the ended session.
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('home-new-session')), findsOneWidget);
  });

  testWidgets('history flags incomplete rounds but not free practice', (
    tester,
  ) async {
    final repo = FakeSessionRepository();

    // A finished round (60/60) …
    await repo.syncSession(
      ScoringSession.restore(
        id: 'complete',
        startedAt: DateTime(2026, 1, 4),
        round: wa18mRecurve,
        scoringStarted: true,
        arrows: List.filled(60, const ScoredArrow(value: 10)),
      ),
    );
    // … an abandoned one mid-round (18/60) …
    await repo.syncSession(
      ScoringSession.restore(
        id: 'incomplete',
        startedAt: DateTime(2026, 1, 3),
        round: wa18mRecurve,
        scoringStarted: true,
        arrows: List.filled(18, const ScoredArrow(value: 9)),
      ),
    );
    // … one that never left practice (0/60; practice arrows don't
    // count as scoring progress) …
    await repo.syncSession(
      ScoringSession.restore(
        id: 'practice-only',
        startedAt: DateTime(2026, 1, 2),
        round: wa18mRecurve,
        practiceArrows: List.filled(3, const ScoredArrow(value: 10)),
      ),
    );
    // … and open-ended free practice.
    await repo.syncSession(
      ScoringSession.restore(
        id: 'free',
        startedAt: DateTime(2026, 1, 1),
        freeSpec: FreePracticeSpec(distanceM: 18, face: face40Triple),
        scoringStarted: true,
        arrows: List.filled(3, const ScoredArrow(value: 9)),
      ),
    );

    await pumpApp(tester, repository: repo);
    await tester.pumpAndSettle();

    // The history tiles sit at the bottom of the start screen.
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('history-complete')),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();

    // Complete round: the check.
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('history-complete')),
        matching: find.byIcon(Symbols.check_circle_rounded),
      ),
      findsOneWidget,
    );
    // Incomplete round: flagged with its progress, not a bare
    // "resume".
    expect(find.text('Incomplete'), findsOneWidget);
    expect(find.text('18/60 arrows'), findsOneWidget);
    // Practice-only round: flagged as such, zero scoring progress.
    expect(find.text('Practice only'), findsOneWidget);
    expect(find.text('0/60 arrows'), findsOneWidget);
    // Free practice: neutral and resumable — never "incomplete".
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('history-free')),
        matching: find.text('resume'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('history-free')),
        matching: find.text('Incomplete'),
      ),
      findsNothing,
    );
    // The tile names the face, not just the distance (#114): two
    // sessions at 18 m on different faces stay distinct.
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('history-free')),
        matching: find.textContaining('WA 40 cm vertical 3-spot'),
      ),
      findsOneWidget,
    );
  });

  // The first-run hint (#109): one sentence on the empty history
  // tying the action cards to it — sticky-dismissed, and retired
  // by the first session without needing the flag at all.
  testWidgets('the empty history shows the first-run hint once', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    await pumpApp(tester);

    expect(find.byKey(const ValueKey('first-run-hint')), findsOneWidget);
    expect(find.text('No sessions yet'), findsOneWidget);

    // Dismissed, the hint leaves; the quiet empty line stays.
    await tester.ensureVisible(
      find.byKey(const ValueKey('first-run-hint-dismiss')),
    );
    await tester.tap(find.byKey(const ValueKey('first-run-hint-dismiss')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('first-run-hint')), findsNothing);
    expect(find.text('No sessions yet'), findsOneWidget);

    // The dismissal is sticky — a fresh start over the same
    // persisted prefs does not bring the hint back.
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getBool('hints.firstRun'), isTrue);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          repositoryProvider.overrideWithValue(FakeSessionRepository()),
        ],
        child: const ArcheryScorerApp(),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('first-run-hint')), findsNothing);
    expect(find.text('No sessions yet'), findsOneWidget);
  });

  testWidgets('the empty-history hint starts a new session', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await pumpApp(tester);

    await tester.ensureVisible(
      find.byKey(const ValueKey('first-run-hint-action')),
    );
    await tester.tap(find.byKey(const ValueKey('first-run-hint-action')));
    await tester.pumpAndSettle();

    expect(find.byType(NewSessionScreen), findsOneWidget);
  });

  testWidgets('a session in history retires the first-run hint', (
    tester,
  ) async {
    final repo = FakeSessionRepository();
    await repo.syncSession(ScoringSession.forRound(wa18mRecurve, id: 'only'));
    await pumpApp(tester, repository: repo);
    expect(find.byKey(const ValueKey('first-run-hint')), findsNothing);
  });

  testWidgets('the score keypad mirrors the target ring colors', (
    tester,
  ) async {
    final repo = await pumpApp(tester);
    await startRound(tester);

    Color? padColor(String label) => tester
        .widget<FilledButton>(find.byKey(ValueKey('pad-$label')))
        .style
        ?.backgroundColor
        ?.resolve({});

    // Keys wear their ring colors: 10/9 gold, 8/7 red, 6 blue. The
    // 18 m face is a 5-ring 3-spot (#16) with no X ring (#17): the
    // pad offers 10..6 and M only — no X, no 5..1, outside the
    // 6-ring is a miss.
    for (final label in const ['10', '9']) {
      expect(padColor(label), waRingColor(10));
    }
    for (final label in const ['8', '7']) {
      expect(padColor(label), waRingColor(8));
    }
    expect(padColor('6'), waRingColor(6));
    expect(find.byKey(const ValueKey('pad-X')), findsNothing);
    expect(find.byKey(const ValueKey('pad-5')), findsNothing);
    expect(find.byKey(const ValueKey('pad-1')), findsNothing);
    // M is deliberately not red — red is the 8/7 ring here.
    expect(padColor('M'), isNot(waRingColor(8)));

    // Every key scores its value: one tap each, two full ends.
    for (final label in const ['10', '9', '8', '7', '6', 'M']) {
      await tester.tap(find.byKey(ValueKey('pad-$label')));
      await tester.pump();
    }
    await tester.pumpAndSettle();

    final arrows = repo.sessions.values.single.arrows;
    expect(arrows.map((a) => a.value), [10, 9, 8, 7, 6, 0]);
    expect(arrows.first.isX, isFalse);

    // The end-strip chips wear their ring colors (the deferred
    // half of #5): the middle row holds 8, 7 and 6.
    expect(
      (tester.widget<Container>(find.widgetWithText(Container, '7')).decoration
              as BoxDecoration)
          .color,
      waRingColor(7),
    );
  });

  testWidgets('the history row menu opens stats and deletes', (tester) async {
    final repo = FakeSessionRepository();
    var session = ScoringSession.forRound(wa18mRecurve, id: 'menu-1');
    session = session.addArrow(const ScoredArrow(value: 10));
    session = session.addArrow(const ScoredArrow(value: 9));
    session = session.addArrow(const ScoredArrow(value: 8));
    await repo.syncSession(session);

    await pumpApp(tester, repository: repo);
    await tester.pumpAndSettle();

    final menu = find.byKey(const ValueKey('history-menu-menu-1'));
    await tester.scrollUntilVisible(
      menu,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();

    // Grouping stats without resuming the unfinished session.
    await tester.tap(menu);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Grouping stats'));
    await tester.pumpAndSettle();
    expect(find.text('Grouping — whole session'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();

    // Deleting through the visible menu, not just the swipe.
    await tester.tap(find.byKey(const ValueKey('history-menu-menu-1')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();
    expect(find.text('Delete session?'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('delete-confirm')));
    await tester.pumpAndSettle();
    expect(repo.sessions.containsKey('menu-1'), isFalse);
    expect(find.text('No sessions yet'), findsOneWidget);
  });

  testWidgets('a completed end holds before the panel clears', (tester) async {
    await pumpApp(tester);
    await startRound(tester);

    // Score a full end of 29 (10, 10, 9 — no X ring at 18 m, #17).
    await tester.tap(find.byKey(const ValueKey('pad-10')));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('pad-10')));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('pad-9')));
    await tester.pump();

    // The completed end is still on screen — same label, countdown
    // bar running — instead of instantly blank slots.
    expect(find.text('End 1/20'), findsOneWidget);
    expect(find.byKey(const ValueKey('end-hold-countdown')), findsOneWidget);

    // Undo is live during the hold: the mis-tapped arrow comes
    // straight back into the end.
    await tester.tap(find.byKey(const ValueKey('undo-last')));
    await tester.pumpAndSettle();
    expect(find.text('End 1/20'), findsOneWidget);
    expect(find.byKey(const ValueKey('end-hold-countdown')), findsNothing);

    // Re-finish the end and let the hold run out: the next end's
    // blank slots appear only after the countdown.
    await tester.tap(find.byKey(const ValueKey('pad-9')));
    await tester.pump();
    expect(find.byKey(const ValueKey('end-hold-countdown')), findsOneWidget);
    await tester.pumpAndSettle();
    expect(find.text('End 2/20'), findsOneWidget);
    expect(find.byKey(const ValueKey('end-hold-countdown')), findsNothing);
  });

  testWidgets('the countdown does not move the panel below it', (tester) async {
    await pumpApp(tester);
    await startRound(tester);

    // The stats row sits directly below the end panel, so any
    // height change in the panel moves it.
    double statsTop() => tester.getTopLeft(find.text('Total')).dy;
    final before = statsTop();

    // Complete the end; the countdown appears in its reserved slot.
    await tester.tap(find.byKey(const ValueKey('pad-10')));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('pad-10')));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('pad-9')));
    await tester.pump();
    expect(find.byKey(const ValueKey('end-hold-countdown')), findsOneWidget);
    expect(statsTop(), before);

    // The hold expires and the next end's blank slots appear — the
    // panel below must stay exactly where it was.
    await tester.pumpAndSettle();
    expect(find.text('End 2/20'), findsOneWidget);
    expect(find.byKey(const ValueKey('end-hold-countdown')), findsNothing);
    expect(statsTop(), before);
  });

  // #39: a completed end reads like the paper scorecard — the hold
  // shows the arrows high-to-low even though they were entered
  // 9, 10, 7. Undo still pops the arrow that was entered last (the
  // domain test pins that; this pins what the archer sees).
  testWidgets('the held end shows its arrows in scorecard order', (
    tester,
  ) async {
    await pumpApp(tester);
    await startRound(tester);

    await tester.tap(find.byKey(const ValueKey('pad-9')));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('pad-10')));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('pad-7')));
    await tester.pump();
    expect(find.byKey(const ValueKey('end-hold-countdown')), findsOneWidget);

    // The chips row sits above the value pad, so the topmost match
    // per notation is the chip; left-to-right must read 10, 9, 7.
    Offset chipTopLeft(String notation) {
      final finder = find.text(notation);
      var best = tester.getTopLeft(finder.at(0));
      for (var i = 1; i < finder.evaluate().length; i++) {
        final candidate = tester.getTopLeft(finder.at(i));
        if (candidate.dy < best.dy) best = candidate;
      }
      return best;
    }

    expect(chipTopLeft('10').dx, lessThan(chipTopLeft('9').dx));
    expect(chipTopLeft('9').dx, lessThan(chipTopLeft('7').dx));
  });

  testWidgets('the round summary shows the setup it was shot with', (
    tester,
  ) async {
    final repo = FakeSessionRepository();
    await repo.syncSession(
      ScoringSession.restore(
        id: 'equipped-done',
        startedAt: DateTime(2026, 1, 4),
        round: wa18mRecurve,
        scoringStarted: true,
        equipment: const EquipmentProfile(
          id: 'e1',
          name: 'Target bow',
          type: EquipmentType.recurve,
          specs: EquipmentSpecs(
            bow: BowSpecs(drawWeightLb: 40, drawLengthIn: 28.5),
            recurve: RecurveSpecs(riser: 'Hoyt XR'),
          ),
        ),
        arrows: [
          for (var i = 0; i < 60; i++)
            ScoredArrow(value: 10, x: (i % 5) * 0.02, y: 0.01 * (i % 3)),
        ],
      ),
    );

    await pumpApp(tester, repository: repo);
    await tester.pumpAndSettle();

    final tile = find.byKey(const ValueKey('history-equipped-done'));
    await tester.scrollUntilVisible(
      tile,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.tap(tile);
    await tester.pumpAndSettle();
    expect(find.text('Round complete'), findsOneWidget);

    // The name plus the setup it was shot with.
    expect(find.text('with Target bow'), findsOneWidget);
    expect(find.text('40 lb · 28.5 in · Hoyt XR'), findsOneWidget);

    // The summary reads like a scorecard: End 1 at the top.
    expect(
      tester.getTopLeft(find.text('End 1')).dy,
      lessThan(tester.getTopLeft(find.text('End 2')).dy),
    );
  });

  testWidgets('line-breaker is chosen at creation and survives resume', (
    tester,
  ) async {
    final repo = await pumpApp(tester);

    // Start a strict-scoring round.
    await tester.tap(find.byKey(const ValueKey('home-new-session')));
    await tester.pumpAndSettle();
    await openRound(tester, 'WA Indoor 18 m — Recurve');
    await tester.ensureVisible(
      find.byKey(const ValueKey('line-breaker-switch')),
    );
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('line-breaker-switch')));
    await tester.pump();
    await tester.ensureVisible(find.text('Start'));
    await tester.pump();
    await tester.tap(find.text('Start'));
    await tester.pumpAndSettle();

    // The target view scores with the session's rule — and the old
    // titlebar toggle is gone.
    await tester.tap(find.byKey(const ValueKey('input-mode-toggle')));
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<TargetFaceView>(find.byType(TargetFaceView))
          .face
          .lineBreaker,
      isFalse,
    );
    expect(find.byKey(const ValueKey('line-breaker-toggle')), findsNothing);

    // Park with Back and resume: the rule travels with the session.
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(repo.sessions.values.single.lineBreaker, isFalse);

    final tile = find.byKey(
      ValueKey('history-${repo.sessions.values.single.id}'),
    );
    await tester.scrollUntilVisible(
      tile,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.tap(tile);
    await tester.pumpAndSettle();

    // Target input mode survived along with the session.
    expect(
      tester
          .widget<TargetFaceView>(find.byType(TargetFaceView))
          .face
          .lineBreaker,
      isFalse,
    );
  });

  testWidgets('the X ring follows the shooter\'s ruleset, chosen at creation', (
    tester,
  ) async {
    final repo = await pumpApp(tester);

    // An 18 m round with X on — a Vegas-style ruleset on a face WA
    // gives no ring (#17).
    await tester.tap(find.byKey(const ValueKey('home-new-session')));
    await tester.pumpAndSettle();
    await openRound(tester, 'WA Indoor 18 m — Recurve');
    // No practice ends: straight to the scoring pad.
    await tester.tap(
      find.descendant(
        of: find.byType(SegmentedButton<int>),
        matching: find.text('None'),
      ),
    );
    await tester.pump();
    await tester.ensureVisible(find.byKey(const ValueKey('x-ring-switch')));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('x-ring-switch')));
    await tester.pump();
    await tester.ensureVisible(find.text('Start'));
    await tester.pump();
    await tester.tap(find.text('Start'));
    await tester.pumpAndSettle();

    // The pad gained the X key.
    expect(find.byKey(const ValueKey('pad-X')), findsOneWidget);

    // Entering X records a 10-value inner ten.
    await tester.tap(find.byKey(const ValueKey('pad-X')));
    await tester.pumpAndSettle();
    final session = repo.sessions.values.single;
    expect(session.arrows.single.value, 10);
    expect(session.arrows.single.isX, isTrue);

    // Park with Back and resume: the ruleset travels with the
    // session.
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(repo.sessions.values.single.hasXRing, isTrue);

    final tile = find.byKey(
      ValueKey('history-${repo.sessions.values.single.id}'),
    );
    await tester.scrollUntilVisible(
      tile,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.tap(tile);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('pad-X')), findsOneWidget);
  });

  testWidgets('free practice pre-fills with the last setup shot', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    await pumpApp(tester);

    Future<void> openSheet() async {
      await tester.tap(find.byKey(const ValueKey('home-new-session')));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('free-practice-tile')),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('free-practice-tile')));
      await tester.pumpAndSettle();
    }

    // First run: the seeded default, the triangular 3-spot.
    await openSheet();
    expect(find.text('WA 40 cm triangular 3-spot'), findsOneWidget);

    // Shoot a different setup: the 122 cm face.
    await tester.tap(find.text('WA 40 cm triangular 3-spot'));
    await tester.pumpAndSettle();
    // The face list grew with the field faces; the 122 cm item may
    // sit above the menu's scroll window.
    final menuScrollable = find.byType(Scrollable).last;
    final faceItem = find.descendant(
      of: menuScrollable,
      matching: find.text('WA 122 cm (10-zone)', skipOffstage: false),
    );
    await tester.scrollUntilVisible(faceItem, -100, scrollable: menuScrollable);
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(
        of: menuScrollable,
        matching: find.text('WA 122 cm (10-zone)'),
      ),
    );
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Start'));
    await tester.pump();
    await tester.tap(find.text('Start'));
    await tester.pumpAndSettle();

    // Reopen: end for good, Done home, and the sheet pre-fills
    // with the setup just shot.
    await endSessionFinal(tester);
    await tester.tap(find.byKey(const ValueKey('ended-done')));
    await tester.pumpAndSettle();
    await openSheet();
    expect(find.text('WA 122 cm (10-zone)'), findsOneWidget);
  });

  testWidgets('20 cm field practice scores only the lowest arrow', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final repo = await pumpApp(tester);

    await tester.tap(find.byKey(const ValueKey('home-new-session')));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('free-practice-tile')),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('free-practice-tile')));
    await tester.pumpAndSettle();

    // Pick the 20 cm field face from the face dropdown.
    await tester.tap(find.text('WA 40 cm triangular 3-spot'));
    await tester.pumpAndSettle();
    final menuScrollable = find.byType(Scrollable).last;
    final fieldItem = find.descendant(
      of: menuScrollable,
      matching: find.text('WA field 20 cm', skipOffstage: false),
    );
    await tester.scrollUntilVisible(fieldItem, 100, scrollable: menuScrollable);
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(
        of: menuScrollable,
        matching: find.text('WA field 20 cm'),
      ),
    );
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Start'));
    await tester.pump();
    await tester.tap(find.text('Start'));
    await tester.pumpAndSettle();

    // Three arrows on one 20 cm face: Book 4 §9.6.2.2 scores only
    // the lowest (4); the 6 and the 5 are misses.
    for (final key in ['pad-6', 'pad-5', 'pad-4']) {
      await tester.tap(find.byKey(ValueKey(key)));
      await tester.pump();
    }
    await tester.pumpAndSettle();

    final session = repo.sessions.values.single;
    expect(session.freeSpec?.face.id, 'wa-field-20');
    expect(session.completedEndCount, 1);
    expect(session.completedEnds.single.sameFaceLowestOnly, isTrue);
    expect(session.completedEnds.single.total, 4);
    expect(
      [
        for (final arrow in session.completedEnds.single.effectiveArrows)
          arrow.notation,
      ],
      ['M', 'M', '4'],
    );
  });

  testWidgets('free practice ends close on the Next button, at any size', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final repo = await pumpApp(tester);

    Future<void> openSheet() async {
      await tester.tap(find.byKey(const ValueKey('home-new-session')));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('free-practice-tile')),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('free-practice-tile')));
      await tester.pumpAndSettle();
    }

    // The 0 position is the unlimited choice (#106).
    final slider = find.byKey(const ValueKey('arrows-per-end-slider'));
    await openSheet();
    await tester.drag(slider, const Offset(-1000, 0));
    await tester.pumpAndSettle();
    expect(tester.widget<Slider>(slider).value, 0);
    expect(find.text('∞'), findsOneWidget);
    await tester.ensureVisible(find.text('Start'));
    await tester.pump();
    await tester.tap(find.text('Start'));
    await tester.pumpAndSettle();

    // Unlimited: arrows accumulate freely, and Next has nothing
    // to close while the end is empty.
    final next = find.byKey(const ValueKey('next-end'));
    await tester.ensureVisible(next);
    await tester.pump();
    expect(tester.widget<FilledButton>(next).onPressed, isNull);

    // A five-arrow end — blank-bale size, no count ever said so.
    for (var i = 0; i < 5; i++) {
      await tester.tap(find.byKey(const ValueKey('pad-10')));
      await tester.pump();
    }
    await tester.pumpAndSettle();
    await tester.ensureVisible(next);
    await tester.pump();
    await tester.tap(next);
    await tester.pumpAndSettle();

    final session = repo.sessions.values.single;
    expect(session.arrowsPerEnd, isNull);
    expect(session.arrows.length, 5);
    expect(session.freeEndLengths, [5]);
    expect(session.completedEndCount, 1);
    expect(session.currentEndArrows, isEmpty);

    // The next end starts clean and closes at a different size.
    for (var i = 0; i < 2; i++) {
      await tester.tap(find.byKey(const ValueKey('pad-9')));
      await tester.pump();
    }
    await tester.pumpAndSettle();
    await tester.ensureVisible(next);
    await tester.pump();
    await tester.tap(next);
    await tester.pumpAndSettle();
    expect(repo.sessions.values.single.freeEndLengths, [5, 2]);
  });

  // A chosen count keeps the count discipline (#106): the end
  // fills and auto-advances, and no Next button competes with it.
  testWidgets('free practice with a chosen count auto-advances as before', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final repo = await pumpApp(tester);

    await tester.tap(find.byKey(const ValueKey('home-new-session')));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('free-practice-tile')),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('free-practice-tile')));
    await tester.pumpAndSettle();

    // The seeded default is 3 — drag it to 5.
    final slider = find.byKey(const ValueKey('arrows-per-end-slider'));
    await tester.drag(slider, const Offset(400, 0));
    await tester.pumpAndSettle();
    final chosen = tester.widget<Slider>(slider).value.round();
    await tester.ensureVisible(find.text('Start'));
    await tester.pump();
    await tester.tap(find.text('Start'));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('next-end')), findsNothing);
    for (var i = 0; i < chosen; i++) {
      await tester.tap(find.byKey(const ValueKey('pad-10')));
      await tester.pump();
    }
    await tester.pumpAndSettle();

    final session = repo.sessions.values.single;
    expect(session.arrowsPerEnd, chosen);
    expect(session.completedEndCount, 1);
    expect(session.currentEndArrows, isEmpty);
    expect(session.freeEndLengths, isEmpty);
  });

  testWidgets('a Kings of Archery recurve round scores the whole gold as 10', (
    tester,
  ) async {
    final repo = await pumpApp(tester);

    await tester.tap(find.byKey(const ValueKey('home-new-session')));
    await tester.pumpAndSettle();
    // The KOA rounds sit below the fold on the test surface.
    await tester.scrollUntilVisible(
      find.text('Kings of Archery 30 — Recurve'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Kings of Archery 30 — Recurve'));
    await tester.pumpAndSettle();
    // No practice ends.
    await tester.tap(
      find.descendant(
        of: find.byType(SegmentedButton<int>),
        matching: find.text('None'),
      ),
    );
    await tester.pump();
    await tester.ensureVisible(find.text('Start'));
    await tester.pump();
    await tester.tap(find.text('Start'));
    await tester.pumpAndSettle();

    // The pad carries the ruleset: X and 10, but no 9 — the whole
    // gold scores 10 and nothing on the face scores 9.
    expect(find.byKey(const ValueKey('pad-X')), findsOneWidget);
    expect(find.byKey(const ValueKey('pad-10')), findsOneWidget);
    expect(find.byKey(const ValueKey('pad-9')), findsNothing);
    expect(find.byKey(const ValueKey('pad-8')), findsOneWidget);

    // The X toggle rides the face's own ring, on by default here.
    expect(repo.sessions.values.single.hasXRing, isTrue);

    // An X key entry is a 10-value inner ten.
    await tester.tap(find.byKey(const ValueKey('pad-X')));
    await tester.pumpAndSettle();
    final session = repo.sessions.values.single;
    expect(session.arrows.single.value, 10);
    expect(session.arrows.single.isX, isTrue);
  });

  testWidgets('deleting a history session asks, then removes it for good', (
    tester,
  ) async {
    final repo = FakeSessionRepository();
    final photoStore = _RecordingPhotoStore()
      ..stored['photohash'] = Uint8List.fromList([1, 2, 3]);

    var session = ScoringSession.forRound(wa18mRecurve, id: 'doomed');
    session = session.addArrow(const ScoredArrow(value: 10));
    session = session.addArrow(const ScoredArrow(value: 9));
    session = session.addArrow(const ScoredArrow(value: 8));
    await repo.syncSession(session);
    await repo.attachPhotoToEnd(
      endId: 'doomed:s0',
      contentHash: 'photohash',
      capturedAt: DateTime(2026, 1, 1),
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          repositoryProvider.overrideWithValue(repo),
          photoStoreProvider.overrideWithValue(photoStore),
        ],
        child: const ArcheryScorerApp(),
      ),
    );
    await tester.pumpAndSettle();

    final tile = find.byKey(const ValueKey('history-doomed'));
    await tester.scrollUntilVisible(
      tile,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();

    // Swiping asks first.
    await tester.drag(tile, const Offset(-400, 0));
    await tester.pumpAndSettle();
    expect(find.text('Delete session?'), findsOneWidget);

    // Cancelling keeps everything.
    await tester.tap(find.byKey(const ValueKey('delete-cancel')));
    await tester.pumpAndSettle();
    expect(repo.sessions.containsKey('doomed'), isTrue);

    // Confirming removes the rows, the photo reference and the
    // orphaned photo file.
    await tester.drag(tile, const Offset(-400, 0));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('delete-confirm')));
    await tester.pumpAndSettle();

    expect(repo.sessions.containsKey('doomed'), isFalse);
    expect(repo.endPhotos, isEmpty);
    expect(photoStore.deleted, ['photohash']);
    expect(find.text('No sessions yet'), findsOneWidget);
  });

  // #105: the system back gesture parks the live session — home
  // again, the round closed into history, one tap from resume.
  // Scoring is the app's root, so before this there was no route
  // beneath for back to pop: it fell through to the default exit.
  testWidgets('back parks the session and goes home', (tester) async {
    await pumpApp(tester);
    await startRound(tester);

    // One arrow into the first end: the parked session has state
    // to prove the resume found.
    await tester.tap(find.byKey(const ValueKey('pad-10')));
    await tester.pump();

    // The system back gesture, as the platform delivers it.
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();

    // Home again, with the unfinished round in history — the
    // incomplete status, not a resume-must-tap banner. The history
    // sits below the fold; scroll it in.
    expect(find.byKey(const ValueKey('home-new-session')), findsOneWidget);
    expect(find.text('End 1/20'), findsNothing);
    final row = find.text('WA Indoor 18 m — Recurve');
    await tester.scrollUntilVisible(
      row,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    expect(find.text('Incomplete'), findsOneWidget);
    expect(find.text('1/60 arrows'), findsOneWidget);

    // One tap on the history row resumes exactly where it parked.
    await tester.tap(row);
    await tester.pumpAndSettle();
    expect(find.text('End 1/20'), findsOneWidget);

    // The parked arrow is still in the end: undo is armed for it.
    final undo = tester.widget<IconButton>(
      find.byKey(const ValueKey('undo-last')),
    );
    expect(undo.onPressed, isNotNull);
  });
}

/// In-memory PhotoStore that records deletions (the delete flow
/// must clean up orphaned photo files).
class _RecordingPhotoStore implements PhotoStore {
  final stored = <String, Uint8List>{};
  final deleted = <String>[];
  final runRecordsByHash = <String, List<RunRecord>>{};

  @override
  Future<String> put(Uint8List bytes) async {
    final hash = 'hash${stored.length}';
    stored[hash] = bytes;
    return hash;
  }

  @override
  Future<Uint8List?> get(String contentHash) async => stored[contentHash];

  @override
  Future<void> delete(String contentHash) async {
    deleted.add(contentHash);
    stored.remove(contentHash);
    runRecordsByHash.remove(contentHash);
  }

  @override
  Future<void> clear() async {
    stored.clear();
    runRecordsByHash.clear();
  }

  @override
  Future<bool> exists(String contentHash) async =>
      stored.containsKey(contentHash);

  @override
  Future<void> appendRunRecord(String contentHash, RunRecord record) async =>
      runRecordsByHash.putIfAbsent(contentHash, () => []).add(record);

  @override
  Future<List<RunRecord>> runRecords(String contentHash) async =>
      List.of(runRecordsByHash[contentHash] ?? const []);

  @override
  Future<void> replaceRunRecords(
    String contentHash,
    List<RunRecord> records,
  ) async => runRecordsByHash[contentHash] = List.of(records);

  @override
  Future<List<String>> photoHashesWithRunRecords() async =>
      runRecordsByHash.keys.toList();
}
