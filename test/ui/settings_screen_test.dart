import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:upshot/l10n/delegates.dart';
import 'package:upshot/ui/settings_controller.dart';
import 'package:upshot/ui/settings_screen.dart';

import 'scoring_flow_test.dart' show pumpApp;

Widget _harness() => ProviderScope(
  child: MaterialApp(
    localizationsDelegates: appLocalizationDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: const SettingsScreen(),
  ),
);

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
    // which also reveals the threshold sliders. The language
    // section pushed it below the fold — scroll to it first.
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('developer-mode-toggle')),
      200,
    );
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

  testWidgets('the language choice persists and shows as current', (
    tester,
  ) async {
    await tester.pumpWidget(_harness());
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('language-choice')),
      200,
    );
    await tester.tap(find.byKey(const ValueKey('language-choice')));
    await tester.pumpAndSettle();

    // Every option shows in its own language, plus the system
    // default (which is also the row's current value — two finds).
    expect(find.text('System default'), findsWidgets);
    expect(find.text('English'), findsOneWidget);
    expect(find.text('Italiano'), findsOneWidget);
    expect(find.text('Français'), findsOneWidget);
    expect(find.text('Gaeilge'), findsOneWidget);
    // The wider federation set (added later, best-effort).
    expect(find.text('Deutsch'), findsOneWidget);
    expect(find.text('Türkçe'), findsOneWidget);
    expect(find.text('Português (Brasil)'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('language-it')));
    await tester.pumpAndSettle();

    // Persisted, and the row now names the choice.
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('app.language'), 'it');
    expect(find.text('Italiano'), findsOneWidget);

    // Back to the system default clears the override.
    await tester.tap(find.byKey(const ValueKey('language-choice')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('language-system')));
    await tester.pumpAndSettle();
    expect(prefs.getString('app.language'), isNull);
    expect(find.text('System default'), findsOneWidget);
  });

  testWidgets('a stored language override localizes the whole app', (
    tester,
  ) async {
    // Italian stored — the app must come up Italian, not English.
    SharedPreferences.setMockInitialValues({'app.language': 'it'});
    await pumpApp(tester);
    await tester.pumpAndSettle();

    expect(find.text('Nuova sessione'), findsOneWidget);
    expect(find.text('Cronologia'), findsOneWidget);
    expect(find.text('Attrezzatura'), findsOneWidget);
  });

  testWidgets('a pt-BR override resolves through the country code', (
    tester,
  ) async {
    // 'pt-BR' is the one stored code with a country subtag — the
    // Locale must build as Locale('pt', 'BR'), not 'pt-BR'.
    SharedPreferences.setMockInitialValues({'app.language': 'pt-BR'});
    await pumpApp(tester);
    await tester.pumpAndSettle();

    expect(find.text('Nova sessão'), findsOneWidget);
    expect(find.text('Histórico'), findsOneWidget);
  });

  testWidgets('an Irish override localizes too (five-way plurals)', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({'app.language': 'ga'});
    await pumpApp(tester);
    await tester.pumpAndSettle();

    expect(find.text('Seisiún nua'), findsOneWidget);
    expect(find.text('Stair'), findsOneWidget);
    expect(find.text('Níl aon seisiún fós'), findsOneWidget);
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
    // app restarts. The scroll offset survives pumpWidget, so scroll
    // back to the top first (the engine section is out of the lazy
    // list's cache down there).
    await tester.pumpWidget(_harness());
    await tester.pumpAndSettle();
    await tester.drag(find.byType(ListView), const Offset(0, 2000));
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
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('developer-mode-toggle')),
      200,
    );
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
