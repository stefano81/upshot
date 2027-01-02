import 'dart:async' show unawaited;
import 'dart:convert' show JsonEncoder, utf8;
import 'dart:math' as math;
import 'dart:typed_data' show Uint8List;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_symbols_icons/material_symbols_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';
import 'package:uuid/uuid.dart';

import '../domain/countback.dart';
import '../domain/holes.dart';
import '../domain/scoring_session.dart';
import '../domain/session.dart';
import '../domain/stats.dart';
import '../domain/target_face.dart';
import '../l10n/app_localizations.dart';
import '../photos/run_record.dart';
import 'capture_screen.dart';
import 'impact_marker.dart';
import 'magnifier_lens.dart';
import 'photo_scoring_help.dart';
import 'photo_scoring_view.dart';
import 'session_controller.dart';
import 'session_reflection_screen.dart';
import 'session_stats_view.dart';
import 'session_title.dart';
import 'settings_controller.dart';
import 'target_face_view.dart';
import 'units.dart';
import 'wa_colors.dart';

class ScoringScreen extends ConsumerWidget {
  const ScoringScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(sessionProvider)!;
    // #105: back parks the session — home, with the live session
    // closed into history for one-tap resume. Scoring is the app's
    // root (main.dart swaps screens on session state), so there is
    // no route beneath for back to pop; without this it would fall
    // through to the default app exit. Deliberately unprompted: a
    // session parked mid-end by an accidental gesture resumes in
    // one tap, losing nothing.
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        ref.read(sessionProvider.notifier).parkSession();
      },
      child: switch (session.phase) {
        SessionPhase.practice => _PracticeView(session: session),
        SessionPhase.scoring => _ScoringView(session: session),
        SessionPhase.complete => _SummaryView(session: session),
      },
    );
  }
}

// ---------------------------------------------------------------------------
// Practice view
// ---------------------------------------------------------------------------

class _PracticeView extends ConsumerWidget {
  const _PracticeView({required this.session});

  final ScoringSession session;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colorScheme = Theme.of(context).colorScheme;
    final l10n = AppLocalizations.of(context)!;
    final practiceIndex = session.currentPracticeEndIndex + 1;
    final endLabel = session.currentPracticeEndIndex < session.practiceEndsTotal
        ? l10n.practiceEndLabelTotal(practiceIndex, session.practiceEndsTotal)
        : l10n.practiceEndLabel(practiceIndex);

    return Scaffold(
      appBar: AppBar(
        backgroundColor: colorScheme.primaryContainer,
        foregroundColor: colorScheme.onPrimaryContainer,
        title: Text(l10n.practiceTitle(session.roundName!)),
        actions: _inputActions(context, ref, face: session.face),
      ),
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              child: Row(
                children: [
                  Expanded(
                    child: _EndPanel(
                      label: endLabel,
                      completedLabel: l10n.practiceEndLabel(
                        session.currentPracticeEndIndex,
                      ),
                      arrows: session.currentPracticeEndArrows,
                      completedArrows:
                          session.currentPracticeEndArrows.isEmpty &&
                              session.practiceEnds.isNotEmpty
                          ? session.practiceEnds.last.arrows
                          : const <ScoredArrow>[],
                      slots: session.practiceArrowsPerEnd,
                      onUndo: () => ref.read(sessionProvider.notifier).undo(),
                      canUndo: session.practiceArrows.isNotEmpty,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    l10n.notScored,
                    style: Theme.of(context).textTheme.labelMedium?.apply(
                      color: colorScheme.outline,
                      fontStyle: FontStyle.italic,
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Text(
                l10n.practiceNote,
                style: Theme.of(context).textTheme.bodySmall
                    ?.apply(color: colorScheme.outline),
              ),
            ),
            if (ref.watch(inputModeProvider) == InputMode.target)
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.all(8),
                  child: _targetSection(
                    context,
                    ref,
                    session,
                    currentArrows: session.currentPracticeEndArrows,
                    onArrow: (value, isX, spot, x, y, source) {
                      _addArrowToSession(
                        ref,
                        value,
                        isX,
                        spot: spot,
                        x: x,
                        y: y,
                        source: source,
                      );
                      _maybeAutoBeginScoring(context, ref);
                    },
                  ),
                ),
              )
            else ...[
              const Spacer(),
              _ValuePad(
                face: _effectiveFace(session),
                onKey: (value, isX) {
                  _addArrowToSession(ref, value, isX);
                  _maybeAutoBeginScoring(context, ref);
                },
              ),
            ],
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: FilledButton(
                onPressed: () => _confirmBeginScoring(context, ref),
                child: Text(l10n.beginScoring),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// #77: the armed auto-transition. Called after every practice arrow
/// lands; fires the faces-changed confirm when that arrow completed
/// the last *configured* practice end — the boundary state is
/// "configured ends complete, none of the next end started", so extra
/// practice ends never re-fire it and undoing back across the
/// boundary legitimately does. Dismissing keeps practicing; the
/// manual button stays for every later crossing.
void _maybeAutoBeginScoring(BuildContext context, WidgetRef ref) {
  final session = ref.read(sessionProvider);
  if (session == null ||
      !session.autoBeginScoring ||
      session.completedPracticeEndCount != session.practiceEndsTotal ||
      session.currentPracticeEndArrows.isNotEmpty) {
    return;
  }
  _confirmBeginScoring(context, ref);
}

/// The practice→scoring boundary is explicit: confirm whether the
/// faces were changed, because that decides whether practice holes
/// stay known holes for later photo scoring. The dialog is
/// dismissible — "keep practicing" and tapping outside both leave
/// the session in practice, which the auto-fired path (#77) needs
/// as its escape hatch and the button path loses nothing by.
void _confirmBeginScoring(BuildContext context, WidgetRef ref) {
  showDialog<void>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: Text(AppLocalizations.of(dialogContext)!.facesChangedTitle),
      content: Text(AppLocalizations.of(dialogContext)!.facesChangedBody),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(),
          child: Text(AppLocalizations.of(dialogContext)!.keepPracticing),
        ),
        TextButton(
          onPressed: () {
            Navigator.of(dialogContext).pop();
            ref.read(sessionProvider.notifier).beginScoring(faceChanged: false);
          },
          child: Text(AppLocalizations.of(dialogContext)!.sameFaces),
        ),
        FilledButton(
          onPressed: () {
            Navigator.of(dialogContext).pop();
            ref.read(sessionProvider.notifier).beginScoring(faceChanged: true);
          },
          child: Text(AppLocalizations.of(dialogContext)!.changed),
        ),
      ],
    ),
  );
}

// ---------------------------------------------------------------------------
// Scoring view
// ---------------------------------------------------------------------------

class _ScoringView extends ConsumerWidget {
  const _ScoringView({required this.session});

