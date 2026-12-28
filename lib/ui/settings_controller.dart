/// Persisted app settings and the recognition engine selection built
/// on them (docs/DESIGN.md, "Recognition").
///
/// Which provider proposes arrows — and how the face calibration is
/// obtained — are deliberately user-selectable: the engines are kept
/// side by side so their real-world accuracy can be compared (the
/// per-arrow engine id makes that measurable), and the automatic
/// calibration chain sits next to the manual four-point one. The
/// default engine is the hybrid (classical peaks + the distilled
/// AI, fused at candidate level); calibration defaults to
/// automatic — the chain falls back to the manual taps when every
/// stage refuses, so the worst case is the old best case.
///
/// [AppSettings.developerMode] is the diagnostics toggle: failures
/// report their technical reason in the UI and their stack traces in
/// the console while it is on, and the detector's thresholds become
/// tunable in the settings panel.
library;

import 'dart:typed_data';
import 'dart:ui' show Locale;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart' show ThemeMode;
import 'package:shared_preferences/shared_preferences.dart';

import '../photos/run_record.dart';
import '../recognition/dart_cv_engine.dart';
import '../recognition/engine.dart';
import '../recognition/hybrid_engine.dart';
import '../recognition/learned_engine.dart';
import '../recognition/learned_inference.dart';
import '../recognition/learned_rim.dart';
import '../recognition/open_cv_engine.dart';
import '../recognition/peak_engine.dart';
import '../recognition/rim_estimator.dart';

import 'impact_marker.dart';
import 'magnifier_lens.dart';

/// Which hole-detection engine proposes arrows.
enum RecognitionEngineChoice {
  /// `HybridArrowEngine` — classical peaks + the AnyUp-distilled AI,
  /// candidates merged with a consensus boost. The default.
  hybrid,

  /// `PeakEngine` — disk-template peak detection.
  peak,

  /// Hole detection: `OpenCvEngine` where the native library is
  /// available, `DartCvEngine` elsewhere. One setting; the runtime
  /// engine id records which implementation actually ran, so the
  /// per-engine stats stay honest.
  holes,

  /// `LearnedArrowEngine` — task A's AnyUp-distilled neural heatmap
  /// engine via LiteRT. Experimental; the full AnyUp teacher is a
  /// research artifact and is never bundled.
  ai,
}

/// How the photo's perspective calibration is obtained. The
/// automatic modes differ in what proposes the rim — the classical
/// contour chain, the learned neural head, or both — then share the
/// same refinement and fall back to manual taps when unconvinced.
enum CalibrationMode {
  /// The four-point tap calibration (the correction UI).
  manual,

  /// Both proposers run and the verify/refine gate arbitrates: the
  /// candidate needing less correction wins. The default.
  auto,

  /// Automatic ring estimation by the classical chain: contour →
  /// gradient vote → zone profile.
  contour,

  /// Automatic ring estimation by the learned coordinate head, then
  /// the same refinement and verification. Experimental.
  neural;

  /// Whether this mode estimates the calibration from the photo.
  bool get isAutomatic => this != CalibrationMode.manual;
}

/// How measurements are *displayed*. Equipment specs always store
/// in canonical imperial units (lb, inch, grains — how gear is
/// marked); this preference only converts for display, so
/// switching never rewrites stored values.
enum UnitSystem { imperial, metric }

/// The app settings, as a whole.
class AppSettings {
  /// The calibration default, single-sourced: the persisted
  /// setting's constructor default and the view-layer's
  /// loading-time fallback both read this, so they cannot drift
  /// (#110 — they did once: automatic here, manual there).
  static const CalibrationMode defaultCalibration = CalibrationMode.auto;

  /// The impact-detection default, single-sourced like
  /// [defaultCalibration]: the constructor and the load-time fallback
  /// both read it, so a fresh install and a corrupted preference agree.
  static const RecognitionEngineChoice defaultEngine =
      RecognitionEngineChoice.hybrid;

  const AppSettings({
    this.engine = defaultEngine,
    this.calibration = defaultCalibration,
    this.unitSystem = UnitSystem.imperial,
    this.themeMode = ThemeMode.system,
    this.languageCode,
    this.lensSize = LensSize.large,
    this.impactMarkerDiameterMm = defaultImpactMarkerDiameterMm,
    this.developerMode = defaultDeveloperMode,
    this.keepPhotosOnDevice = false,
    this.recognitionDataConsent = false,
    this.agreedConsentTextVersion = 0,
    this.consentedAt,
    this.contrastThreshold = 24,
    this.scoreThreshold = 0.45,
    this.lastFreeFaceId,
    this.lastFreeDistanceM,
    this.lastFreeArrowsPerEnd,
    this.firstRunHintDismissed = false,
  });

