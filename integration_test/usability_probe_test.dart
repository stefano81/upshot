/// Emulator usability probe for #132: renders the real app at each
/// common Android logical resolution and reports text-rendering
/// defects as JSON on stdout. No screenshots — the reviewer is not
/// multimodal.
///
/// Run:
///   flutter test integration_test/usability_probe_test.dart -d emulator-5554
///
/// Summarize the output:
///   python3 tool/usability/parse_usability.py debug_out/usability_run.log
///
/// The probe is a study harness, not part of the unit test suite:
/// `flutter test` does not pick up integration_test/.
library;

import 'dart:async' show unawaited;
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:upshot/domain/equipment.dart';
import 'package:upshot/domain/equipment_specs.dart';
import 'package:upshot/domain/rounds.dart';
import 'package:upshot/domain/scoring.dart';
import 'package:upshot/domain/scoring_session.dart';
import 'package:upshot/domain/session.dart';
import 'package:upshot/domain/target_face.dart';
import 'package:upshot/main.dart';
import 'package:upshot/ui/session_controller.dart';

import '../test/ui/fake_repository.dart';
import 'text_scan.dart';

class _Bucket {
  const _Bucket(this.name, this.width, this.height, this.dpr);
  final String name;
  final double width;
  final double height;
  final double dpr;
}

const _buckets = [
  _Bucket('360x640', 360, 640, 2.0),
  _Bucket('360x760', 360, 760, 3.0),
  _Bucket('360x800', 360, 800, 2.0),
  _Bucket('360x780', 360, 780, 3.0),
  _Bucket('384x832', 384, 832, 2.8125),
  _Bucket('393x873', 393, 873, 2.75),
  _Bucket('408x900', 408, 900, 3.0),
  _Bucket('411x914', 411, 914, 2.625),
];

const _recurve = EquipmentProfile(
  id: 'bow-recurve',
  name: 'Target recurve',
  type: EquipmentType.recurve,
  specs: EquipmentSpecs(
    bow: BowSpecs(drawWeightLb: 40.5, drawLengthIn: 28.5),
    arrow: ArrowSpecs(shaft: 'Carbon target shaft', spine: 410),
    notes: 'Tuned after the last limb change.',
  ),
);

ScoredArrow _arrowOn(TargetFace face, int spot, double x, double y) {
  final score = scoreArrow(face, x, y);
  return ScoredArrow(
    value: score.value,
    isX: score.isX,
    spot: spot,
    x: x,
    y: y,
  );
}

ScoringSession _seedSession() {
  var session = ScoringSession.forFreePractice(
    const FreePracticeSpec(distanceM: 18, face: face40TripleTriangle),
    id: 'seed-tri',
    equipment: _recurve,
    startedAt: DateTime(2026, 12, 1),
  );
  for (var end = 0; end < 10; end++) {
    for (var arrow = 0; arrow < 3; arrow++) {
      session = session.addArrow(
        _arrowOn(
          face40TripleTriangle,
          arrow,
          0.05 * (arrow - 1) + 0.01 * end,
          0.04 * (end % 3) - 0.03 * arrow,
        ),
      );
    }
  }
  return session;
}