  final ScoringSession session;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    // A blank bale has no pad to switch to (#193): the face is the
    // only input, whatever the saved preference.
    final blank = session.face.blankBale;
    final targetMode =
        blank || ref.watch(inputModeProvider) == InputMode.target;
    String endLabel(int endIndex) => session.totalEnds == null
        ? l10n.endLabel(endIndex + 1)
        : l10n.endLabelTotal(endIndex + 1, session.totalEnds!);
    return Scaffold(
      appBar: AppBar(
        // Free practice never rounds out, so this is the one app
        // bar a free session ever sees: its composed label (#114).
        title: FittedBox(
          fit: BoxFit.scaleDown,
          alignment: AlignmentDirectional.centerStart,
          child: Text(
            sessionAppBarTitleFor(l10n, session),
            maxLines: 1,
            softWrap: false,
          ),
        ),
        actions: _inputActions(context, ref, face: session.face),
      ),
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              child: _EndPanel(
                label: endLabel(session.currentEndIndex),
                completedLabel: endLabel(session.currentEndIndex - 1),
                arrows: session.currentEndArrows,
                completedArrows:
                    session.currentEndArrows.isEmpty &&
                        session.completedEnds.isNotEmpty
                    ? session.completedEnds.last.arrows
                    : const <ScoredArrow>[],
                slots: session.arrowsPerEnd,
                // The session decides whether the rule applies at
                // all (#207): free practice keeps every score.
                spotCount: session.appliesDuplicateSpotRule
                    ? session.face.spotCount
                    : 1,
                isBlankBale: blank,
                onUndo: () => ref.read(sessionProvider.notifier).undo(),
                canUndo: session.arrows.isNotEmpty,
              ),
            ),
            // The unlimited setting's Next (#106): the end closes
            // when the archer says so, not when a count fills — a
            // chosen count keeps the auto-advance and no button.
            // With a photo run live the press bumps the declare
            // signal instead — the photo view finalizes its run
            // first and declares from its callback (see
            // freeEndDeclaresProvider).
            if (session.arrowsPerEnd == null)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
                child: FilledButton.tonal(
                  key: const ValueKey('next-end'),
                  onPressed: session.currentEndArrows.isEmpty
                      ? null
                      : () => _declareFreeEnd(ref),
                  child: Text(l10n.nextEnd),
                ),
              ),
            const SizedBox(height: 8),
            _StatsRow(session: session),
            const Divider(height: 1),
            if (targetMode)
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.all(8),
                  child: _targetSection(
                    context,
                    ref,
                    session,
                    currentArrows: session.currentEndArrows,
                    onArrow: (value, isX, spot, x, y, source) =>
                        _addArrowToSession(
                          ref,
                          value,
                          isX,
                          spot: spot,
                          x: x,
                          y: y,
                          source: source,
                        ),
                  ),
                ),
              )
            else ...[
              Expanded(
                child: _EndsStrip(
                  ends: session.completedEnds.reversed.toList(),
                  face: session.face,
                ),
              ),
              _ValuePad(
                face: _effectiveFace(session),
                onKey: (value, isX) => _addArrowToSession(ref, value, isX),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Shared input helpers
// ---------------------------------------------------------------------------

/// The target input section: the painted face, or — when photo
/// scoring is enabled and the current end has a photo — the photo
/// with perspective-corrected tap scoring.
Widget _targetSection(
  BuildContext context,
  WidgetRef ref,
  ScoringSession session, {
  required List<ScoredArrow> currentArrows,
  required void Function(
    int value,
    bool isX,
    int spot,
    double x,
    double y,
    ArrowSource source,
  )
  onArrow,
}) {
  final settings = ref.watch(settingsProvider).value;
  // The lens size setting feeds both surfaces' long-press zoom.
  final lensSize = settings?.lensSize ?? LensSize.large;
  final showValueReadout = settings?.lensValueReadout ?? true;
  final markerDiameterMm = impactMarkerDiameterFor(
    session.equipment?.specs?.arrow,
    fallback: settings?.impactMarkerDiameterMm ?? defaultImpactMarkerDiameterMm,
  );
  Widget faceView() => TargetFaceView(
    face: _effectiveFace(session),
    currentArrows: currentArrows,
    knownHoles: _displayHoles(session),
    lensSize: lensSize,
    showValueReadout: showValueReadout,
    markerDiameterMm: markerDiameterMm,
    onArrow: onArrow,
  );

  final photo = ref.watch(currentEndPhotoProvider).value;
  // A blank bale stays on the painted face (#193): the photo path
  // is the ring-recognition pipeline, and there are no rings to
  // recognize.
  if (session.face.blankBale ||
      photo == null ||
      !ref.watch(photoScoringProvider)) {
    return faceView();
  }
  // Captured at build time, not read at fire time: finalization can
  // fire while the view is being disposed, when WidgetRef is off
  // limits. The session context and photo identity are stable for
  // this build's end; the arrows arrive live in the snapshot.
  final sessionController = ref.read(sessionProvider.notifier);
  final bytesAsync = ref.watch(endPhotoBytesProvider(photo.contentHash));
  return bytesAsync.maybeWhen(
    data: (bytes) => bytes == null
        ? faceView()
        : PhotoScoringView(
            key: ValueKey('photo-scoring-${photo.contentHash}'),
            photoBytes: bytes,
            face: _effectiveFace(session),
            currentArrows: currentArrows,
            knownHoles: _displayHoles(session),
            knownHolesForRecognition: knownHoles(session.endsForHoleTracking),
            remainingArrows: _remainingArrows(session),
            // Free practice's Next channel (#106): the bump
            // finalizes this run, the callback declares the end.
            endDeclares: ref.watch(freeEndDeclaresProvider),
            onEndDeclared: session.arrowsPerEnd == null
                ? () => ref.read(sessionProvider.notifier).declareEnd()
                : null,
            engine: ref.watch(recognitionEngineProvider),
            learnedRim: ref.watch(learnedRimEstimatorProvider),
            learnedConic: ref.watch(learnedConicEvidenceProvider),
            lensSize: lensSize,
            showValueReadout: showValueReadout,
            markerDiameterMm: markerDiameterMm,
            // Recording follows consent alone (#44): the M0 record
            // switch was the pre-consent opt-in; with #43's consent
            // screen it is redundant friction — a consented device
            // produces sidecars, or the queue ships idle.
            recordRuns: settings?.recognitionDataConsent ?? false,
            runWork: ref.watch(recognitionRunnerProvider),
            onRunSnapshot: (snapshot) => _completeRunRecord(
              session,
              photo.contentHash,
              snapshot,
              sessionController,
            ),
            // #103's fallback exit: the mismatch panel hands scoring
            // back to the painted face — never through a calibration
            // the check measured as contradicted.
            onScoreWithoutPhoto: () =>
                ref.read(photoScoringProvider.notifier).setEnabled(false),
            onHelp: () => showPhotoScoringHelp(context),
            onArrow: onArrow,
          ),
    orElse: faceView,
  );
}

/// Completes a recognition-run snapshot into a run record and hands
/// it to the session controller for the photo's sidecar. Everything
/// except the snapshot is captured at build time — see the call
/// site.
void _completeRunRecord(
  ScoringSession session,
  String contentHash,
  RunSnapshot snapshot,
  SessionController controller,
) {
  final record = buildRunRecord(
    runId: const Uuid().v4(),
    recordedAt: DateTime.now(),
    engineId: snapshot.engineId,
    // Bumped when an engine's parameters change meaning.
    engineParamsVersion: 1,
    photoContentHash: contentHash,
    photoWidth: snapshot.photoWidth,
    photoHeight: snapshot.photoHeight,
    calibration: snapshot.calibration,
    matches: snapshot.matches,
    dismissed: snapshot.dismissed,
    arrows: snapshot.arrows,
    endCompleted: snapshot.endCompleted,
    degradedToManual: snapshot.degradedToManual,
    layoutChecks: snapshot.layoutChecks,
    face: session.face,
    // Discipline is not modeled on the session yet (DESIGN.md plans
    // it); free practice is derivable, rounds record "unknown"
    // until the field lands.
    discipline: session.round == null ? 'free' : 'unknown',
    distanceM: session.distanceM.round(),
    arrowsPerEnd: session.arrowsPerEnd,
    lineBreaker: session.lineBreaker,
    sessionId: session.id,
    endId: session.currentEndId,
    isPractice: session.inPractice,
    isNewFace: session.currentEndIsNewFace,
  );
  unawaited(controller.appendRunRecord(record));
}

/// App bar actions for both shooting views: photo capture, the
/// input-mode toggle and the session menu. A blank bale (#193)
/// keeps only the session menu — the photo pipeline feeds ring
/// recognition, which has nothing to say about a bale with no
/// rings, and the pad/target toggle has no pad to switch to.
List<Widget> _inputActions(
  BuildContext context,
  WidgetRef ref, {
  required TargetFace face,
}) {
  if (face.blankBale) {
    return [_endSessionMenu(context, ref)];
  }
  final targetMode = ref.watch(inputModeProvider) == InputMode.target;
  final hasPhoto = ref.watch(currentEndPhotoProvider).value != null;
  return [
    IconButton(
      key: const ValueKey('capture-photo'),
      tooltip: hasPhoto
          ? AppLocalizations.of(context)!.photoAttachedTooltip
          : AppLocalizations.of(context)!.addPhotoTooltip,
      icon: Icon(Symbols.photo_camera_rounded, fill: hasPhoto ? 1.0 : 0.0),
      onPressed: () => _showPhotoSheet(context, ref, canView: hasPhoto),
    ),
    IconButton(
      key: const ValueKey('input-mode-toggle'),
      tooltip: targetMode
          ? AppLocalizations.of(context)!.switchToPad
          : AppLocalizations.of(context)!.switchToTarget,
      icon: Icon(targetMode ? Symbols.grid_on_rounded : Symbols.adjust_rounded),
      onPressed: () => ref.read(inputModeProvider.notifier).toggle(),
    ),
    _endSessionMenu(context, ref),
  ];
}

/// Runs a capture and reports failures — the capture pipeline never
/// throws, but a silent no-op is indistinguishable from a lost tap.
Future<void> _captureAndReport(
  BuildContext context,
  WidgetRef ref,
  ImageSource source,
) async {
  // What the end already carries, so the retake's replacement can
  // be reported (#111) — observed here rather than in the
  // controller, where reading the end-photo provider would be
  // circular (it watches the session state the controller owns).
  final replacing = ref.read(currentEndPhotoProvider).value;
  final result = await ref
      .read(sessionProvider.notifier)
      .capturePhoto(source, replacing: replacing);
  if (!context.mounted) return;
  _reportCaptureResult(context, ref, result);
}

/// The in-app capture door (#117): push the capture screen, then run
/// whatever it decided — the bytes through the pipeline, or the
/// system-camera fallback when the in-app controller could not start
/// (robustness: the capture loop must survive either path failing).
Future<void> _captureInApp(BuildContext context, WidgetRef ref) async {
  final outcome = await Navigator.of(context).push<CaptureScreenResult>(
    MaterialPageRoute<CaptureScreenResult>(
      fullscreenDialog: true,
      builder: (context) => const CaptureScreen(),
    ),
  );
  if (!context.mounted || outcome == null) return;
  switch (outcome) {
    case CapturedPhoto(:final bytes):
      final replacing = ref.read(currentEndPhotoProvider).value;
      final result = await ref
          .read(sessionProvider.notifier)
          .capturePhotoBytes(bytes, replacing: replacing);
      if (!context.mounted) return;
      _reportCaptureResult(context, ref, result);
    case FallbackToSystemCamera():
      // The hand-back says itself, then takes it — never silently.
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(AppLocalizations.of(context)!.captureInAppUnavailable),
        ),
      );
      await _captureAndReport(context, ref, ImageSource.camera);
  }
}

