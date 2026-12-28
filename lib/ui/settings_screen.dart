import 'dart:async' show unawaited;
import 'dart:io';
import 'dart:math' as math;

import 'package:file_picker/file_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../app_info.dart';
import '../db/backup.dart';
import '../db/database.dart';
import '../domain/rounds.dart';
import '../domain/target_face.dart';
import '../l10n/app_localizations.dart';
import '../service/admin_gate.dart';
import 'about_screen.dart';
import 'admin_screen.dart';
import 'enrollment_screen.dart';
import 'impact_marker.dart';
import 'magnifier_lens.dart';
import 'photo_scoring_help.dart';
import 'session_controller.dart';
import 'settings_controller.dart';
import 'settings_group.dart';
import 'wa_colors.dart';

/// Recognition provider settings: which engine proposes arrows, how
/// the photo calibration is obtained, the theme, the UI language,
/// and — in developer mode — the calibration and detector
/// thresholds. The engines
/// are kept explorable by design: the per-arrow engine id records
/// the choice so accuracy can be compared in real use.
/// The localized word for a lens size — the slider's term label.
String _lensSizeTerm(AppLocalizations l10n, LensSize size) => switch (size) {
  LensSize.small => l10n.lensSizeSmall,
  LensSize.medium => l10n.lensSizeMedium,
  LensSize.large => l10n.lensSizeLarge,
  LensSize.xlarge => l10n.lensSizeExtraLarge,
};

/// A selector label that stays on one line. At a large font the
/// segment's fixed width may be tighter than the word; scale it
/// down just enough instead of wrapping mid-word (#132).
Widget _segmentLabel(String text) =>
    FittedBox(fit: BoxFit.scaleDown, child: Text(text, softWrap: false));

/// The magnifier's size vocabulary in a slider that shows a live
/// size popup while it is dragged: a lens-shaped bubble centered
/// horizontally on the screen, floating above the slider. The
/// popup is transient — it exists only between onChangeStart and
/// onChangeEnd.
class _LensSizeSlider extends StatefulWidget {
  const _LensSizeSlider({
    required this.value,
    required this.label,
    required this.onChanged,
  });

  final LensSize value;
  final String label;
  final ValueChanged<LensSize> onChanged;

  @override
  State<_LensSizeSlider> createState() => _LensSizeSliderState();
}

class _LensSizeSliderState extends State<_LensSizeSlider> {
  OverlayEntry? _entry;
  ValueNotifier<LensSize>? _size;

  void _removePreview() {
    _entry?.remove();
    _entry = null;
    _size?.dispose();
    _size = null;
  }

  void _startPreview(LensSize size) {
    _removePreview();
    final overlay = Overlay.of(context);
    final overlayBox = overlay.context.findRenderObject()! as RenderBox;
    final sliderBox = context.findRenderObject()! as RenderBox;
    final topLeft = sliderBox.localToGlobal(Offset.zero, ancestor: overlayBox);
    final notifier = _size = ValueNotifier(size);
    _entry = OverlayEntry(
      builder: (context) => ValueListenableBuilder<LensSize>(
        valueListenable: notifier,
        builder: (context, size, _) {
          final diameter = size.diameter;
          return Positioned(
            left: (overlayBox.size.width - diameter) / 2,
            top: math.max(8, topLeft.dy - diameter - 16),
            child: _LensPreviewBubble(size: size),
          );
        },
      ),
    );
    overlay.insert(_entry!);
  }

  @override
  void dispose() {
    _removePreview();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Slider(
      key: const ValueKey('lens-size-choice'),
      max: LensSize.values.length - 1,
      divisions: LensSize.values.length - 1,
      value: widget.value.index.toDouble(),
      label: widget.label,
      onChanged: (value) {
        final size = LensSize.values[value.round()];
        _size?.value = size;
        widget.onChanged(size);
      },
      onChangeStart: (value) => _startPreview(LensSize.values[value.round()]),
      onChangeEnd: (_) => _removePreview(),
    );
  }
}

/// The popup's content: the real lens over a sample target at the
/// dragged size.
class _LensPreviewBubble extends StatelessWidget {
  const _LensPreviewBubble({required this.size});

  final LensSize size;

  static const double _sampleSide = 132;