  /// The consent text's material version (#43). Bump when the
  /// consent wording changes materially; a consented device then
  /// re-agrees before anything uploads under the new terms. The
  /// version + timestamp ride the signed upload requests as the
  /// controller's consent receipt (DESIGN.md "Decided").
  static const int consentTextVersion = 3;

  final RecognitionEngineChoice engine;
  final CalibrationMode calibration;

  /// Display units for measurements (equipment specs today).
  final UnitSystem unitSystem;

  /// UI theme: follow the system, or force light or dark. The
  /// MaterialApp consumes this as its `themeMode`.
  final ThemeMode themeMode;

  /// UI language override: an `AppLocalizations` language code
  /// ('en', 'it', 'fr', 'ga'), or null to follow the system
  /// locale (#22).
  final String? languageCode;

  /// The long-press magnifier lens's size — how large the zoom
  /// circle is while placing arrows. Large (a whole scoring spot
  /// plus margin) is the default; the setting is words, the
  /// pixel mapping lives with the lens.
  final LensSize lensSize;

  /// Equivalent arrow-shaft diameter for impact markers, in
  /// millimetres. Used when the session's equipment profile has no
  /// measured arrow diameter; an explicit equipment value wins.
  final double impactMarkerDiameterMm;

  /// Whether the app shows its work: failures report their
  /// technical reason in the UI (status chips, snackbars) and their
  /// stack traces in the console, and the detector's thresholds are
  /// tunable in the settings panel.
  ///
  /// Off by default everywhere, debug builds included; diagnostics
  /// are opt-in.
  final bool developerMode;

  /// Keep captured photos on device (the developer switch, 2026-12-19
  /// privacy decision): recognition debugging wants the raw material
  /// on disk. Off by default — photos then persist only as the
  /// consented upload backlog, and never touch disk at all without
  /// consent. Overrides the queue's post-upload cleanup: keeping the
  /// debug raw material is this switch's whole point.
  final bool keepPhotosOnDevice;

  /// Whether the user consented to the recognition-data program
  /// (#43): the opt-in behind the upload path. Off by default,
  /// revocable, and only ever granted through the consent screen —
  /// never a bare toggle flip.
  final bool recognitionDataConsent;

  /// The [AppSettings.consentTextVersion] the user last agreed to;
  /// 0 = never. Kept across revocation as history.
  final int agreedConsentTextVersion;

  /// When consent was last granted (unix seconds), for the signed
  /// consent receipt the upload path carries.
  final int? consentedAt;

  /// Whether the agreed consent text is superseded (#67): consent
  /// is on, but granted against an older wording than the current
  /// [consentTextVersion]. Stale consent reads as off to the upload
  /// path — uploads pause rather than silently continue under
  /// terms the user never saw — and the settings screen
  /// re-presents the consent dialog. The comparison is
  /// one-directional: a device that agreed to a *newer* version
  /// than this build carries (an app downgrade) is not stale — its
  /// agreement outranks the build's text.
  bool get consentStale =>
      recognitionDataConsent && agreedConsentTextVersion < consentTextVersion;

  /// The consent receipt for the upload path (#44), or null while
  /// consent is off, not yet granted, or stale (#67 — a superseded
  /// agreement pauses uploads until the user re-agrees to the
  /// current terms). Carries the version actually agreed to: the
  /// current one, or a newer one on a downgraded build — the
  /// honest record of the consent act.
  RunConsentReceipt? get consentReceipt {
    if (!recognitionDataConsent || consentStale) return null;
    final at = consentedAt;
    if (at == null) return null;
    return RunConsentReceipt(
      version: agreedConsentTextVersion,
      consentedAt: DateTime.fromMillisecondsSinceEpoch(at * 1000),
    );
  }

  /// Minimum inner-vs-outer luminance difference (0–255) for a hole
  /// candidate — every engine's contrast floor.
  final double contrastThreshold;

  /// Minimum disk-template correlation (0–1) for a hole candidate —
  /// the peak engine's shape floor.
  final double scoreThreshold;

  /// The last free-practice setup actually shot, so the setup sheet
  /// pre-fills with it: the face's id, the distance, and the end
  /// discipline's slider position. Nulls = nothing shot yet — the
  /// sheet's seeded default (18 m, triangular 3-spot, ends of 3).
  final String? lastFreeFaceId;
  final double? lastFreeDistanceM;