/// What a capture attempt tells the user: failures explain
/// themselves, a retake's replacement says it happened (#111).
void _reportCaptureResult(
  BuildContext context,
  WidgetRef ref,
  PhotoCaptureResult result,
) {
  if (!context.mounted) return;
  if (result is PhotoCaptureFailed) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          _captureFailureMessage(AppLocalizations.of(context)!, result),
        ),
      ),
    );
  } else if (result is PhotoReplaced) {
    // #111: the retake's swap, made visible in the moment — the
    // scores stay with the end, but the surprise shouldn't be
    // silent.
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(AppLocalizations.of(context)!.photoReplacedNote)),
    );
  }
}

/// What a capture failure tells the user: an actionable summary.
/// The one failure users can fix themselves is a camera saving
/// HEIC, which the pure-Dart decoder cannot read.
String _captureFailureMessage(
  AppLocalizations l10n,
  PhotoCaptureFailed failure,
) {
  if (failure.error is ArgumentError) {
    return l10n.captureFailedHeic('${failure.error}');
  }
  return l10n.captureFailedPlain;
}

/// Photo sources for the current end; retaking replaces.
void _showPhotoSheet(
  BuildContext context,
  WidgetRef ref, {
  required bool canView,
}) {
  showModalBottomSheet<void>(
    context: context,
    builder: (sheetContext) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (canView)
            ListTile(
              key: const ValueKey('view-photo'),
              leading: const Icon(Symbols.image_rounded),
              title: Text(AppLocalizations.of(sheetContext)!.viewPhoto),
              onTap: () {
                Navigator.of(sheetContext).pop();
                unawaited(_showPhotoViewer(context, ref));
              },
            ),
          if (canView)
            ListTile(
              key: const ValueKey('score-on-photo'),
              leading: const Icon(Symbols.target_rounded),
              title: Text(AppLocalizations.of(sheetContext)!.scoreOnPhoto),
              onTap: () {
                Navigator.of(sheetContext).pop();
                ref.read(photoScoringProvider.notifier).setEnabled(true);
                // Photo scoring lives in the target input mode.
                ref.read(inputModeProvider.notifier).use(InputMode.target);
              },
            ),
          ListTile(
            key: const ValueKey('take-photo'),
            leading: const Icon(Symbols.photo_camera_rounded),
            title: Text(
              canView
                  ? AppLocalizations.of(sheetContext)!.retakePhoto
                  : AppLocalizations.of(sheetContext)!.takePhoto,
            ),
            onTap: () {
              Navigator.of(sheetContext).pop();
              unawaited(_captureInApp(context, ref));
            },
          ),
          ListTile(
            key: const ValueKey('pick-photo'),
            leading: const Icon(Symbols.photo_library_rounded),
            title: Text(AppLocalizations.of(sheetContext)!.chooseFromGallery),
            onTap: () {
              Navigator.of(sheetContext).pop();
              unawaited(_captureAndReport(context, ref, ImageSource.gallery));
            },
          ),
        ],
      ),
    ),
  );
}