  @override
  Widget build(BuildContext context) {
    const sample = SizedBox(
      width: _sampleSide,
      height: _sampleSide,
      child: CustomPaint(painter: _SampleTargetPainter()),
    );
    return MagnifierLens(
      key: const ValueKey('lens-preview-lens'),
      focalPoint: const Offset(_sampleSide / 2, _sampleSide / 2),
      contentSize: const Size.square(_sampleSide),
      diameter: size.diameter,
      child: sample,
    );
  }
}

/// The preview's sample: the WA color bands with two arrow holes,
/// so the magnification reads at a glance.
class _SampleTargetPainter extends CustomPainter {
  const _SampleTargetPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = size.shortestSide / 2;
    final bands = [
      (1.0, waRingColor(1)),
      (0.8, waRingColor(3)),
      (0.6, waRingColor(5)),
      (0.4, waRingColor(7)),
      (0.2, waRingColor(9)),
    ];
    for (final (fraction, color) in bands) {
      canvas.drawCircle(center, radius * fraction, Paint()..color = color);
    }
    final hole = Paint()..color = const Color(0xCC000000);
    canvas.drawCircle(center + Offset(radius * 0.35, -radius * 0.2), 3, hole);
    canvas.drawCircle(center + Offset(-radius * 0.3, radius * 0.25), 3, hole);
  }

  @override
  bool shouldRepaint(_SampleTargetPainter oldDelegate) => false;
}