  /// The end discipline's slider position (0 = unlimited); null
  /// when nothing was shot yet (#106).
  final int? lastFreeArrowsPerEnd;

  /// The first-run history hint's dismissal (#109): once the user
  /// closes the "start here" hint it never returns — sticky across
  /// launches, while the hint's natural end (the first session
  /// existing) needs no flag at all: the empty history is the
  /// hint's only other trigger.
  final bool firstRunHintDismissed;

  /// The developer-mode default: off — diagnostics are opt-in,
  /// including in debug builds (flipped 2026-12-18 from "every
  /// non-release build": the debug surfaces are for working on the
  /// app, not for whoever happens to hold a debug build).
  static const bool defaultDeveloperMode = false;

  AppSettings copyWith({
    RecognitionEngineChoice? engine,
    CalibrationMode? calibration,
    UnitSystem? unitSystem,
    ThemeMode? themeMode,
    LensSize? lensSize,
    double? impactMarkerDiameterMm,
    bool? developerMode,
    bool? keepPhotosOnDevice,
    bool? recognitionDataConsent,
    int? agreedConsentTextVersion,
    int? consentedAt,
    double? contrastThreshold,
    double? scoreThreshold,
    String? lastFreeFaceId,
    double? lastFreeDistanceM,
    int? lastFreeArrowsPerEnd,
    bool? firstRunHintDismissed,
  }) => AppSettings(
    engine: engine ?? this.engine,
    calibration: calibration ?? this.calibration,
    unitSystem: unitSystem ?? this.unitSystem,
    themeMode: themeMode ?? this.themeMode,
    lensSize: lensSize ?? this.lensSize,
    impactMarkerDiameterMm:
        impactMarkerDiameterMm ?? this.impactMarkerDiameterMm,
    developerMode: developerMode ?? this.developerMode,
    keepPhotosOnDevice: keepPhotosOnDevice ?? this.keepPhotosOnDevice,
    recognitionDataConsent:
        recognitionDataConsent ?? this.recognitionDataConsent,
    agreedConsentTextVersion:
        agreedConsentTextVersion ?? this.agreedConsentTextVersion,
    consentedAt: consentedAt ?? this.consentedAt,
    contrastThreshold: contrastThreshold ?? this.contrastThreshold,
    scoreThreshold: scoreThreshold ?? this.scoreThreshold,
    lastFreeFaceId: lastFreeFaceId ?? this.lastFreeFaceId,
    lastFreeDistanceM: lastFreeDistanceM ?? this.lastFreeDistanceM,
    lastFreeArrowsPerEnd: lastFreeArrowsPerEnd ?? this.lastFreeArrowsPerEnd,
    firstRunHintDismissed: firstRunHintDismissed ?? this.firstRunHintDismissed,
  );