Future<void> _showPhotoViewer(BuildContext context, WidgetRef ref) async {
  final photo = ref.read(currentEndPhotoProvider).value;
  if (photo == null) return;
  final photoStore = ref.read(photoStoreProvider);
  final bytes = await photoStore.get(photo.contentHash);
  if (bytes == null || !context.mounted) return;
  await showDialog<void>(
    context: context,
    builder: (dialogContext) => Dialog(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Image.memory(bytes),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              TextButton(
                key: const ValueKey('share-run-records'),
                // The M0 export path: the sidecar's run records as
                // JSON through the system share sheet — how a
                // consenting early user bridges to the operator
                // before the collection service exists.
                onPressed: () async {
                  // Resolve the strings before the async gaps.
                  final l10n = AppLocalizations.of(dialogContext)!;
                  final records = await photoStore.runRecords(
                    photo.contentHash,
                  );
                  if (records.isEmpty) {
                    if (dialogContext.mounted) {
                      ScaffoldMessenger.of(dialogContext).showSnackBar(
                        SnackBar(content: Text(l10n.noRunRecords)),
                      );
                    }
                    return;
                  }
                  // The labeling bundle: the records file plus the
                  // stored photo they bind to by hash. The picker
                  // bytes are long gone, so the stored photo — its
                  // own SHA-256 is the record's contentHash — is the
                  // only artifact the label gate can verify against.
                  // The JSON text stays as the M0 bridge for
                  // paste-into-a-message.
                  final json = const JsonEncoder.withIndent('  ')
                      .convert([for (final record in records) record.toJson()]);
                  final hash = photo.contentHash;
                  await SharePlus.instance.share(
                    ShareParams(
                      title: l10n.recognitionRuns,
                      text: json,
                      // cross_file ignores XFile.fromData's name on
                      // IO platforms — the overrides carry the names.
                      fileNameOverrides: [
                        'upshot-records-$hash.json',
                        '$hash.jpg',
                      ],
                      files: [
                        XFile.fromData(
                          Uint8List.fromList(utf8.encode(json)),
                          mimeType: 'application/json',
                        ),
                        XFile.fromData(bytes, mimeType: 'image/jpeg'),
                      ],
                    ),
                  );
                },
                child: Text(
                  AppLocalizations.of(dialogContext)!.shareRunRecords,
                ),
              ),
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(),
                child: Text(AppLocalizations.of(dialogContext)!.close),
              ),
            ],
          ),
        ],
      ),
    ),
  );
}

/// The face as this session scores it: the session's line-breaker
/// and X-ring rules applied. Chosen at creation, immutable after —
/// one round never mixes scoring rules. The X-ring override rides
/// along for painting too: the small ring is physically printed on
/// the short faces (it is the compound 10-ring there), so showing it
/// matches the paper.
TargetFace _effectiveFace(ScoringSession session) => session.face.copyWith(
  lineBreaker: session.lineBreaker,
  hasXRing: session.hasXRing,
);

/// Records an arrow, attaching the active recognition engine's id to
/// non-manual provenance — that is what makes per-engine accuracy
/// comparable.
void _addArrowToSession(
  WidgetRef ref,
  int value,
  bool isX, {
  int spot = 0,
  double? x,
  double? y,
  ArrowSource source = ArrowSource.manual,
}) {
  ref
      .read(sessionProvider.notifier)
      .addArrow(
        value,
        isX: isX,
        spot: spot,
        x: x,
        y: y,
        source: source,
        engine: source == ArrowSource.manual
            ? null
            : ref.read(recognitionEngineProvider).id.name,
      );
}

/// Arrows still to fill in the end being shot (practice or scoring):
/// the recognition gap banner's arithmetic. Null for free
/// practice (#106) — no count exists to be missing.
int? _remainingArrows(ScoringSession session) {
  if (session.inPractice) {
    return session.practiceArrowsPerEnd -
        session.currentPracticeEndArrows.length;
  }
  return session.arrowsPerEnd == null
      ? null
      : session.arrowsPerEnd! - session.currentEndArrows.length;
}

/// Free practice's Next press (#106). When a photo run is live —
/// photo scoring on, a photo attached, its bytes loaded, so the
/// view is actually mounted — the press bumps the declare signal:
/// the view finalizes its run with `endCompleted: true` and
/// declares from its callback. Otherwise the declare is direct.
/// The liveness check must match the view's mount condition
/// exactly: a bump nobody consumes would swallow the press.
void _declareFreeEnd(WidgetRef ref) {
  final photo = ref.read(currentEndPhotoProvider).value;
  final bytes = photo == null
      ? null
      : ref.read(endPhotoBytesProvider(photo.contentHash)).value;
  final photoLive =
      ref.read(photoScoringProvider) && photo != null && bytes != null;
  if (photoLive) {
    ref.read(freeEndDeclaresProvider.notifier).bump();
  } else {
    ref.read(sessionProvider.notifier).declareEnd();
  }
}

/// Known holes for the target view: every positioned arrow on the face
/// in use except the current end's — those are the bright markers.
List<ArrowHole> _displayHoles(ScoringSession session) {
  var records = session.endRecords;
  final current = session.inPractice
      ? session.currentPracticeEndArrows
      : session.currentEndArrows;
  if (current.isNotEmpty && records.isNotEmpty) {
    records = records.sublist(0, records.length - 1);
  }
  return knownHoles([for (final record in records) record.end]);
}