/// The consent screen (#43): the program's terms before the toggle
/// flips. Shown on every switch-on — a fresh consent act, never a
/// stale one — with the full policy linked for the detail the
/// screen deliberately omits. Also the #67 re-prompt's content:
/// the stale-consent presenter below shows it, so a material text
/// change reaches an already-consented device, not only fresh
/// opt-ins.
Future<void> _showConsentDialog(BuildContext context, WidgetRef ref) async {
  final l10n = AppLocalizations.of(context)!;
  final agreed = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: Text(l10n.consentTitle),
      content: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(l10n.consentWhat),
            const SizedBox(height: 12),
            Text(l10n.consentRights),
            const SizedBox(height: 12),
            Text(l10n.consentNot),
            const SizedBox(height: 12),
            Text(l10n.consentClosing),
            TextButton(
              key: const ValueKey('consent-policy-link'),
              onPressed: () => launchUrl(
                Uri.parse(privacyPolicyUrl),
                mode: LaunchMode.externalApplication,
              ),
              child: Text(l10n.consentPolicyLink),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          key: const ValueKey('consent-cancel'),
          onPressed: () => Navigator.of(dialogContext).pop(false),
          child: Text(l10n.cancel),
        ),
        FilledButton(
          key: const ValueKey('consent-agree'),
          onPressed: () => Navigator.of(dialogContext).pop(true),
          child: Text(l10n.consentEnable),
        ),
      ],
    ),
  );
  if (agreed ?? false) {
    await ref.read(settingsProvider.notifier).agreeRecognitionData();
  }
}

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context)!;
    final settingsAsync = ref.watch(settingsProvider);
    // The verified-admin gate (#49): last-known or freshly checked —
    // never developer mode, which says nothing about admin rights.
    // When it opens, it carries the pending-enrollment count — the
    // thin app's whole admin workload, one number on the tile.
    final gate = ref.watch(adminGateProvider).value;
    final adminEntryVisible = gate?.isAdmin ?? false;

    return Scaffold(
      appBar: AppBar(title: Text(l10n.settingsTitle)),
      body: settingsAsync.maybeWhen(
        data: (settings) => ListView(
          padding: const EdgeInsets.only(bottom: 16),
          children: [
            // A bare group: the tile is the entry, and the screen
            // it pushes names itself in its app bar.
            SettingsSection(
              children: [
                ListTile(
                  key: const ValueKey('about-entry'),
                  title: Text(l10n.aboutTitle),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const AboutScreen(),
                    ),
                  ),
                ),
              ],
            ),
            // #67: a superseded consent re-prompts here. The
            // prompt follows consent itself, not the
            // recognition-data section's placement below — stored
            // consent outlives that developer-mode gate, and a
            // paused consent must stay answerable.
            const _StaleConsentPrompt(),
            SettingsSection(
              label: l10n.unitsTitle,
              children: [
                Padding(
                  padding: SettingsSection.blockPadding,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SegmentedButton<UnitSystem>(
                        key: const ValueKey('unit-system-choice'),
                        expandedInsets: EdgeInsets.zero,
                        showSelectedIcon: false,
                        segments: [
                          ButtonSegment(
                            value: UnitSystem.imperial,
                            label: _segmentLabel(l10n.unitsImperial),
                          ),
                          ButtonSegment(
                            value: UnitSystem.metric,
                            label: _segmentLabel(l10n.unitsMetric),
                          ),
                        ],
                        selected: {settings.unitSystem},
                        onSelectionChanged: (selection) => ref
                            .read(settingsProvider.notifier)
                            .setUnitSystem(selection.first),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        l10n.unitsDescription,
                        style: theme.textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
              ],
            ),
            SettingsSection(
              label: l10n.themeTitle,
              children: [
                Padding(
                  padding: SettingsSection.blockPadding,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SegmentedButton<ThemeMode>(
                        key: const ValueKey('theme-choice'),
                        expandedInsets: EdgeInsets.zero,
                        showSelectedIcon: false,
                        segments: [
                          ButtonSegment(
                            value: ThemeMode.system,
                            label: _segmentLabel(l10n.themeSystem),
                          ),
                          ButtonSegment(
                            value: ThemeMode.light,
                            label: _segmentLabel(l10n.themeLight),
                          ),
                          ButtonSegment(
                            value: ThemeMode.dark,
                            label: _segmentLabel(l10n.themeDark),
                          ),
                        ],
                        selected: {settings.themeMode},
                        onSelectionChanged: (selection) => ref
                            .read(settingsProvider.notifier)
                            .setThemeMode(selection.first),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        l10n.themeDescription,
                        style: theme.textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
              ],
            ),
            SettingsSection(
              label: l10n.lensSizeTitle,
              children: [
                Padding(
                  padding: SettingsSection.blockPadding,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // The term above the slider — where Material 3
                      // puts a slider's value — and again in the
                      // bubble on the thumb while dragging.
                      Text(
                        _lensSizeTerm(l10n, settings.lensSize),
                        key: const ValueKey('lens-size-term'),
                        style: theme.textTheme.labelLarge,
                      ),
                      _LensSizeSlider(
                        value: settings.lensSize,
                        label: _lensSizeTerm(l10n, settings.lensSize),
                        onChanged: (size) => ref
                            .read(settingsProvider.notifier)
                            .setLensSize(size),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        l10n.lensSizeDescription,
                        style: theme.textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
              ],
            ),
            SettingsSection(
              label: l10n.impactMarkerSizeTitle,
              children: [
                Padding(
                  padding: SettingsSection.blockPadding,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        alignment: WrapAlignment.spaceBetween,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            l10n.impactMarkerSizeValue(
                              settings.impactMarkerDiameterMm.toStringAsFixed(
                                1,
                              ),
                            ),
                            key: const ValueKey('marker-size-value'),
                            style: theme.textTheme.labelLarge,
                          ),
                          TextButton(
                            key: const ValueKey('marker-size-reset'),
                            onPressed:
                                settings.impactMarkerDiameterMm ==
                                    defaultImpactMarkerDiameterMm
                                ? null
                                : () => ref
                                      .read(settingsProvider.notifier)
                                      .setImpactMarkerDiameterMm(
                                        defaultImpactMarkerDiameterMm,
                                      ),
                            child: Text(l10n.impactMarkerSizeReset),
                          ),
                        ],
                      ),
                      _MarkerSizeSlider(
                        value: settings.impactMarkerDiameterMm,
                        onChanged: (value) => ref
                            .read(settingsProvider.notifier)
                            .setImpactMarkerDiameterMm(value),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        l10n.impactMarkerSizeDescription,
                        style: theme.textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
              ],
            ),
            SettingsSection(
              label: l10n.languageTitle,
              children: [
                // The row shows the current choice (system default or
                // the language's own name); the dialog picks, endonyms
                // shown in their own language on purpose.
                ListTile(
                  key: const ValueKey('language-choice'),
                  title: Text(l10n.languageLabel),
                  subtitle: Text(
                    settings.languageCode == null
                        ? l10n.languageSystemDefault
                        : AppSettings.languages
                              .singleWhere(
                                (l) => l.code == settings.languageCode,
                              )
                              .endonym,
                  ),
                  onTap: () =>
                      _pickLanguage(context, ref, settings.languageCode),
                ),
              ],
            ),
            // The operator surface (#36), reachable only on devices
            // the service itself verifies as admins (#49 — the gate
            // above; this supersedes #46's developer-mode placement
            // for this entry). A bare group like About: the tile is
            // the entry, the screen it pushes names itself.
            if (adminEntryVisible)
              SettingsSection(
                children: [
                  ListTile(
                    key: const ValueKey('admin-section'),
                    leading: const Icon(Icons.admin_panel_settings_outlined),
                    title: Text(l10n.adminTitle),
                    // The count replaces the description while
                    // requests wait — the number is the workload;
                    // the list and the decision live in the CLI.
                    subtitle: Text(
                      (gate?.pendingEnrollments ?? 0) > 0
                          ? l10n.adminPendingCount(gate!.pendingEnrollments)
                          : l10n.adminDescription,
                    ),
                    onTap: () async {
                      await Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => const AdminScreen(),
                        ),
                      );
                      // Credentials may have changed inside (a new
                      // token, a rotation) — re-check the gate.
                      ref.invalidate(adminGateProvider);
                    },
                  ),
                ],
              ),
            SettingsSection(
              label: l10n.taskASectionTitle,
              onHelp: () => showPhotoScoringHelp(context),
              helpKey: const ValueKey('impact-help'),
              helpTooltip: l10n.helpTooltip,
              children: [
                Padding(
                  padding: SettingsSection.blockPadding,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SegmentedButton<RecognitionEngineChoice>(
                        key: const ValueKey('engine-choice'),
                        expandedInsets: EdgeInsets.zero,
                        showSelectedIcon: false,
                        segments: [
                          ButtonSegment(
                            value: RecognitionEngineChoice.hybrid,
                            label: _segmentLabel('Hybrid'),
                          ),
                          ButtonSegment(
                            value: RecognitionEngineChoice.peak,
                            label: _segmentLabel('Peak'),
                          ),
                          ButtonSegment(
                            value: RecognitionEngineChoice.holes,
                            label: _segmentLabel('Holes'),
                          ),
                          ButtonSegment(
                            value: RecognitionEngineChoice.ai,
                            label: _segmentLabel(l10n.engineAiLabel),
                          ),
                        ],
                        selected: {settings.engine},
                        onSelectionChanged: (selection) => ref
                            .read(settingsProvider.notifier)
                            .setEngine(selection.first),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        _engineDescription(l10n),
                        style: theme.textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
              ],
            ),
            SettingsSection(
              label: l10n.developerModeTitle,
              children: [
                SwitchListTile(
                  key: const ValueKey('developer-mode-toggle'),
                  title: Text(l10n.developerModeTitle),
                  subtitle: Text(l10n.developerModeDescription),
                  value: settings.developerMode,
                  onChanged: (value) => ref
                      .read(settingsProvider.notifier)
                      .setDeveloperMode(value),
                ),
                if (settings.developerMode) ...[
                  // Task B's calibration controls.
                  Padding(
                    padding: SettingsSection.blockPadding,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                l10n.taskBSectionTitle,
                                style: theme.textTheme.labelLarge,
                              ),
                            ),
                            IconButton(
                              key: const ValueKey('alignment-help'),
                              tooltip: l10n.helpTooltip,
                              icon: const Icon(Icons.help_outline),
                              onPressed: () => showPhotoScoringHelp(context),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        SegmentedButton<CalibrationMode>(
                          showSelectedIcon: false,
                          expandedInsets: EdgeInsets.zero,
                          key: const ValueKey('calibration-choice'),
                          segments: [
                            ButtonSegment(
                              value: CalibrationMode.manual,
                              label: _segmentLabel(l10n.calibrationManual),
                            ),
                            ButtonSegment(
                              value: CalibrationMode.auto,
                              label: _segmentLabel(l10n.calibrationAuto),
                            ),
                            ButtonSegment(
                              value: CalibrationMode.contour,
                              label: _segmentLabel(l10n.calibrationContour),
                            ),
                            ButtonSegment(
                              value: CalibrationMode.neural,
                              label: _segmentLabel(l10n.calibrationNeural),
                            ),
                          ],
                          selected: {settings.calibration},
                          onSelectionChanged: (selection) => ref
                              .read(settingsProvider.notifier)
                              .setCalibration(selection.first),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          l10n.calibrationDescription,
                          style: theme.textTheme.bodySmall,
                        ),
                        if (settings.calibration == CalibrationMode.neural) ...[
                          const SizedBox(height: 4),
                          Text(
                            l10n.calibrationNeuralNote,
                            style: theme.textTheme.bodySmall,
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SettingsDivider(),
                  // The recognition-data rows (#115), formerly a
                  // card of their own: they live and die with this
                  // box's toggle, so they are its children. Placement
                  // only — the re-gate's invariant stays: stored
                  // consent is untouched by the gate (a consented
                  // device keeps its receipt, recording and the
                  // upload queue keep running), and the rows return
                  // when the toggle comes back on.
                  // The consent gate (#43): off until agreed through
                  // the consent screen, revocable anytime. Nothing
                  // uploads without it.
                  SwitchListTile(
                    key: const ValueKey('recognition-data-toggle'),
                    title: Text(l10n.recognitionDataToggleTitle),
                    subtitle: Text(l10n.recognitionDataToggleDescription),
                    value: settings.recognitionDataConsent,
                    onChanged: (value) {
                      if (value) {
                        unawaited(_showConsentDialog(context, ref));
                      } else {
                        unawaited(
                          ref
                              .read(settingsProvider.notifier)
                              .revokeRecognitionData(),
                        );
                        // #44: revocation drops not-yet-uploaded queue
                        // entries — records collected under the revoked
                        // consent never ride a later consent act.
                        // Uploaded ones stay the service's until
                        // delete-my-data.
                        unawaited(ref.read(uploadQueueProvider).dropPending());
                      }
                    },
                  ),
                  // The archer's half (#42): both enrollment doors,
                  // reachable only once consent is granted — no
                  // network call before the opt-in.
                  if (settings.recognitionDataConsent) ...[
                    const SettingsDivider(),
                    ListTile(
                      key: const ValueKey('enrollment-entry'),
                      leading: const Icon(Icons.qr_code),
                      title: Text(l10n.enrollmentTitle),
                      subtitle: Text(l10n.enrollmentDescription),
                      onTap: () async {
                        await Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => const EnrollmentScreen(),
                          ),
                        );
                        // A promotion (or the fresh start) may have
                        // changed this device's credentials — re-check.
                        ref.invalidate(adminGateProvider);
                      },
                    ),
                  ],
                  // The M0 record switch retired with #44: recording
                  // follows consent alone (the consent screen is the
                  // opt-in; a separate developer toggle was friction
                  // that left consented devices producing no sidecars).
                  // The keep-photos switch below is a different, living
                  // half: it gates *persistence*, not recording.
                  const SettingsDivider(),
                  SwitchListTile(
                    key: const ValueKey('keep-photos-toggle'),
                    title: Text(l10n.keepPhotosTitle),
                    subtitle: Text(l10n.keepPhotosDescription),
                    value: settings.keepPhotosOnDevice,
                    onChanged: (value) => ref
                        .read(settingsProvider.notifier)
                        .setKeepPhotosOnDevice(value),
                  ),
                  Padding(
                    padding: SettingsSection.blockPadding,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          l10n.contrastThresholdLabel(
                            settings.contrastThreshold.round(),
                          ),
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
                          l10n.scoreThresholdLabel(
                            settings.scoreThreshold.toStringAsFixed(2),
                          ),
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
                    ),
                  ),
                ],
              ],
            ),
            SettingsSection(
              label: l10n.dataSectionTitle,
              children: [
                // Data portability (#40): the whole dataset out through
                // the share sheet, back in through the file picker.
                ListTile(
                  key: const ValueKey('export-data'),
                  title: Text(l10n.exportDataTitle),
                  subtitle: Text(l10n.exportDataDescription),
                  onTap: () => _exportData(context, ref),
                ),
                const SettingsDivider(),
                ListTile(
                  key: const ValueKey('import-data'),
                  title: Text(l10n.importDataTitle),
                  subtitle: Text(l10n.importDataDescription),
                  onTap: () => _importData(context, ref),
                ),
              ],
            ),
          ],
        ),
        orElse: () => const Center(child: CircularProgressIndicator()),
      ),
    );
  }

  /// The engine section's description line: the hybrid and the
  /// individual engines' honest lines. Engine names are proper nouns
  /// and stay as-is.
  String _engineDescription(AppLocalizations l10n) =>
      '${l10n.engineDescription} ${l10n.engineAiDescription}';

  Future<void> _exportData(BuildContext context, WidgetRef ref) async {
    // Resolved before the async gaps.
    final l10n = AppLocalizations.of(context)!;
    final messenger = ScaffoldMessenger.of(context);
    final info = ref.read(packageInfoProvider).value;
    try {
      final archive = await exportBackup(
        db: ref.read(databaseProvider),
        photoStore: ref.read(photoStoreProvider),
        tempDirectory: getTemporaryDirectory,
        appVersion: info == null ? 'unknown' : appVersionString(info),
      );
      await SharePlus.instance.share(
        ShareParams(title: l10n.exportDataTitle, files: [XFile(archive.path)]),
      );
    } on Object catch (error) {
      messenger.showSnackBar(
        SnackBar(content: Text(l10n.exportFailed('$error'))),
      );
    }
  }

  Future<void> _importData(BuildContext context, WidgetRef ref) async {
    // Resolved before the async gaps.
    final l10n = AppLocalizations.of(context)!;
    final messenger = ScaffoldMessenger.of(context);
    // A running session syncs into the database continuously —
    // replacing the database underneath it loses data by
    // construction. Unreachable through today's navigation
    // (settings hides while a session runs), but future entry
    // points inherit the guard for free.
    if (ref.read(sessionProvider) != null) {
      messenger.showSnackBar(SnackBar(content: Text(l10n.importSessionActive)));
      return;
    }
    // file_picker 13: the single-file static — a PlatformFile or
    // null on cancel, a better fit for the one-zip import than the
    // multi-file API it replaces.
    final file = await FilePicker.pickFile(
      type: FileType.custom,
      allowedExtensions: ['zip'],
    );
    final path = file?.path;
    if (path == null || !context.mounted) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(l10n.importConfirmTitle),
        content: Text(l10n.importConfirmBody),
        actions: [
          TextButton(
            key: const ValueKey('import-cancel'),
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            key: const ValueKey('import-confirm'),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(l10n.importConfirmAction),
          ),
        ],
      ),
    );
    if (confirmed ?? false) {
      await _restoreBackup(
        ref,
        l10n: l10n,
        messenger: messenger,
        archive: File(path),
      );
    }
  }

  Future<void> _restoreBackup(
    WidgetRef ref, {
    required AppLocalizations l10n,
    required ScaffoldMessengerState messenger,
    required File archive,
  }) async {
    final developerMode =
        ref.read(settingsProvider).value?.developerMode ?? false;
    String detailFor(BackupException error) =>
        developerMode && error.detail != null ? ' (${error.detail})' : '';
    try {
      await restoreBackup(
        archiveFile: archive,
        db: ref.read(databaseProvider),
        databaseFile: await AppDatabase.defaultFile(),
        photoStore: ref.read(photoStoreProvider),
        tempDirectory: getTemporaryDirectory,
      );
      // The live connection is closed — a fresh one over the
      // replaced file, cascading to the repository and every
      // stream that watches it.
      ref.invalidate(databaseProvider);
      messenger.showSnackBar(SnackBar(content: Text(l10n.importSuccess)));
    } on BackupException catch (error) {
      final String message;
      switch (error.reason) {
        case BackupFailureReason.notBackup:
        case BackupFailureReason.malformed:
          message = l10n.importNotBackup;
        case BackupFailureReason.newerSchema:
          message = l10n.importNewerSchema;
        case BackupFailureReason.corrupt:
          message = l10n.importCorrupt;
      }
      messenger.showSnackBar(
        SnackBar(content: Text('$message${detailFor(error)}')),
      );
    } on Object catch (error) {
      messenger.showSnackBar(
        SnackBar(content: Text(l10n.importFailed('$error'))),
      );
    }
  }

  Future<void> _pickLanguage(
    BuildContext context,
    WidgetRef ref,
    String? current,
  ) {
    final l10n = AppLocalizations.of(context)!;
    return showDialog<void>(
      context: context,
      builder: (dialogContext) => SimpleDialog(
        title: Text(l10n.languageLabel),
        children: [
          SimpleDialogOption(
            key: const ValueKey('language-system'),
            onPressed: () {
              Navigator.of(dialogContext).pop();
              unawaited(
                ref.read(settingsProvider.notifier).setLanguageCode(null),
              );
            },
            child: Text(l10n.languageSystemDefault),
          ),
          for (final language in AppSettings.languages)
            SimpleDialogOption(
              key: ValueKey('language-${language.code}'),
              onPressed: () {
                Navigator.of(dialogContext).pop();
                unawaited(
                  ref
                      .read(settingsProvider.notifier)
                      .setLanguageCode(language.code),
                );
              },
              child: Text(language.endonym),
            ),
        ],
      ),
    );
  }
}

