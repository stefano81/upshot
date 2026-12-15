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
    // Defaults: Dart engine, manual calibration.
    final engineButton = tester
        .widget<SegmentedButton<RecognitionEngineChoice>>(
          find.byKey(const ValueKey('engine-choice')),
        );
    expect(engineButton.selected, {RecognitionEngineChoice.dartCv});
    final calibrationButton = tester.widget<SegmentedButton<CalibrationMode>>(
      find.byKey(const ValueKey('calibration-choice')),
    );
    expect(calibrationButton.selected, {CalibrationMode.manual});
  });

  testWidgets('selecting a provider persists and reloads', (tester) async {
    await tester.pumpWidget(_harness());
    await tester.pumpAndSettle();

    await tester.tap(find.text('OpenCV'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Automatic'));
    await tester.pumpAndSettle();

    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('recognition.engine'), 'openCv');
    expect(prefs.getString('recognition.calibration'), 'automatic');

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
  });

  test('the engine provider follows the setting', () async {
    final container = ProviderContainer();
    addTearDown(container.dispose);

    // Default (and while loading): the Dart engine.
    expect(container.read(recognitionEngineProvider).id.name, 'dartCv');

    await container.read(settingsProvider.future);
    expect(container.read(recognitionEngineProvider).id.name, 'dartCv');

    await container
        .read(settingsProvider.notifier)
        .setEngine(RecognitionEngineChoice.openCv);
    // On this host the OpenCV library is available (its tests run),
    // so the provider hands out the OpenCV engine.
    expect(container.read(recognitionEngineProvider).id.name, 'openCv');
  });
}
