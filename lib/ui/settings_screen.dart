import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../recognition/open_cv_engine.dart';
import 'settings_controller.dart';

/// Recognition provider settings: which engine proposes arrows, how
/// the photo calibration is obtained, and — in developer mode — the
/// detector's thresholds. The engines are kept explorable by design:
/// the per-arrow engine id records the choice so accuracy can be
/// compared in real use.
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
                  value: RecognitionEngineChoice.peak,
                  label: const Text('Peak'),
                ),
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
              'Peak: disk-template matching (default, best on real '
              'photos). Dart and OpenCV: the blob engines, kept for '
              'comparison. '
              '${OpenCvEngine.isAvailable ? '' : 'OpenCV is unavailable '
                        'on this device — the Dart engine is used instead. '}',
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
            Text('Units', style: theme.textTheme.titleMedium),
            const SizedBox(height: 8),
            SegmentedButton<UnitSystem>(
              key: const ValueKey('unit-system-choice'),
              segments: const [
                ButtonSegment(
                  value: UnitSystem.imperial,
                  label: Text('Imperial'),
                ),
                ButtonSegment(value: UnitSystem.metric, label: Text('Metric')),
              ],
              selected: {settings.unitSystem},
              onSelectionChanged: (selection) => ref
                  .read(settingsProvider.notifier)
                  .setUnitSystem(selection.first),
            ),
            const SizedBox(height: 4),
            Text(
              'How measurements are shown (equipment specs: draw '
              'weight, draw length, …). Stored values never change '
              'when you switch.',
              style: theme.textTheme.bodySmall,
            ),
            const SizedBox(height: 24),
            Text('Developer mode', style: theme.textTheme.titleMedium),
            SwitchListTile(
              key: const ValueKey('developer-mode-toggle'),
              title: const Text('Developer mode'),
              subtitle: const Text(
                'Failures show their technical reason in the app and '
                'log stack traces to the console, and the detector '
                'thresholds below become tunable. On by default in '
                'debug builds.',
              ),
              value: settings.developerMode,
              onChanged: (value) =>
                  ref.read(settingsProvider.notifier).setDeveloperMode(value),
            ),
            if (settings.developerMode) ...[
              SwitchListTile(
                key: const ValueKey('record-recognition-toggle'),
                title: const Text('Record recognition data'),
                subtitle: const Text(
                  'Stores each recognition run — the proposals and your '
                  'corrections — as a local JSON sidecar next to the photo, '
                  'to improve recognition. Never uploaded; export via the '
                  'photo viewer. Off by default.',
                ),
                value: settings.recordRecognitionRuns,
                onChanged: (value) => ref
                    .read(settingsProvider.notifier)
                    .setRecordRecognitionRuns(value),
              ),
              Text(
                'Hole contrast threshold: '
                '${settings.contrastThreshold.round()}',
                style: theme.textTheme.bodyMedium,
              ),
              Slider(
                key: const ValueKey('contrast-threshold'),
                value: settings.contrastThreshold,
                min: 8,
                max: 64,
                divisions: 56,
                label: settings.contrastThreshold.round().toString(),
                onChanged: (value) => ref
                    .read(settingsProvider.notifier)
                    .setContrastThreshold(value),
              ),
              Text(
                'Peak shape score threshold: '
                '${settings.scoreThreshold.toStringAsFixed(2)}',
                style: theme.textTheme.bodyMedium,
              ),
              Slider(
                key: const ValueKey('score-threshold'),
                value: settings.scoreThreshold,
                min: 0.2,
                max: 0.9,
                divisions: 14,
                label: settings.scoreThreshold.toStringAsFixed(2),
                onChanged: (value) => ref
                    .read(settingsProvider.notifier)
                    .setScoreThreshold(value),
              ),
            ],
          ],
        ),
        orElse: () => const Center(child: CircularProgressIndicator()),
      ),
    );
  }
}