/// Re-prompts a superseded consent (#67): consent is on but was
/// agreed against an older text version, so the upload path is
/// paused ([AppSettings.consentStale]). Presents the consent
/// screen once per settings visit — cancel keeps the stored
/// (paused) consent, the next visit or the toggle's switch-on
/// path re-presents, and agreeing refreshes the receipt to the
/// current version. Renders nothing.
class _StaleConsentPrompt extends ConsumerStatefulWidget {
  const _StaleConsentPrompt();

  @override
  ConsumerState<_StaleConsentPrompt> createState() =>
      _StaleConsentPromptState();
}

class _StaleConsentPromptState extends ConsumerState<_StaleConsentPrompt> {
  bool _prompted = false;

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(settingsProvider).value;
    if (!_prompted && settings != null && settings.consentStale) {
      // One prompt per visit — a plain field, not setState: the
      // dialog is the side effect, nothing here rebuilds on it.
      _prompted = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) unawaited(_showConsentDialog(context, ref));
      });
    }
    return const SizedBox.shrink();
  }
}

/// The impact-marker diameter slider. While it is dragged, a
/// transient bubble above it shows the live value and the same
/// equivalent shaft on a 40 cm and a 122 cm face — the two cases
/// whose relative marker size differs most. The bubble exists only
/// between onChangeStart and onChangeEnd.
class _MarkerSizeSlider extends StatefulWidget {
  const _MarkerSizeSlider({required this.value, required this.onChanged});

