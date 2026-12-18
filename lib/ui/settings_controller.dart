/// Persisted app settings and the recognition engine selection built
/// on them (docs/DESIGN.md, "Recognition").
///
/// Which provider proposes arrows — and how the face calibration is
/// obtained — are deliberately user-selectable: the engines are kept
/// side by side so their real-world accuracy can be compared (the
/// per-arrow engine id makes that measurable), and the automatic
/// ring-based calibration is explorable next to the manual
/// four-point one. The default engine is the best performer on real
/// photos (peak detection, validated 2026-12-16); calibration
/// defaults to the manual taps, which need no native library.
///
/// [AppSettings.developerMode] is the diagnostics toggle: failures
/// report their technical reason in the UI and their stack traces in
/// the console while it is on, and the detector's thresholds become
/// tunable in the settings panel.
library;

import 'dart:ui' show Locale;

import 'package:flutter/foundation.dart' show kReleaseMode;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../recognition/dart_cv_engine.dart';
import '../recognition/engine.dart';
import '../recognition/open_cv_engine.dart';
import '../recognition/peak_engine.dart';

/// Which hole-detection engine proposes arrows.
enum RecognitionEngineChoice {
  /// `PeakEngine` — disk-template peak detection; the default and
  /// the best performer on real photos.
  peak,

  /// `DartCvEngine` — pure-Dart blob detection, no native
  /// dependency.
  dartCv,

  /// `OpenCvEngine` — on-device OpenCV, same blob strategy as the
  /// Dart engine.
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

/// How measurements are *displayed*. Equipment specs always store
/// in canonical imperial units (lb, inch, grains — how gear is
/// marked); this preference only converts for display, so
/// switching never rewrites stored values.
enum UnitSystem { imperial, metric }

/// The app settings, as a whole.
class AppSettings {
  const AppSettings({
    this.engine = RecognitionEngineChoice.peak,
    this.calibration = CalibrationMode.manual,
    this.unitSystem = UnitSystem.imperial,
    this.languageCode,
    this.developerMode = defaultDeveloperMode,
    this.recordRecognitionRuns = false,
    this.contrastThreshold = 24,
    this.scoreThreshold = 0.45,
  });

  final RecognitionEngineChoice engine;
  final CalibrationMode calibration;

  /// Display units for measurements (equipment specs today).
  final UnitSystem unitSystem;

  /// UI language override: an `AppLocalizations` language code
  /// ('en', 'it', 'fr', 'ga'), or null to follow the system
  /// locale (#22).
  final String? languageCode;

  /// Whether the app shows its work: failures report their
  /// technical reason in the UI (status chips, snackbars) and their
  /// stack traces in the console, and the detector's thresholds are
  /// tunable in the settings panel.
  ///
  /// On by default while the app is under development — every debug
  /// build — and off in release builds unless switched on there.
  /// Before a public release, decide whether release users should
  /// keep an opt-in path to this.
  final bool developerMode;

  /// Whether recognition runs are recorded locally (M0 corpus
  /// capture, ROADMAP Phase 3(a)): each run's proposals and the
  /// user's corrections land in a JSON sidecar next to the photo —
  /// opt-in, never uploaded, share-sheet export only.
  final bool recordRecognitionRuns;

  /// Minimum inner-vs-outer luminance difference (0–255) for a hole
  /// candidate — every engine's contrast floor.
  final double contrastThreshold;

  /// Minimum disk-template correlation (0–1) for a hole candidate —
  /// the peak engine's shape floor.
  final double scoreThreshold;

  /// The developer-mode default: every non-release build.
  static const bool defaultDeveloperMode = !kReleaseMode;

  AppSettings copyWith({
    RecognitionEngineChoice? engine,
    CalibrationMode? calibration,
    UnitSystem? unitSystem,
    bool? developerMode,
    bool? recordRecognitionRuns,
    double? contrastThreshold,
    double? scoreThreshold,
  }) => AppSettings(
    engine: engine ?? this.engine,
    calibration: calibration ?? this.calibration,
    unitSystem: unitSystem ?? this.unitSystem,
    developerMode: developerMode ?? this.developerMode,
    recordRecognitionRuns: recordRecognitionRuns ?? this.recordRecognitionRuns,
    contrastThreshold: contrastThreshold ?? this.contrastThreshold,
    scoreThreshold: scoreThreshold ?? this.scoreThreshold,
  );

  /// [languageCode] has its own setter: null ("follow the system")
  /// must clear an explicit override, which the copyWith pattern
  /// cannot express.
  AppSettings withLanguageCode(String? code) => AppSettings(
    engine: engine,
    calibration: calibration,
    unitSystem: unitSystem,
    languageCode: code,
    developerMode: developerMode,
    recordRecognitionRuns: recordRecognitionRuns,
    contrastThreshold: contrastThreshold,
    scoreThreshold: scoreThreshold,
  );

  /// The override as a [Locale] (null = follow the system). Codes
  /// may carry a country subtag: 'pt-BR' → `Locale('pt', 'BR')`.
  Locale? get localeOverride {
    final code = languageCode;
    if (code == null) return null;
    final parts = code.split('-');
    return Locale.fromSubtags(
      languageCode: parts[0],
      countryCode: parts.length > 1 ? parts[1] : null,
    );
  }