Widget _endSessionMenu(BuildContext context, WidgetRef ref) {
  return PopupMenuButton<String>(
    key: const ValueKey('end-session-menu'),
    // #105's audit extension: the overflow names its domain, not
    // just "show menu" — for free practice this is the only
    // deliberate exit.
    tooltip: AppLocalizations.of(context)!.sessionActionsTooltip,
    onSelected: (value) {
      if (value == 'end') {
        unawaited(_confirmEndSession(context, ref));
      } else if (value == 'stats') {
        final session = ref.read(sessionProvider);
        if (session == null) return;
        Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (context) => SessionStatsScreen(session: session),
          ),
        );
      } else if (value == 'new-paper') {
        unawaited(_confirmNewPaper(context, ref));
      }
    },
    itemBuilder: (context) {
      // A deliberate, confirmed action — and only where it is
      // meaningful: scoring (rounds mid-round and free practice),
      // not the practice phase (its transition carries the flag) and
      // not a complete round.
      final session = ref.read(sessionProvider);
      final canMarkNewPaper =
          session != null && !session.inPractice && !session.isComplete;
      final l10n = AppLocalizations.of(context)!;
      return [
        PopupMenuItem(value: 'stats', child: Text(l10n.groupingStats)),
        if (canMarkNewPaper)
          PopupMenuItem(
            value: 'new-paper',
            child: Text(l10n.newPaperFromNextEnd),
          ),
        PopupMenuItem(value: 'end', child: Text(l10n.endSession)),
      ];
    },
  );
}

/// The final-end confirmation (#164): ending is irreversible, unlike
/// Back/park, so it must be a deliberate choice. The session stays
/// readable in its summary; only further scoring is closed.
Future<void> _confirmEndSession(BuildContext context, WidgetRef ref) async {
  final l10n = AppLocalizations.of(context)!;
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: Text(l10n.endSessionDialogTitle),
      content: Text(l10n.endSessionDialogBody),
      actions: [
        TextButton(
          key: const ValueKey('end-session-cancel'),
          onPressed: () => Navigator.of(dialogContext).pop(false),
          child: Text(l10n.cancel),
        ),
        FilledButton(
          key: const ValueKey('end-session-confirm'),
          onPressed: () => Navigator.of(dialogContext).pop(true),
          child: Text(l10n.endSessionConfirm),
        ),
      ],
    ),
  );
  if (confirmed ?? false) {
    ref.read(sessionProvider.notifier).endSession();
  }
}

/// Fresh paper confirmation: the marker resets hole tracking, so a
/// mis-tap must not land silently.
Future<void> _confirmNewPaper(BuildContext context, WidgetRef ref) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: Text(AppLocalizations.of(dialogContext)!.newPaperDialogTitle),
      content: Text(AppLocalizations.of(dialogContext)!.newPaperDialogBody),
      actions: [
        TextButton(
          key: const ValueKey('cancel-new-paper'),
          onPressed: () => Navigator.of(dialogContext).pop(false),
          child: Text(AppLocalizations.of(dialogContext)!.cancel),
        ),
        FilledButton(
          key: const ValueKey('confirm-new-paper'),
          onPressed: () => Navigator.of(dialogContext).pop(true),
          child: Text(AppLocalizations.of(dialogContext)!.markNewPaper),
        ),
      ],
    ),
  );
  if (confirmed ?? false) {
    ref.read(sessionProvider.notifier).markNewFace();
  }
}

// ---------------------------------------------------------------------------
// Shared widgets
// ---------------------------------------------------------------------------

/// Current end chips (or practice end chips) plus the running end
/// total. When an end completes, the panel holds the completed
/// arrows and total behind a countdown bar for a moment before
/// flipping to the next end's blank slots — a last chance to
/// verify the end and undo a mis-tap. The next arrow or an undo
/// ends the hold early; the domain's auto-advance is untouched.
class _EndPanel extends StatefulWidget {
  const _EndPanel({
    required this.label,
    required this.completedLabel,
    required this.arrows,
    required this.completedArrows,
    required this.slots,
    this.spotCount = 1,
    this.onUndo,
    this.canUndo = false,
    this.isBlankBale = false,
  });

  /// Label of the end in progress.
  final String label;

  /// Undo, right where mistakes show — next to the running total,
  /// a short thumb travel from the pad, live during the hold.
  final VoidCallback? onUndo;
  final bool canUndo;

  /// Label of the end that just completed (shown during the hold).
  final String completedLabel;

  /// Arrows of the end in progress.
  final List<ScoredArrow> arrows;

  /// Arrows of the most recently completed end (empty while an end
  /// is in progress).
  final List<ScoredArrow> completedArrows;

  /// Slot count of a count-disciplined end; null for free
  /// practice (#106) — the panel grows a slot per landed arrow
  /// instead, plus one for the next.
  final int? slots;

  /// Spot count of the face being shot. Above 1, the duplicate-spot
  /// rule shapes what the panel shows — the domain derives the
  /// scores, this is presentation. Ends that never carry the
  /// competition discipline keep the default: round practice ends
  /// (nothing is scored there) and, since #207, every
  /// free-practice end.
  final int spotCount;

  /// A blank-bale session (#193): the slots show position dots
  /// instead of score notation, and the running total (always 0)
  /// stays out of the way.
  final bool isBlankBale;

  @override
  State<_EndPanel> createState() => _EndPanelState();
}

class _EndPanelState extends State<_EndPanel> {
  static const _holdDuration = Duration(milliseconds: 800);

  bool _holding = false;

  @override
  void didUpdateWidget(_EndPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    // The domain advances the instant the last arrow lands — the
    // current end empties while a full completed end appears. Only
    // that transition (not rebuilding on an empty end) starts a
    // hold. Free practice (#106): no slot count to compare — any
    // non-empty completed end appearing as the current end empties
    // is a Next press.
    final endJustCompleted =
        widget.arrows.isEmpty &&
        oldWidget.arrows.isNotEmpty &&
        (widget.slots == null
            ? widget.completedArrows.isNotEmpty
            : widget.completedArrows.length == widget.slots);
    if (endJustCompleted) {
      _holding = true;
    } else if (widget.arrows.isNotEmpty) {
      // Undo, or the next end's first arrow, ends the hold early.
      _holding = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final hold = _holding && widget.arrows.isEmpty;
    final arrows = hold ? widget.completedArrows : widget.arrows;
    // What the archer sees: the duplicate-spot rule applied. The
    // raw list stays the source of truth (undo, persistence).
    final effective = applyDuplicateSpotRule(
      arrows,
      spotCount: widget.spotCount,
    );
    final endTotal = effective.fold<int>(0, (sum, arrow) => sum + arrow.value);

    _ArrowSlot slot(int i) => _ArrowSlot(
      arrow: i < effective.length ? effective[i] : null,
      penalized: i < arrows.length && effective[i].value != arrows[i].value,
      wasNotation: i < arrows.length ? arrows[i].notation : null,
      blankBale: widget.isBlankBale,
    );
    final totalAndUndo = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        // The end total is scoring vocabulary; a blank bale has
        // none (#193) — undo keeps its place, the group spread
        // reads out in the stats row instead.
        if (!widget.isBlankBale)
          SizedBox(
            width: 56,
            child: Text(
              '$endTotal',
              style: theme.textTheme.headlineSmall,
              textAlign: TextAlign.center,
            ),
          ),
        IconButton(
          key: const ValueKey('undo-last'),
          tooltip: AppLocalizations.of(context)!.undoLastArrow,
          icon: const Icon(Symbols.undo_rounded),
          onPressed: widget.canUndo ? widget.onUndo : null,
        ),
      ],
    );