Future<void> _settle(
  WidgetTester tester, {
  Duration step = const Duration(milliseconds: 250),
  int rounds = 40,
}) async {
  for (var i = 0; i < rounds; i++) {
    await tester.pump(step);
    if (!tester.binding.hasScheduledFrame) break;
  }
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  for (final textScale in const [1.0, 1.3]) {
    for (final bucket in _buckets) {
      testWidgets('usability ${bucket.name} @$textScale', (tester) async {
        final errors = <String>[];
        final previousOnError = FlutterError.onError;
        FlutterError.onError = (details) {
          final message = details.exceptionAsString();
          errors.add(message.split('\n').first);
          // Layout overflows are probe findings; let the run continue.
          // Anything else (including test failures) must stay visible.
          if (!message.contains('overflowed')) {
            previousOnError?.call(details);
          }
        };
        addTearDown(() => FlutterError.onError = previousOnError);

        tester.view.devicePixelRatio = bucket.dpr;
        tester.view.physicalSize = Size(
          bucket.width * bucket.dpr,
          bucket.height * bucket.dpr,
        );
        tester.view.padding = FakeViewPadding(top: 24 * bucket.dpr);
        tester.view.viewPadding = FakeViewPadding(top: 24 * bucket.dpr);
        tester.binding.platformDispatcher.textScaleFactorTestValue = textScale;
        addTearDown(tester.view.reset);
        addTearDown(
          tester.binding.platformDispatcher.clearTextScaleFactorTestValue,
        );

        final repository = FakeSessionRepository();
        unawaited(repository.upsertEquipment(_recurve));
        repository.sessions['seed-tri'] = _seedSession();

        await tester.pumpWidget(
          ProviderScope(
            overrides: [repositoryProvider.overrideWithValue(repository)],
            child: const ArcheryScorerApp(),
          ),
        );
        // The splash floor is a real wall-clock timer; let it fire.
        await Future<void>.delayed(const Duration(milliseconds: 1600));
        await tester.pump();
        await _settle(tester, rounds: 60);

        final issues = <String, Map<String, String>>{};

        void scan(String screen) {
          for (final issue in scanVisibleText(tester.binding.rootElement!)) {
            final key = '$screen|${issue.kind}|${issue.text}|${issue.detail}';
            issues[key] = {'screen': screen, ...issue.toJson()};
          }
        }

        Future<void> scanWithScroll(String screen) async {
          scan(screen);
          ScrollableState? primary;
          for (final element in find.byType(Scrollable).evaluate()) {
            final state = element is StatefulElement ? element.state : null;
            if (state is ScrollableState &&
                state.axisDirection == AxisDirection.down &&
                state.position.hasPixels &&
                state.position.maxScrollExtent > 0 &&
                (primary == null ||
                    state.position.maxScrollExtent >
                        primary.position.maxScrollExtent)) {
              primary = state;
            }
          }
          if (primary != null) {
            primary.position.jumpTo(primary.position.maxScrollExtent);
            await tester.pump();
            scan('$screen [bottom]');
            primary.position.jumpTo(0);
            await tester.pump();
          }
        }

        final media = MediaQuery.of(
          tester.element(find.byType(MaterialApp).first),
        );
        final reportedSize =
            '${media.size.width.toStringAsFixed(1)}x'
            '${media.size.height.toStringAsFixed(1)}';

        // Home with a seeded history entry.
        await scanWithScroll('home');

        // New-session sheet, top and bottom.
        await tester.tap(find.byKey(const ValueKey('home-new-session')));
        await Future<void>.delayed(const Duration(milliseconds: 600));
        await tester.pump();
        await _settle(tester);
        await scanWithScroll('new-session');
        await tester.scrollUntilVisible(
          find.byKey(const ValueKey('free-practice-tile')),
          300,
          scrollable: find.byType(Scrollable).last,
        );
        await tester.pump();
        scan('new-session [free-practice]');
        await tester.pageBack();
        await _settle(tester);

        // Equipment manager.
        await tester.tap(find.byKey(const ValueKey('home-manage-equipment')));
        await _settle(tester);
        await scanWithScroll('equipment');
        await tester.pageBack();
        await _settle(tester);

        // Stats.
        await tester.tap(find.byKey(const ValueKey('home-stats')));
        await _settle(tester);
        await scanWithScroll('stats');
        await tester.pageBack();
        await _settle(tester);

        // Settings, top and bottom.
        await tester.tap(find.byKey(const ValueKey('open-settings')));
        await _settle(tester);
        await scanWithScroll('settings');
        await tester.scrollUntilVisible(
          find.byKey(const ValueKey('developer-mode-toggle')),
          300,
          scrollable: find.byType(Scrollable).last,
        );
        await tester.pump();
        scan('settings [developer]');
        await tester.pageBack();
        await _settle(tester);

        // Start a free-practice session and exercise pad, face and lens.
        await tester.tap(find.byKey(const ValueKey('home-new-session')));
        await _settle(tester);
        await tester.scrollUntilVisible(
          find.byKey(const ValueKey('free-practice-tile')),
          300,
          scrollable: find.byType(Scrollable).last,
        );
        await tester.pump();
        await tester.tap(find.byKey(const ValueKey('free-practice-tile')));
        await _settle(tester);
        await tester.tap(find.byType(DropdownButton<TargetFace>));
        await _settle(tester, rounds: 4);
        await tester.tap(find.text('WA 40 cm (10-zone)').last);
        await _settle(tester, rounds: 4);
        await tester.ensureVisible(find.text('Start'));
        await tester.pump();
        await tester.tap(find.text('Start'));
        await _settle(tester);
        await scanWithScroll('scoring-pad');

        await tester.tap(find.byKey(const ValueKey('input-mode-toggle')));
        await _settle(tester, rounds: 4);
        if (find.byKey(const ValueKey('target-view')).evaluate().isEmpty) {
          await tester.tap(find.byKey(const ValueKey('input-mode-toggle')));
          await _settle(tester, rounds: 4);
        }
        await scanWithScroll('scoring-face');

        final face = tester.getRect(find.byKey(const ValueKey('target-view')));
        final gesture = await tester.startGesture(face.center);
        await tester.pump(const Duration(milliseconds: 700));
        scan('scoring-lens');
        await gesture.up();
        await _settle(tester, rounds: 4);

        await tester.tap(find.byKey(const ValueKey('end-session-menu')));
        await _settle(tester, rounds: 4);
        await tester.tap(find.text('End session'));
        await _settle(tester, rounds: 4);
        await tester.tap(find.byKey(const ValueKey('end-session-confirm')));
        await _settle(tester);
        await tester.tap(find.byKey(const ValueKey('ended-done')));
        await _settle(tester);

        // The longest face name in the scoring app bar.
        await tester.tap(find.byKey(const ValueKey('home-new-session')));
        await _settle(tester);
        await tester.scrollUntilVisible(
          find.byKey(const ValueKey('free-practice-tile')),
          300,
          scrollable: find.byType(Scrollable).last,
        );
        await tester.pump();
        await tester.tap(find.byKey(const ValueKey('free-practice-tile')));
        await _settle(tester);
        await tester.tap(find.byType(DropdownButton<TargetFace>));
        await _settle(tester, rounds: 4);
        await tester.tap(find.text('WA 40 cm triangular 3-spot').last);
        await _settle(tester, rounds: 4);
        await tester.ensureVisible(find.text('Start'));
        await tester.pump();
        await tester.tap(find.text('Start'));
        await _settle(tester);
        scan('scoring-triangular');
        await tester.tap(find.byKey(const ValueKey('end-session-menu')));
        await _settle(tester, rounds: 4);
        await tester.tap(find.text('End session'));
        await _settle(tester, rounds: 4);
        await tester.tap(find.byKey(const ValueKey('end-session-confirm')));
        await _settle(tester);
        await tester.tap(find.byKey(const ValueKey('ended-done')));
        await _settle(tester);

        // Seeded session: grouping stats and replay.
        await tester.scrollUntilVisible(
          find.byKey(const ValueKey('history-seed-tri')),
          300,
          scrollable: find.byType(Scrollable).last,
        );
        await tester.pump();
        await tester.tap(find.byKey(const ValueKey('history-seed-tri')));
        await _settle(tester);
        await tester.tap(find.byKey(const ValueKey('end-session-menu')));
        await _settle(tester, rounds: 4);
        await tester.tap(find.text('Grouping stats').last);
        await _settle(tester);
        await scanWithScroll('grouping-stats');
        await tester.scrollUntilVisible(
          find.byKey(const ValueKey('open-replay')),
          300,
          scrollable: find.byType(Scrollable).last,
        );
        await tester.pump();
        await tester.tap(find.byKey(const ValueKey('open-replay')));
        await _settle(tester);
        await scanWithScroll('replay');
        await tester.pageBack();
        await _settle(tester);
        await tester.pageBack();
        await _settle(tester);
        await tester.tap(find.byKey(const ValueKey('end-session-menu')));
        await _settle(tester, rounds: 4);
        await tester.tap(find.text('End session'));
        await _settle(tester, rounds: 4);
        await tester.tap(find.byKey(const ValueKey('end-session-confirm')));
        await _settle(tester);
        await tester.tap(find.byKey(const ValueKey('ended-done')));
        await _settle(tester);

        // Restore before the binding's end-of-test check; the
        // addTearDown above only covers failure paths.
        FlutterError.onError = previousOnError;

        // ignore: avoid_print
        print(
          'USABILITY_RESULT ${jsonEncode({'bucket': bucket.name, 'textScale': textScale, 'reportedLogicalSize': reportedSize, 'errors': errors, 'issues': issues.values.toList()})}',
        );
      });
    }
  }
}