  /// The selectable UI languages, with their endonym for the
  /// picker. The four club-relevant locales come first (the ones
  /// the app shipped with — reviewed translations); the rest
  /// follow alphabetically. Each label shows in its own language
  /// on purpose.
  static const List<({String code, String endonym})> languages = [
    (code: 'en', endonym: 'English'),
    (code: 'it', endonym: 'Italiano'),
    (code: 'fr', endonym: 'Français'),
    (code: 'ga', endonym: 'Gaeilge'),
    (code: 'de', endonym: 'Deutsch'),
    (code: 'es', endonym: 'Español'),
    (code: 'nl', endonym: 'Nederlands'),
    (code: 'pl', endonym: 'Polski'),
    (code: 'pt', endonym: 'Português'),
    (code: 'pt-BR', endonym: 'Português (Brasil)'),
    (code: 'cs', endonym: 'Čeština'),
    (code: 'hu', endonym: 'Magyar'),
    (code: 'tr', endonym: 'Türkçe'),
  ];
}

/// The persisted settings, loaded from SharedPreferences. While the
/// load is in flight consumers see the defaults (peak + manual).
final settingsProvider = AsyncNotifierProvider<SettingsController, AppSettings>(
  SettingsController.new,
);

class SettingsController extends AsyncNotifier<AppSettings> {
  static const _engineKey = 'recognition.engine';
  static const _calibrationKey = 'recognition.calibration';
  static const _unitsKey = 'units.system';
  static const _languageKey = 'app.language';
  static const _developerKey = 'debug.developerMode';
  static const _recordRunsKey = 'recognition.recordRuns';
  static const _contrastKey = 'recognition.contrastThreshold';
  static const _scoreKey = 'recognition.scoreThreshold';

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
          RecognitionEngineChoice.peak,
      calibration:
          CalibrationMode.values.asNameMap()[prefs.getString(
            _calibrationKey,
          )] ??
          CalibrationMode.manual,
      unitSystem:
          UnitSystem.values.asNameMap()[prefs.getString(_unitsKey)] ??
          UnitSystem.imperial,
      // Absent key = follow the system locale.
      languageCode: prefs.getString(_languageKey),
      developerMode:
          prefs.getBool(_developerKey) ?? AppSettings.defaultDeveloperMode,
      recordRecognitionRuns: prefs.getBool(_recordRunsKey) ?? false,
      contrastThreshold:
          prefs.getDouble(_contrastKey) ??
          const AppSettings().contrastThreshold,
      scoreThreshold:
          prefs.getDouble(_scoreKey) ?? const AppSettings().scoreThreshold,
    );
  }

  Future<void> setEngine(RecognitionEngineChoice engine) => _mutate(
    (settings) => settings.copyWith(engine: engine),
    (prefs) => prefs.setString(_engineKey, engine.name),
  );

  Future<void> setCalibration(CalibrationMode calibration) => _mutate(
    (settings) => settings.copyWith(calibration: calibration),
    (prefs) => prefs.setString(_calibrationKey, calibration.name),
  );

  Future<void> setUnitSystem(UnitSystem unitSystem) => _mutate(
    (settings) => settings.copyWith(unitSystem: unitSystem),
    (prefs) => prefs.setString(_unitsKey, unitSystem.name),
  );

  /// Sets the UI language. Null clears the override and follows the
  /// system locale again.
  Future<void> setLanguageCode(String? code) =>
      _mutate((settings) => settings.withLanguageCode(code), (prefs) async {
        if (code == null) {
          await prefs.remove(_languageKey);
        } else {
          await prefs.setString(_languageKey, code);
        }
      });

  Future<void> setDeveloperMode(bool value) => _mutate(
    (settings) => settings.copyWith(developerMode: value),
    (prefs) => prefs.setBool(_developerKey, value),
  );

  Future<void> setRecordRecognitionRuns(bool value) => _mutate(
    (settings) => settings.copyWith(recordRecognitionRuns: value),
    (prefs) => prefs.setBool(_recordRunsKey, value),
  );

  Future<void> setContrastThreshold(double value) => _mutate(
    (settings) => settings.copyWith(contrastThreshold: value),
    (prefs) => prefs.setDouble(_contrastKey, value),
  );

  Future<void> setScoreThreshold(double value) => _mutate(
    (settings) => settings.copyWith(scoreThreshold: value),
    (prefs) => prefs.setDouble(_scoreKey, value),
  );

  /// Applies [update] to the loaded settings and persists it through
  /// [persist]. Serialized with the initial load: a mutation landing
  /// before the load completes would otherwise be stomped when
  /// build() finishes and overwrites the state with the previously
  /// stored value.
  Future<void> _mutate(
    AppSettings Function(AppSettings) update,
    Future<void> Function(SharedPreferences) persist,
  ) async {
    try {
      await future;
    } catch (_) {
      // A failed load must not block settings changes.
    }
    final prefs = await SharedPreferences.getInstance();
    await persist(prefs);
    state = AsyncData(update(state.value ?? const AppSettings()));
  }
}

/// The active recognition engine, derived from the persisted choice
/// and thresholds. Falls back to the peak engine while settings
/// load, and to the Dart blob engine when the OpenCV native library
/// cannot load on the machine (the settings screen shows that
/// availability).
final recognitionEngineProvider = Provider<ArrowRecognitionEngine>((ref) {
  final settings = ref.watch(settingsProvider).value;
  final contrast = settings?.contrastThreshold ?? 24;
  return switch (settings?.engine) {
    RecognitionEngineChoice.dartCv => DartCvEngine(contrastThreshold: contrast),
    RecognitionEngineChoice.openCv when OpenCvEngine.isAvailable =>
      OpenCvEngine(contrastThreshold: contrast),
    _ => PeakEngine(
      contrastThreshold: contrast,
      scoreThreshold: settings?.scoreThreshold ?? 0.45,
    ),
  };
});