  final double value;
  final ValueChanged<double> onChanged;

  @override
  State<_MarkerSizeSlider> createState() => _MarkerSizeSliderState();
}

class _MarkerSizeSliderState extends State<_MarkerSizeSlider> {
  static const double _maxBubbleWidth = 340;

  OverlayEntry? _entry;
  ValueNotifier<double>? _diameter;

  void _removePreview() {
    _entry?.remove();
    _entry = null;
    _diameter?.dispose();
    _diameter = null;
  }

  void _startPreview(double value) {
    _removePreview();
    final overlay = Overlay.of(context);
    final overlayBox = overlay.context.findRenderObject()! as RenderBox;
    final sliderBox = context.findRenderObject()! as RenderBox;
    final topLeft = sliderBox.localToGlobal(Offset.zero, ancestor: overlayBox);
    final width = math.max(
      0.0,
      math.min(_maxBubbleWidth, overlayBox.size.width - 32),
    );
    final notifier = _diameter = ValueNotifier(value);
    _entry = OverlayEntry(
      builder: (context) => ValueListenableBuilder<double>(
        valueListenable: notifier,
        builder: (context, diameter, _) => IgnorePointer(
          child: CustomSingleChildLayout(
            delegate: _MarkerPopupLayout(
              sliderTopLeft: topLeft,
              sliderSize: sliderBox.size,
            ),
            child: _MarkerPreviewBubble(diameterMm: diameter, width: width),
          ),
        ),
      ),
    );
    overlay.insert(_entry!);
  }