    // Free practice's slot count (#106): whatever has landed plus
    // one for the next arrow — there is no cap to preallocate.
    final slotCount = widget.slots ?? effective.length + 1;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          hold ? widget.completedLabel : widget.label,
          style: theme.textTheme.titleMedium,
        ),
        const SizedBox(height: 8),
        // Wide ends cannot fit one row of expanding slots: they
        // wrap at a fixed slot width, with the total and undo on a
        // row of their own. Rounds never exceed 6 and keep the
        // single-row layout; free practice always takes the
        // wrapping layout.
        if (widget.slots != null && widget.slots! <= 6)
          Row(
            children: [
              for (var i = 0; i < widget.slots!; i++)
                Expanded(
                  child: Padding(
                    padding: EdgeInsets.only(
                      right: i == widget.slots! - 1 ? 0 : 6,
                    ),
                    child: slot(i),
                  ),
                ),
              totalAndUndo,
            ],
          )
        else ...[
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (var i = 0; i < slotCount; i++)
                SizedBox(width: 44, child: slot(i)),
            ],
          ),
          const SizedBox(height: 8),
          Row(children: [const Spacer(), totalAndUndo]),
        ],
        // The countdown's slot and its spacing are always reserved.
        // The bar swaps into a fixed 3 px space instead of adding
        // height, so the panel below it does not jitter when an end
        // completes.
        const SizedBox(height: 3),
        SizedBox(
          height: 3,
          child: hold
              ? TweenAnimationBuilder<double>(
                  tween: Tween(begin: 1.0, end: 0.0),
                  duration: _holdDuration,
                  builder: (context, value, _) => LinearProgressIndicator(
                    key: const ValueKey('end-hold-countdown'),
                    minHeight: 3,
                    value: value,
                  ),
                  onEnd: () => setState(() => _holding = false),
                )
              : null,
        ),
      ],
    );
  }
}

class _ArrowSlot extends StatelessWidget {
  const _ArrowSlot({
    required this.arrow,
    this.penalized = false,
    this.wasNotation,
    this.blankBale = false,
  });

  final ScoredArrow? arrow;

  /// A blank-bale session (#193): the slot shows a position dot —
  /// there is no notation to show.
  final bool blankBale;

  /// The duplicate-spot rule dropped this arrow's score — a rule
  /// miss, not a shot miss. The slot shows M with the original
  /// struck through so the drop explains itself.
  final bool penalized;

  /// Scorecard notation before the penalty ('X', '9', …).
  final String? wasNotation;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final filled = arrow != null;
    return Container(
      height: 52,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: filled ? theme.colorScheme.secondaryContainer : null,
        border: Border.all(
          color: penalized
              ? theme.colorScheme.error
              : theme.colorScheme.outlineVariant,
        ),
        borderRadius: BorderRadius.circular(12),
      ),
      child: filled
          ? Semantics(
              label: penalized
                  ? AppLocalizations.of(context)!
                        .duplicateSpotMiss(wasNotation!)
                  : null,
              // Scale down rather than wrap: the wrapped wide-end
              // layout gives slots a fixed width, and a two-digit
              // notation must stay one line there — under large
              // text-scale settings too.
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      blankBale ? '•' : arrow!.notation,
                      style: theme.textTheme.titleLarge,
                    ),
                    if (penalized)
                      Text(
                        AppLocalizations.of(context)!.wasLabel(wasNotation!),
                        style: theme.textTheme.bodySmall?.apply(
                          color: theme.colorScheme.error,
                          decoration: TextDecoration.lineThrough,
                        ),
                      ),
                  ],
                ),
              ),
            )
          : null,
    );
  }
}

class _StatsRow extends StatelessWidget {
  const _StatsRow({required this.session});

  final ScoringSession session;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context)!;
    final stats = session.stats;
    // A blank bale has no scores to total (#193): the tuning
    // readout is arrows down and the group's extreme spread in
    // on-face centimeters — the number a ruler on the bale would
    // give.
    final blank = session.face.blankBale;
    final group = blank ? groupStats(session.arrows) : null;
    final spreadCm = group == null
        ? null
        : group.extremeSpread * session.face.radiusCm;
    Widget stat(String label, String value) => Expanded(
      child: Column(
        children: [
          Text(label, style: theme.textTheme.bodySmall),
          Text(value, style: theme.textTheme.titleLarge),
        ],
      ),
    );
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: Row(
        children: [
          if (blank) ...[
            stat(l10n.statArrows, '${stats.arrowCount}'),
            stat(
              l10n.statSpread,
              spreadCm == null ? '—' : '${spreadCm.toStringAsFixed(1)} cm',
            ),
          ] else ...[
            stat(l10n.statTotal, '${stats.total}'),
            // X only where the session's ruleset has the ring
            // (the face's own, or the shooter's override).
            if (session.hasXRing) stat('X', '${stats.xCount}'),
            stat(l10n.statAvg, stats.average.toStringAsFixed(1)),
          ],
        ],
      ),
    );
  }
}

class _EndsStrip extends StatelessWidget {
  const _EndsStrip({required this.ends, this.face});

  /// Newest end first.
  final List<ShootingEnd> ends;