  /// [languageCode] has its own setter: null ("follow the system")
  /// must clear an explicit override, which the copyWith pattern
  /// cannot express.
  AppSettings withLanguageCode(String? code) => AppSettings(
    engine: engine,
    calibration: calibration,
    unitSystem: unitSystem,
    themeMode: themeMode,
    languageCode: code,
    lensSize: lensSize,
    impactMarkerDiameterMm: impactMarkerDiameterMm,
    developerMode: developerMode,
    keepPhotosOnDevice: keepPhotosOnDevice,
    recognitionDataConsent: recognitionDataConsent,
    agreedConsentTextVersion: agreedConsentTextVersion,
    consentedAt: consentedAt,
    contrastThreshold: contrastThreshold,
    scoreThreshold: scoreThreshold,
    lastFreeFaceId: lastFreeFaceId,
    lastFreeDistanceM: lastFreeDistanceM,
    lastFreeArrowsPerEnd: lastFreeArrowsPerEnd,
    firstRunHintDismissed: firstRunHintDismissed,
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
  /// picker. The dialog leads with the system default (the null
  /// override — the actual default), then English — the fallback
  /// for system locales the app does not support
  /// (appSupportedLocales in l10n/delegates.dart) — then
  /// Gaeilge, Italiano, Français, the club locales the app
  /// shipped with; the rest follow alphabetically. Each label
  /// shows in its own language on purpose.
  static const List<({String code, String endonym})> languages = [
    (code: 'en', endonym: 'English'),
    (code: 'ga', endonym: 'Gaeilge'),
    (code: 'it', endonym: 'Italiano'),
    (code: 'fr', endonym: 'Français'),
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
/// load is in flight consumers see the defaults (peak + contour).
final settingsProvider = AsyncNotifierProvider<SettingsController, AppSettings>(
  SettingsController.new,
);

class SettingsController extends AsyncNotifier<AppSettings> {
  static const _engineKey = 'recognition.engine';
  static const _calibrationKey = 'recognition.calibration';
  static const _taskBPipelineKey = 'recognition.taskBPipeline';
  static const _unitsKey = 'units.system';
  static const _themeKey = 'app.theme';
  static const _languageKey = 'app.language';
  static const _lensSizeKey = 'scoring.lensSize';
  static const _impactMarkerDiameterKey = 'scoring.impactMarkerDiameterMm';
  static const _developerKey = 'debug.developerMode';
  static const _keepPhotosKey = 'debug.keepPhotos';
  static const _consentKey = 'recognition.dataConsent';
  static const _consentVersionKey = 'recognition.consentTextVersion';
  static const _consentedAtKey = 'recognition.consentedAt';
  static const _contrastKey = 'recognition.contrastThreshold';
  static const _scoreKey = 'recognition.scoreThreshold';
  static const _freeFaceKey = 'free.face';
  static const _freeDistanceKey = 'free.distanceM';
  static const _freeArrowsKey = 'free.arrowsPerEnd';
  static const _firstRunHintKey = 'hints.firstRun';

  /// Reads the engine choice, mapping the pre-consolidation
  /// `dartCv`/`openCv` values (and the short-lived `blob` name) to
  /// the single holes choice.
  static RecognitionEngineChoice _loadEngine(SharedPreferences prefs) {
    final stored = prefs.getString(_engineKey);
    if (stored == 'dartCv' || stored == 'openCv' || stored == 'blob') {
      return RecognitionEngineChoice.holes;
    }
    // The AI choice was called `learned` before the short name.
    if (stored == 'learned') return RecognitionEngineChoice.ai;
    return RecognitionEngineChoice.values.asNameMap()[stored] ??
        AppSettings.defaultEngine;
  }

  /// Reads the calibration mode, migrating the pre-split storage:
  /// `recognition.calibration` held manual/automatic and the
  /// automatic pipeline lived in its own `recognition.taskBPipeline`
  /// key.
  static CalibrationMode _loadCalibration(SharedPreferences prefs) {
    final stored = prefs.getString(_calibrationKey);
    final mode = CalibrationMode.values.asNameMap()[stored];
    if (mode != null) return mode;
    // 'automatic' no longer names a mode — it splits by the old
    // pipeline key: learned stays neural, everything else becomes
    // the arbitrated default (what the old automatic now means).
    // Absent or corrupt values land on the default.
    if (stored == 'automatic') {
      return prefs.getString(_taskBPipelineKey) == 'learned'
          ? CalibrationMode.neural
          : CalibrationMode.auto;
    }
    return AppSettings.defaultCalibration;
  }

  @override
  Future<AppSettings> build() async {
    final prefs = await SharedPreferences.getInstance();
    final calibration = _loadCalibration(prefs);
    // The migration above folded the old pipeline key into the mode.
    if (prefs.containsKey(_taskBPipelineKey)) {
      await prefs.remove(_taskBPipelineKey);
    }
    return AppSettings(
      // asNameMap + fallback: a stale or corrupted value must not
      // crash startup — it just falls back to the default.
      engine: _loadEngine(prefs),
      calibration: calibration,
      unitSystem:
          UnitSystem.values.asNameMap()[prefs.getString(_unitsKey)] ??
          UnitSystem.imperial,
      themeMode:
          ThemeMode.values.asNameMap()[prefs.getString(_themeKey)] ??
          ThemeMode.system,
      // Absent key = follow the system locale.
      languageCode: prefs.getString(_languageKey),
      lensSize:
          LensSize.values.asNameMap()[prefs.getString(_lensSizeKey)] ??
          LensSize.large,
      impactMarkerDiameterMm:
          prefs.getDouble(_impactMarkerDiameterKey) ??
          defaultImpactMarkerDiameterMm,
      developerMode:
          prefs.getBool(_developerKey) ?? AppSettings.defaultDeveloperMode,
      keepPhotosOnDevice: prefs.getBool(_keepPhotosKey) ?? false,
      recognitionDataConsent: prefs.getBool(_consentKey) ?? false,
      agreedConsentTextVersion: prefs.getInt(_consentVersionKey) ?? 0,
      consentedAt: prefs.getInt(_consentedAtKey),
      contrastThreshold:
          prefs.getDouble(_contrastKey) ??
          const AppSettings().contrastThreshold,
      scoreThreshold:
          prefs.getDouble(_scoreKey) ?? const AppSettings().scoreThreshold,
      lastFreeFaceId: prefs.getString(_freeFaceKey),
      lastFreeDistanceM: prefs.getDouble(_freeDistanceKey),
      lastFreeArrowsPerEnd: prefs.getInt(_freeArrowsKey),
      firstRunHintDismissed: prefs.getBool(_firstRunHintKey) ?? false,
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

  /// Sets the UI theme: system-following, or a forced light or
  /// dark override.
  Future<void> setThemeMode(ThemeMode themeMode) => _mutate(
    (settings) => settings.copyWith(themeMode: themeMode),
    (prefs) => prefs.setString(_themeKey, themeMode.name),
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

  /// Sets the magnifier lens's size (the long-press zoom circle).
  Future<void> setLensSize(LensSize lensSize) => _mutate(
    (settings) => settings.copyWith(lensSize: lensSize),
    (prefs) => prefs.setString(_lensSizeKey, lensSize.name),
  );

  /// Sets the equivalent arrow-shaft diameter used for impact
  /// markers when the equipment profile has no measured diameter.
  Future<void> setImpactMarkerDiameterMm(double value) => _mutate(
    (settings) => settings.copyWith(impactMarkerDiameterMm: value),
    (prefs) => prefs.setDouble(_impactMarkerDiameterKey, value),
  );

  Future<void> setDeveloperMode(bool value) => _mutate(
    (settings) => settings.copyWith(developerMode: value),
    (prefs) => prefs.setBool(_developerKey, value),
  );

  /// The keep-photos switch (developer): flips photo persistence
  /// for the device. The photo store swaps implementation when this
  /// changes — a transient→durable flip drains what memory holds
  /// onto disk (session_controller's photoStoreProvider).
  Future<void> setKeepPhotosOnDevice(bool value) => _mutate(
    (settings) => settings.copyWith(keepPhotosOnDevice: value),
    (prefs) => prefs.setBool(_keepPhotosKey, value),
  );

  /// Dismisses the first-run history hint for good (#109): the
  /// flag is write-once — nothing ever clears it, and the hint's
  /// other end (the first session existing) needs no flag at all.
  Future<void> dismissFirstRunHint() => _mutate(
    (settings) => settings.copyWith(firstRunHintDismissed: true),
    (prefs) => prefs.setBool(_firstRunHintKey, true),
  );

  /// Grants consent — only the consent screen calls this, recording
  /// the text version agreed to and when. The version + timestamp
  /// are the local half of the consent receipt the signed upload
  /// requests carry (#44); the server's D1 row is the controller's
  /// proof.
  ///
  /// Write order is the fail-safe: the receipt lands before the
  /// consent flag, so a crash between writes can leave a receipt
  /// without consent (harmless) but never consent without a receipt
  /// (#44 refuses to upload below the current text version). One
  /// clock read — the in-memory state and the persisted receipt must
  /// be the same instant.
  ///
  /// Android auto-backup can restore these prefs (consent included)
  /// onto a new device without its screen ever showing there —
  /// harmless by construction: the signing keypair never restores
  /// (Keystore-backed secure storage), and enrollment is the upload
  /// precondition, so a restored-consent device without a key does
  /// nothing until it enrolls, and enrollment is a fresh consent
  /// path anyway.
  Future<void> agreeRecognitionData() {
    final now = DateTime.now().millisecondsSinceEpoch ~/ 1000;
    return _mutate(
      (settings) => settings.copyWith(
        recognitionDataConsent: true,
        agreedConsentTextVersion: AppSettings.consentTextVersion,
        consentedAt: now,
      ),
      (prefs) async {
        await prefs.setInt(_consentVersionKey, AppSettings.consentTextVersion);
        await prefs.setInt(_consentedAtKey, now);
        await prefs.setBool(_consentKey, true);
      },
    );
  }

  /// Revokes consent — immediate, no dialog, no friction. The
  /// agreed-version history stays (a later re-enable re-shows the
  /// screen: a fresh consent act, never a stale one).
  Future<void> revokeRecognitionData() => _mutate(
    (settings) => settings.copyWith(recognitionDataConsent: false),
    (prefs) => prefs.setBool(_consentKey, false),
  );

  Future<void> setContrastThreshold(double value) => _mutate(
    (settings) => settings.copyWith(contrastThreshold: value),
    (prefs) => prefs.setDouble(_contrastKey, value),
  );

  Future<void> setScoreThreshold(double value) => _mutate(
    (settings) => settings.copyWith(scoreThreshold: value),
    (prefs) => prefs.setDouble(_scoreKey, value),
  );

  /// Records the free-practice setup the shooter just started, so
  /// the setup sheet pre-fills with it next time. Written on start,
  /// not on dropdown changes: what counts is the setup actually
  /// shot, not one fiddled with and abandoned.
  /// [arrowsPerEnd] is the slider position: 0 stores as the
  /// unlimited choice (#106), so it never collides with "nothing
  /// shot yet" (null).
  Future<void> setLastFreePractice({
    required String faceId,
    required double distanceM,
    required int arrowsPerEnd,
  }) => _mutate(
    (settings) => settings.copyWith(
      lastFreeFaceId: faceId,
      lastFreeDistanceM: distanceM,
      lastFreeArrowsPerEnd: arrowsPerEnd,
    ),
    (prefs) async {
      await prefs.setString(_freeFaceKey, faceId);
      await prefs.setDouble(_freeDistanceKey, distanceM);
      await prefs.setInt(_freeArrowsKey, arrowsPerEnd);
    },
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

/// The learned engine's model artifact, loaded once from the asset
/// bundle — on the main isolate, because recognition's background
/// isolates cannot read assets (`rootBundle` is a platform
/// channel). The loaded bytes travel with the engine across the
/// isolate port; the LiteRT compile itself is FFI and runs
/// anywhere.
final learnedModelBytesProvider = FutureProvider<Uint8List>(
  (ref) => loadLearnedModelAsset(),
);

/// The active recognition engine, derived from the persisted choice
/// and thresholds. Falls back to the peak engine while settings
/// load. The holes choice runs OpenCV where the native library loads
/// and the pure-Dart engine elsewhere — one algorithm, two
/// implementations, picked per device.
///
/// The hybrid (the default) runs the peak engine and the AI engine
/// concurrently and fuses their candidates; the AI choice runs the
/// learned engine alone for comparison. While the model asset loads
/// — and when it cannot be loaded — the learned engine declines per
/// run with the reason, so recognition fails visibly instead of
/// arrows being recorded under an engine that did not actually score
/// them.
final recognitionEngineProvider = Provider<ArrowRecognitionEngine>((ref) {
  final settings = ref.watch(settingsProvider).value;
  final contrast = settings?.contrastThreshold ?? 24;
  final choice = settings?.engine;

  LearnedArrowEngine learnedEngine() {
    final model = ref.watch(learnedModelBytesProvider);
    return LearnedArrowEngine(
      inference: model.maybeWhen(
        data: learnedInference,
        error: (error, _) =>
            decliningInference('the model asset could not be loaded ($error)'),
        orElse: () =>
            decliningInference('the model is still loading — recognize again'),
      ),
    );
  }

  PeakEngine peakEngine() => PeakEngine(
    contrastThreshold: contrast,
    scoreThreshold: settings?.scoreThreshold ?? 0.45,
  );

  if (choice == RecognitionEngineChoice.hybrid) {
    return HybridArrowEngine(primary: peakEngine(), secondary: learnedEngine());
  }
  if (choice == RecognitionEngineChoice.ai) return learnedEngine();
  return switch (choice) {
    RecognitionEngineChoice.holes =>
      OpenCvEngine.isAvailable
          ? OpenCvEngine(contrastThreshold: contrast)
          : DartCvEngine(contrastThreshold: contrast),
    _ => peakEngine(),
  };
});

/// Task B's learned aligner artifact, loaded on the main isolate
/// (background isolates cannot read assets).
final rimModelBytesProvider = FutureProvider<Uint8List>(
  (ref) => loadLearnedRimModelAsset(),
);

/// The learned single-face estimator when the neural or arbitrated
/// calibration is selected and its asset is ready. Null means the
/// contour chain runs alone — the forced-contour mode, and the
/// loading/error fallback.
final learnedRimEstimatorProvider = Provider<RimEstimator?>((ref) {
  final settings = ref.watch(settingsProvider).value;
  final calibration = settings?.calibration;
  if (calibration != CalibrationMode.neural &&
      calibration != CalibrationMode.auto) {
    return null;
  }
  final model = ref.watch(rimModelBytesProvider);
  return model.maybeWhen(
    data: (bytes) => LearnedRimEstimator(inference: learnedRimInference(bytes)),
    orElse: () => null,
  );
});