  @override
  void dispose() {
    _removePreview();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return Slider(
      key: const ValueKey('marker-size-slider'),
      min: minImpactMarkerDiameterMm,
      max: maxImpactMarkerDiameterMm,
      divisions: ((maxImpactMarkerDiameterMm - minImpactMarkerDiameterMm) / 0.1)
          .round(),
      value: widget.value
          .clamp(minImpactMarkerDiameterMm, maxImpactMarkerDiameterMm)
          .toDouble(),
      label: l10n.impactMarkerSizeValue(widget.value.toStringAsFixed(1)),
      onChanged: (value) {
        _diameter?.value = value;
        widget.onChanged(value);
      },
      onChangeStart: _startPreview,
      onChangeEnd: (_) => _removePreview(),
    );
  }
}

/// The transient marker-size popup: live value above the two face
/// previews.
class _MarkerPreviewBubble extends StatelessWidget {
  const _MarkerPreviewBubble({required this.diameterMm, required this.width});

  final double diameterMm;
  final double width;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context)!;
    return SizedBox(
      width: width,
      child: Material(
        key: const ValueKey('marker-size-popup'),
        elevation: 8,
        borderRadius: BorderRadius.circular(16),
        color: theme.colorScheme.surfaceContainerHigh,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                l10n.impactMarkerSizeValue(diameterMm.toStringAsFixed(1)),
                key: const ValueKey('marker-popup-value'),
                style: theme.textTheme.titleMedium,
              ),
              const SizedBox(height: 8),
              _MarkerPreview(
                key: const ValueKey('marker-preview'),
                diameterMm: diameterMm,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Places the marker popup above the slider when it fits, and
/// below it otherwise, centered horizontally and kept on-screen.
/// The delegate sees the bubble's laid-out size, so there is no
/// estimated height to drift with font scale.
class _MarkerPopupLayout extends SingleChildLayoutDelegate {
  const _MarkerPopupLayout({
    required this.sliderTopLeft,
    required this.sliderSize,
  });

  final Offset sliderTopLeft;
  final Size sliderSize;

  static const double _margin = 8;
  static const double _gap = 16;

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) =>
      BoxConstraints.loose(constraints.biggest);

  @override
  Offset getPositionForChild(Size size, Size childSize) {
    final aboveTop = sliderTopLeft.dy - childSize.height - _gap;
    final belowTop = sliderTopLeft.dy + sliderSize.height + _gap;
    final maxTop = math.max(_margin, size.height - childSize.height - _margin);
    final top = aboveTop >= _margin ? aboveTop : math.min(belowTop, maxTop);
    final maxLeft = math.max(_margin, size.width - childSize.width - _margin);
    final left = ((size.width - childSize.width) / 2).clamp(_margin, maxLeft);
    return Offset(left, top);
  }

  @override
  bool shouldRelayout(_MarkerPopupLayout oldDelegate) =>
      sliderTopLeft != oldDelegate.sliderTopLeft ||
      sliderSize != oldDelegate.sliderSize;
}

/// The marker-size preview: a close-up of the yellow center ring
/// on a 40 cm face and a 122 cm face. The whole-face preview made
/// the physical marker sub-pixel, so the slider appeared to do
/// nothing; the close-up keeps the same physical ratio at a
/// visible scale.
class _MarkerPreview extends StatelessWidget {
  const _MarkerPreview({super.key, required this.diameterMm});

  final double diameterMm;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: _MarkerPreviewFace(face: face40Single, diameterMm: diameterMm),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: _MarkerPreviewFace(
            face: metricFace122,
            diameterMm: diameterMm,
          ),
        ),
      ],
    );
  }
}