  /// The face being shot; when present, positioned ends also show
  /// their group spread in centimeters.
  final TargetFace? face;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    if (ends.isEmpty) {
      return Center(
        child: Text(
          AppLocalizations.of(context)!.noEndsYet,
          style: theme.textTheme.bodySmall?.apply(
            color: theme.colorScheme.outline,
          ),
        ),
      );
    }
    return ListView.builder(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      itemCount: ends.length,
      itemBuilder: (context, index) {
        final end = ends[index];
        final effectiveArrows = end.effectiveArrows;
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Row(
            children: [
              SizedBox(
                width: 64,
                child: Text(
                  AppLocalizations.of(context)!.endLabel(end.index + 1),
                  style: theme.textTheme.bodySmall,
                ),
              ),
              Expanded(
                child: Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  children: [
                    for (var i = 0; i < end.arrows.length; i++)
                      _arrowChip(
                        context,
                        end.arrows[i],
                        effective: effectiveArrows[i],
                      ),
                  ],
                ),
              ),
              _EndTotal(end: end, face: face),
            ],
          ),
        );
      },
    );
  }

  /// One arrow chip, wearing its ring color — the same reading as
  /// the keypad and the painted face (the deferred half of #5).
  /// Misses stay neutral; the white and black rings get the
  /// hairline so they stay visible on light and dark surfaces.
  /// A chip penalized by the duplicate-spot rule keeps the miss
  /// styling but outlines in error color with the original struck
  /// through, so a rule miss never reads as a shot miss.
  Widget _arrowChip(
    BuildContext context,
    ScoredArrow arrow, {
    required ScoredArrow effective,
  }) {
    final theme = Theme.of(context);
    final face = this.face;
    final blank = face?.blankBale ?? false;
    final miss = effective.value == 0;
    final penalized = effective.value != arrow.value;
    final Border? border;
    if (penalized) {
      border = Border.all(color: theme.colorScheme.error);
    } else if (miss || effective.value <= 4) {
      border = Border.all(color: theme.colorScheme.outlineVariant);
    } else {
      border = null;
    }
    final Color? chipColor;
    final Color onChipColor;
    if (miss) {
      chipColor = null;
      onChipColor = theme.colorScheme.onSurface;
    } else if (face == null) {
      chipColor = waRingColor(effective.value);
      onChipColor = waOnRingColor(effective.value);
    } else {
      chipColor = faceRingColor(face, effective.value);
      onChipColor = faceOnRingColor(face, effective.value);
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: chipColor,
        border: border,
        borderRadius: BorderRadius.circular(8),
      ),
      child: penalized
          ? Semantics(
              label: AppLocalizations.of(context)!
                  .duplicateSpotMiss(arrow.notation),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(effective.notation),
                  const SizedBox(width: 4),
                  Text(
                    arrow.notation,
                    style: theme.textTheme.bodySmall?.apply(
                      color: theme.colorScheme.error,
                      decoration: TextDecoration.lineThrough,
                    ),
                  ),
                ],
              ),
            )
          : Text(
              // A blank bale's arrows carry position, not notation
              // (#193).
              blank ? '•' : effective.notation,
              style: miss
                  ? null
                  : theme.textTheme.bodySmall?.apply(color: onChipColor),
            ),
    );
  }
}

class _ValuePad extends StatelessWidget {
  const _ValuePad({required this.face, required this.onKey});

  /// The face being shot — the pad offers exactly the values it can
  /// score, [TargetFace.scoreValues] (a 5-ring 3-spot offers no
  /// 5..1: outside its 6-ring is a miss, not a score; a face with a
  /// per-zone table offers only the values its rings actually
  /// carry — the KOA recurve qualification has no 9).
  final TargetFace face;

  final void Function(int value, bool isX) onKey;

  List<({String label, int value, bool isX})> get _keys => [
    // No X key on 60/40 cm faces: they have no X ring (#17) — the
    // compound inner 10 is a plain 10 there.
    if (face.hasXRing) (label: 'X', value: face.maxValue, isX: true),
    for (final v in face.scoreValues) (label: '$v', value: v, isX: false),
    (label: 'M', value: 0, isX: false),
  ];

