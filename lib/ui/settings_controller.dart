/// Persisted app settings and the recognition engine selection built
/// on them (docs/DESIGN.md, "Recognition").
///
/// Which provider proposes arrows — and how the face calibration is
/// obtained — are deliberately user-selectable: the pure-Dart and
/// OpenCV engines are kept side by side so their real-world accuracy
/// can be compared (the per-arrow engine id makes that measurable),
/// and the automatic ring-based calibration is explorable next to
/// the manual four-point one. Defaults are the dependency-free
/// paths: the Dart engine and manual calibration.
///
/// [AppSettings.verboseLogging] is the diagnostics toggle: failures
/// report their technical reason in the UI and their stack traces in
/// the console while it is on.
library;

import 'package:flutter/foundation.dart' show kReleaseMode;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../recognition/dart_cv_engine.dart';
import '../recognition/engine.dart';
import '../recognition/open_cv_engine.dart';

/// Which hole-detection engine proposes arrows.
enum RecognitionEngineChoice {
  /// `DartCvEngine` — pure Dart, no native dependency.
  dartCv,

  /// `OpenCvEngine` — on-device OpenCV.
  openCv,
}

/// How the photo's perspective calibration is obtained.
enum CalibrationMode {
  /// The four-point tap calibration (the correction UI).
  manual,

  /// Automatic ring-based estimation, falling back to manual taps
  /// when it fails or lacks confidence.
  automatic,
}

/// The app settings, as a whole.
class AppSettings {
  const AppSettings({
    this.engine = RecognitionEngineChoice.dartCv,
    this.calibration = CalibrationMode.manual,
    this.verboseLogging = defaultVerboseLogging,
  });

  final RecognitionEngineChoice engine;
  final CalibrationMode calibration;

  /// Whether failures report verbosely: technical reasons in the UI
  /// (status chips, snackbars) and stack traces in the console.
  ///
  /// On by default while the app is under development — every debug
  /// build — and off in release builds unless switched on there.
  /// Before a public release, decide whether release users should
  /// keep an opt-in path to this.
  final bool verboseLogging;

  /// The verbose-logging default: every non-release build.
  static const bool defaultVerboseLogging = !kReleaseMode;
}

/// The persisted settings, loaded from SharedPreferences. While the
/// load is in flight consumers see the defaults (dartCv + manual).
final settingsProvider = AsyncNotifierProvider<SettingsController, AppSettings>(
  SettingsController.new,
);

class SettingsController extends AsyncNotifier<AppSettings> {
  static const _engineKey = 'recognition.engine';
  static const _calibrationKey = 'recognition.calibration';
  static const _verboseKey = 'debug.verboseLogging';

  @override
  Future<AppSettings> build() async {
    final prefs = await SharedPreferences.getInstance();
    return AppSettings(
      // asNameMap + fallback: a stale or corrupted value must not
      // crash startup — it just falls back to the default.
      engine:
          RecognitionEngineChoice.values.asNameMap()[prefs.getString(
            _engineKey,
          )] ??
          RecognitionEngineChoice.dartCv,
      calibration:
          CalibrationMode.values.asNameMap()[prefs.getString(
            _calibrationKey,
          )] ??
          CalibrationMode.manual,
      verboseLogging:
          prefs.getBool(_verboseKey) ?? AppSettings.defaultVerboseLogging,
    );
  }

  Future<void> setEngine(RecognitionEngineChoice engine) => _set(
    (settings) => AppSettings(
      engine: engine,
      calibration: settings.calibration,
      verboseLogging: settings.verboseLogging,
    ),
    _engineKey,
    engine.name,
  );

  Future<void> setCalibration(CalibrationMode calibration) => _set(
    (settings) => AppSettings(
      engine: settings.engine,
      calibration: calibration,
      verboseLogging: settings.verboseLogging,
    ),
    _calibrationKey,
    calibration.name,
  );

  Future<void> setVerboseLogging(bool value) => _setBool(
    (settings) => AppSettings(
      engine: settings.engine,
      calibration: settings.calibration,
      verboseLogging: value,
    ),
    _verboseKey,
    value,
  );

  Future<void> _set(
    AppSettings Function(AppSettings) update,
    String key,
    String value,
  ) async {
    // Serialize with the initial load: a mutation landing before the
    // load completes would otherwise be stomped when build() finishes
    // and overwrites the state with the previously stored value.
    try {
      await future;
    } catch (_) {
      // A failed load must not block settings changes.
    }
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(key, value);
    state = AsyncData(update(state.value ?? const AppSettings()));
  }

  /// [_set]'s flow for boolean values: SharedPreferences keeps bools
  /// as bools, so the load reads `getBool`.
  Future<void> _setBool(
    AppSettings Function(AppSettings) update,
    String key,
    bool value,
  ) async {
    try {
      await future;
    } catch (_) {
      // A failed load must not block settings changes.
    }
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(key, value);
    state = AsyncData(update(state.value ?? const AppSettings()));
  }
}

/// The active recognition engine, derived from the persisted choice.
/// Falls back to the pure-Dart engine while settings load, and when
/// the OpenCV native library cannot load on the machine (the
/// settings screen shows that availability).
final recognitionEngineProvider = Provider<ArrowRecognitionEngine>((ref) {
  final choice = ref.watch(settingsProvider).value?.engine;
  if (choice == RecognitionEngineChoice.openCv && OpenCvEngine.isAvailable) {
    return const OpenCvEngine();
  }
  return const DartCvEngine();
});