class _MarkerPreviewFace extends StatelessWidget {
  const _MarkerPreviewFace({required this.face, required this.diameterMm});

  final TargetFace face;
  final double diameterMm;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        SizedBox(
          width: double.infinity,
          height: 112,
          child: CustomPaint(
            painter: _MarkerPreviewPainter(face: face, diameterMm: diameterMm),
          ),
        ),
        const SizedBox(height: 4),
        Text(
          face.name,
          style: Theme.of(context).textTheme.bodySmall,
          textAlign: TextAlign.center,
        ),
      ],
    );
  }
}

class _MarkerPreviewPainter extends CustomPainter {
  const _MarkerPreviewPainter({required this.face, required this.diameterMm});

  final TargetFace face;
  final double diameterMm;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final yellowRadius = math.min(size.width, size.height) / 2 * 0.82;
    final yellowFraction = face.zoneOuterRadiusFraction(0);
    // The yellow center is the marker's backdrop, so the white
    // fill and dark rim stay readable. A thin dark edge separates
    // the close-up from the popup surface.
    canvas.drawCircle(
      center,
      yellowRadius + 1,
      Paint()..color = const Color(0x33000000),
    );
    canvas.drawCircle(
      center,
      yellowRadius,
      Paint()..color = faceRingColor(face, face.zoneValue(0)),
    );
    // Physical ratio without the on-face legibility floor: at
    // preview scale the floor would pin every slider value to the
    // same size. The close-up itself provides the magnification.
    final markerRadius =
        yellowRadius *
        impactMarkerNormalizedRadius(face, diameterMm: diameterMm) /
        yellowFraction;
    paintImpactMarker(canvas, center, markerRadius, dimmed: false);
  }

  @override
  bool shouldRepaint(_MarkerPreviewPainter oldDelegate) =>
      oldDelegate.face != face || oldDelegate.diameterMm != diameterMm;
}