  @override
  Widget build(BuildContext context) {
    final keys = _keys;
    final rows = (keys.length + 2) ~/ 3;
    return SizedBox(
      height: 68.0 * rows,
      child: Column(
        children: [
          for (var row = 0; row < rows; row++)
            Expanded(
              child: Row(
                children: [
                  for (var col = 0; col < 3; col++)
                    Expanded(
                      child: row * 3 + col < keys.length
                          ? _padKey(context, keys[row * 3 + col])
                          : const SizedBox.expand(),
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _padKey(
    BuildContext context,
    ({String label, int value, bool isX}) key,
  ) {
    final theme = Theme.of(context);
    // The keypad mirrors the target face: each key wears its ring
    // color, so a glance maps keys to rings. X shares 10's gold —
    // they are the same ring. M stays neutral: red already means
    // the 8/7 ring here, so an error-red miss would read as a
    // score.
    final Color background;
    final Color foreground;
    final BorderSide? side;
    if (key.value == 0) {
      background = theme.colorScheme.surfaceContainerHighest;
      foreground = theme.colorScheme.onSurfaceVariant;
      side = BorderSide(color: theme.colorScheme.outlineVariant);
    } else {
      background = faceRingColor(face, key.value);
      foreground = faceOnRingColor(face, key.value);
      // The white ring would vanish on light surfaces and the
      // black one on dark; both get a hairline.
      side = key.value <= 4
          ? BorderSide(color: theme.colorScheme.outlineVariant)
          : null;
    }
    return Padding(
      padding: const EdgeInsets.all(4),
      child: FilledButton(
        key: ValueKey('pad-${key.label}'),
        style: FilledButton.styleFrom(
          backgroundColor: background,
          foregroundColor: foreground,
          side: side,
          textStyle: const TextStyle(fontSize: 22, fontWeight: FontWeight.w600),
        ),
        onPressed: () => onKey(key.value, key.isX),
        child: Text(key.label),
      ),
    );
  }
}

/// End total with its group spread (when the arrows have positions
/// and the face is known): the spread is in on-face centimeters.
class _EndTotal extends StatelessWidget {
  const _EndTotal({required this.end, required this.face});

  final ShootingEnd end;
  final TargetFace? face;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final stats = face == null ? null : groupStats(end.arrows);
    final blank = face?.blankBale ?? false;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        // A blank bale has no end total (#193) — the spread is the
        // readout.
        if (!blank) Text('${end.total}', style: theme.textTheme.titleMedium),
        if (stats != null && face != null)
          Text(
            '${(stats.extremeSpread * face!.radiusCm).toStringAsFixed(1)} cm',
            style: theme.textTheme.bodySmall?.apply(
              color: theme.colorScheme.outline,
            ),
          ),
      ],
    );
  }
}

/// Arrow value distribution: one column per value present (M..10),
/// single hue, count on the cap (dataviz: columns label their caps).
class _Distribution extends StatelessWidget {
  const _Distribution({required this.distribution});

  final Map<int, int> distribution;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final maxCount = distribution.values.fold(0, math.max);
    const plotHeight = 56.0;
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        for (final value in distribution.keys)
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                '${distribution[value]}',
                style: theme.textTheme.labelSmall?.apply(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 2),
              Container(
                width: 18,
                height: plotHeight * distribution[value]! / maxCount,
                decoration: BoxDecoration(
                  color: theme.colorScheme.primary,
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(4),
                  ),
                ),
              ),
              const SizedBox(height: 2),
              Text(
                value == 0 ? 'M' : '$value',
                style: theme.textTheme.labelSmall?.apply(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Summary view (round complete)
// ---------------------------------------------------------------------------

class _SummaryView extends ConsumerWidget {
  const _SummaryView({required this.session});

  final ScoringSession session;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context)!;
    final stats = session.stats;
    final spreads = [
      for (final end in session.completedEnds)
        if (groupStats(end.arrows) != null)
          groupStats(end.arrows)!.extremeSpread,
    ];
    final avgSpreadCm = spreads.isEmpty
        ? null
        : spreads.fold(0.0, (sum, spread) => sum + spread) /
              spreads.length *
              session.face.radiusCm;
    return Scaffold(
      appBar: AppBar(
        title: FittedBox(
          fit: BoxFit.scaleDown,
          alignment: AlignmentDirectional.centerStart,
          child: Text(
            sessionAppBarTitleFor(l10n, session),
            maxLines: 1,
            softWrap: false,
          ),
        ),
        actions: [
          IconButton(
            key: const ValueKey('open-session-stats'),
            tooltip: AppLocalizations.of(context)!.groupingStats,
            icon: const Icon(Symbols.bar_chart_4_bars_rounded),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (context) => SessionStatsScreen(session: session),
              ),
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  Text(
                    session.ended ? l10n.sessionEnded : l10n.roundComplete,
                    style: theme.textTheme.titleLarge,
                  ),
                  if (session.ended && session.totalEnds != null) ...[
                    const SizedBox(height: 4),
                    Text(
                      l10n.historyEndedProgress(
                        session.completedEndCount,
                        session.totalEnds!,
                      ),
                      style: theme.textTheme.bodyMedium,
                    ),
                  ],
                  const SizedBox(height: 8),
                  // A blank bale's summary counts arrows, not
                  // points (#193): the big number is the session's
                  // arrow count and the line below carries the
                  // average group spread.
                  if (session.face.blankBale) ...[
                    Text(
                      '${stats.arrowCount}',
                      style: theme.textTheme.displayMedium,
                    ),
                    const SizedBox(height: 4),
                    if (avgSpreadCm != null)
                      Text(
                        l10n.avgGroupSpread(avgSpreadCm.toStringAsFixed(1)),
                        style: theme.textTheme.bodyMedium,
                      ),
                  ] else ...[
                    Text(
                      '${stats.total}',
                      style: theme.textTheme.displayMedium,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      [
                        // X only where the session's ruleset has the
                        // ring (the face's own, or the shooter's
                        // override).
                        if (session.hasXRing) l10n.xCountShort(stats.xCount),
                        l10n.avgShort(stats.average.toStringAsFixed(1)),
                        l10n.arrowsShort(stats.arrowCount),
                      ].join(' · '),
                    ),
                  ],
                  if (avgSpreadCm != null) ...[
                    const SizedBox(height: 4),
                    Text(
                      l10n.avgGroupSpread(avgSpreadCm.toStringAsFixed(1)),
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                  if (!session.ended) _PersonalBest(session: session),
                  if (session.equipment != null) ...[
                    const SizedBox(height: 4),
                    Text(
                      l10n.withEquipmentName(session.equipment!.name),
                      style: theme.textTheme.bodySmall,
                    ),
                    // The setup it was shot with, beyond the name
                    // (#10) — what correlates score shifts with
                    // setup changes.
                    if (equipmentSummary(
                          session.equipment!.specs,
                          ref.watch(settingsProvider).value?.unitSystem ??
                              UnitSystem.imperial,
                        )
                        case final summary?)
                      Text(
                        summary,
                        style: theme.textTheme.bodySmall?.apply(
                          color: theme.colorScheme.outline,
                        ),
                      ),
                  ],
                ],
              ),
            ),
            // The value distribution is scoring vocabulary — a blank
            // bale has none to show (#193).
            if (!session.face.blankBale) ...[
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                child: Text(
                  l10n.arrowValues,
                  style: theme.textTheme.titleSmall,
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: _Distribution(distribution: stats.distribution),
              ),
            ],
            const Divider(height: 16),
            Expanded(
              // Chronological, like a paper scorecard — the live
              // strip during shooting is newest-first on purpose,
              // but a finished round reads top-down.
              // stats.ends includes a partial current end, which an
              // ended session may legitimately carry.
              child: _EndsStrip(ends: stats.ends, face: session.face),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              child: SessionReflectionCard(sessionId: session.id),
            ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: session.ended
                  ? FilledButton(
                      key: const ValueKey('ended-done'),
                      onPressed: () =>
                          ref.read(sessionProvider.notifier).parkSession(),
                      child: Text(l10n.done),
                    )
                  : Row(
                      children: [
                        Expanded(
                          child: FilledButton.tonal(
                            onPressed: () => ref
                                .read(sessionProvider.notifier)
                                .restartRound(),
                            child: Text(l10n.restartRound),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: FilledButton(
                            onPressed: () => ref
                                .read(sessionProvider.notifier)
                                .parkSession(),
                            child: Text(l10n.newSessionTitle),
                          ),
                        ),
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The completed round against the archer's best stored round of
/// the same definition (#19): totals rank first, the WA countback
/// decides ties, and a countback tie is a *visible* outcome —
/// never an arbitrary order. Free practice compares nothing (no
/// round identity); quiet until a prior completed round exists.
class _PersonalBest extends ConsumerWidget {
  const _PersonalBest({required this.session});

  final ScoringSession session;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final round = session.round;
    if (round == null) return const SizedBox.shrink();
    return ref
        .watch(allSessionsProvider)
        .maybeWhen(
          data: (all) {
            final rule = CountbackRule.forSession(session);
            CountbackRecord? best;
            for (final other in all) {
              if (other.id == session.id) continue;
              if (other.round?.id != round.id || !other.isComplete) continue;
              final record = CountbackRecord.fromSession(other);
              if (best == null ||
                  compareCountback(record, best, rule: rule) > 0) {
                best = record;
              }
            }
            if (best == null) return const SizedBox.shrink();

            final current = CountbackRecord.fromSession(session);
            final rank = compareCountback(current, best, rule: rule);
            final String line;
            if (current.total != best.total) {
              line = current.total > best.total
                  ? l10n.newPersonalBest
                  : l10n.personalBestLabel(best.total);
            } else if (rank < 0) {
              line = l10n.tiesAheadOnCountback;
            } else if (rank > 0) {
              line = l10n.tiesBehindOnCountback;
            } else {
              line = l10n.tiesEqualByCountback;
            }
            return Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                line,
                key: const ValueKey('personal-best'),
                style: Theme.of(context).textTheme.bodySmall
                    ?.apply(color: Theme.of(context).colorScheme.outline),
              ),
            );
          },
          orElse: () => const SizedBox.shrink(),
        );
  }
}
