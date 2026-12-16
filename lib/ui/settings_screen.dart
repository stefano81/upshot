import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../recognition/open_cv_engine.dart';
import 'settings_controller.dart';

/// Recognition provider settings: which engine proposes arrows, and
/// how the photo calibration is obtained. Both are explorable by
/// design — the per-arrow engine id records the choice so accuracy
/// can be compared in real use.
class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final settingsAsync = ref.watch(settingsProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: settingsAsync.maybeWhen(
        data: (settings) => ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text('Recognition engine', style: theme.textTheme.titleMedium),
            const SizedBox(height: 8),
            SegmentedButton<RecognitionEngineChoice>(
              key: const ValueKey('engine-choice'),
              segments: [
                ButtonSegment(
                  value: RecognitionEngineChoice.dartCv,
                  label: const Text('Dart'),
                ),
                ButtonSegment(
                  value: RecognitionEngineChoice.openCv,
                  label: const Text('OpenCV'),
                ),
              ],
              selected: {settings.engine},
              onSelectionChanged: (selection) => ref
                  .read(settingsProvider.notifier)
                  .setEngine(selection.first),
            ),
            const SizedBox(height: 4),
            Text(
              OpenCvEngine.isAvailable
                  ? 'Both engines available on this device.'
                  : 'OpenCV is unavailable on this device — the Dart '
                        'engine is used regardless of the selection.',
              style: theme.textTheme.bodySmall,
            ),
            const SizedBox(height: 24),
            Text('Face calibration', style: theme.textTheme.titleMedium),
            const SizedBox(height: 8),
            SegmentedButton<CalibrationMode>(
              key: const ValueKey('calibration-choice'),
              segments: [
                ButtonSegment(
                  value: CalibrationMode.manual,
                  label: const Text('Manual'),
                ),
                ButtonSegment(
                  value: CalibrationMode.automatic,
                  label: const Text('Automatic'),
                ),
              ],
              selected: {settings.calibration},
              onSelectionChanged: (selection) => ref
                  .read(settingsProvider.notifier)
                  .setCalibration(selection.first),
            ),
            const SizedBox(height: 4),
            Text(
              "Manual: tap the outer ring's four extremes. Automatic: "
              'detect the rings from the photo; falls back to manual '
              'taps when detection is not confident enough.',
              style: theme.textTheme.bodySmall,
            ),
            const SizedBox(height: 24),
            Text('Diagnostics', style: theme.textTheme.titleMedium),
            SwitchListTile(
              key: const ValueKey('verbose-logging-toggle'),
              title: const Text('Verbose logging'),
              subtitle: const Text(
                'Failures show their technical reason in the app and '
                'log stack traces to the console. On by default in '
                'debug builds.',
              ),
              value: settings.verboseLogging,
              onChanged: (value) =>
                  ref.read(settingsProvider.notifier).setVerboseLogging(value),
            ),
          ],
        ),
        orElse: () => const Center(child: CircularProgressIndicator()),
      ),
    );
  }
}
