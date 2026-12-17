import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:archery_scorer/ui/settings_controller.dart';
import 'package:archery_scorer/ui/settings_screen.dart';

Widget _harness() =>
    ProviderScope(child: const MaterialApp(home: SettingsScreen()));

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('shows both settings with their defaults', (tester) async {
    await tester.pumpWidget(_harness());
    await tester.pumpAndSettle();

    expect(find.text('Recognition engine'), findsOneWidget);
    expect(find.text('Face calibration'), findsOneWidget);
    // Defaults: peak engine, manual calibration, imperial units.
    final engineButton = tester
        .widget<SegmentedButton<RecognitionEngineChoice>>(
          find.byKey(const ValueKey('engine-choice')),
        );
    expect(engineButton.selected, {RecognitionEngineChoice.peak});
    final calibrationButton = tester.widget<SegmentedButton<CalibrationMode>>(
      find.byKey(const ValueKey('calibration-choice')),
    );
    expect(calibrationButton.selected, {CalibrationMode.manual});
    final unitsButton = tester.widget<SegmentedButton<UnitSystem>>(
      find.byKey(const ValueKey('unit-system-choice')),
    );
    expect(unitsButton.selected, {UnitSystem.imperial});
    // Developer mode defaults on in debug builds (tests run debug),
    // which also reveals the threshold sliders.
    expect(find.text('Developer mode'), findsWidgets);
    expect(
      tester
          .widget<SwitchListTile>(
            find.byKey(const ValueKey('developer-mode-toggle')),
          )
          .value,
      isTrue,
    );
    // The developer-mode sliders sit below the fold in the test
    // viewport.
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('contrast-threshold')),
      200,
    );
    expect(find.byKey(const ValueKey('contrast-threshold')), findsOneWidget);
    // Recording is opt-in and off by default.
    expect(
      find.byKey(const ValueKey('record-recognition-toggle')),
      findsOneWidget,
    );
    expect(
      tester
          .widget<SwitchListTile>(
            find.byKey(const ValueKey('record-recognition-toggle')),
          )
          .value,
      isFalse,
    );
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('score-threshold')),
      200,
    );
    expect(find.byKey(const ValueKey('score-threshold')), findsOneWidget);
  });

  testWidgets('selecting a provider persists and reloads', (tester) async {
    await tester.pumpWidget(_harness());
    await tester.pumpAndSettle();

    await tester.tap(find.text('OpenCV'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Automatic'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Metric'));
    await tester.pumpAndSettle();
    // Tuning a threshold persists too (while developer mode — and
    // with it the sliders — is still on).
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('contrast-threshold')),
      200,
    );
    await tester.drag(
      find.byKey(const ValueKey('contrast-threshold')),
      const Offset(100, 0),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('record-recognition-toggle')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('developer-mode-toggle')));
    await tester.pumpAndSettle();

    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('recognition.engine'), 'openCv');
    expect(prefs.getString('recognition.calibration'), 'automatic');
    expect(prefs.getString('units.system'), 'metric');
    expect(prefs.getBool('debug.developerMode'), isFalse);
    expect(prefs.getBool('recognition.recordRuns'), isTrue);
    expect(prefs.getDouble('recognition.contrastThreshold'), isNotNull);

    // A fresh screen (and settings controller) shows the stored
    // values — the settings screen stores raw strings that survive
    // app restarts.
    await tester.pumpWidget(_harness());
    await tester.pumpAndSettle();
    final engineButton = tester
        .widget<SegmentedButton<RecognitionEngineChoice>>(
          find.byKey(const ValueKey('engine-choice')),
        );
    expect(engineButton.selected, {RecognitionEngineChoice.openCv});
    final calibrationButton = tester.widget<SegmentedButton<CalibrationMode>>(
      find.byKey(const ValueKey('calibration-choice')),
    );
    expect(calibrationButton.selected, {CalibrationMode.automatic});
    final unitsButton = tester.widget<SegmentedButton<UnitSystem>>(
      find.byKey(const ValueKey('unit-system-choice')),
    );
    expect(unitsButton.selected, {UnitSystem.metric});
    expect(
      tester
          .widget<SwitchListTile>(
            find.byKey(const ValueKey('developer-mode-toggle')),
          )
          .value,
      isFalse,
    );
    // Developer mode off: the tuning sliders and the record toggle
    // are hidden.
    expect(find.byKey(const ValueKey('contrast-threshold')), findsNothing);
    expect(
      find.byKey(const ValueKey('record-recognition-toggle')),
      findsNothing,
    );
  });

  test(
    'a mutation before the initial load completes is not reverted',
    () async {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      // Mutate immediately, without awaiting the initial load — the
      // slow-first-launch race.
      await container
          .read(settingsProvider.notifier)
          .setEngine(RecognitionEngineChoice.openCv);
      await container.read(settingsProvider.future);

      // The write won: the late-completing load must not stomp it.
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('recognition.engine'), 'openCv');
      expect(
        container.read(settingsProvider).value?.engine,
        RecognitionEngineChoice.openCv,
      );
    },
  );

  test('the engine provider follows the setting', () async {
    final container = ProviderContainer();
    addTearDown(container.dispose);

    // Default (and while loading): the peak engine.
    expect(container.read(recognitionEngineProvider).id.name, 'peak');

    await container.read(settingsProvider.future);
    expect(container.read(recognitionEngineProvider).id.name, 'peak');

    await container
        .read(settingsProvider.notifier)
        .setEngine(RecognitionEngineChoice.openCv);
    // On this host the OpenCV library is available (its tests run),
    // so the provider hands out the OpenCV engine.
    expect(container.read(recognitionEngineProvider).id.name, 'openCv');
  });
}
