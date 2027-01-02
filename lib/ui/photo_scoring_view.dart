import 'dart:async';
import 'dart:isolate';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image/image.dart' as img;
import 'package:material_symbols_icons/material_symbols_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../domain/holes.dart';
import '../domain/scoring.dart';
import '../domain/session.dart';
import '../domain/target_face.dart';
import '../l10n/app_localizations.dart';
import '../photos/homography.dart';
import '../photos/run_record.dart';
import '../recognition/debug_event.dart';
import '../recognition/engine.dart';
import '../recognition/isolate_work.dart';
import '../recognition/layout_check.dart';
import '../recognition/open_cv_engine.dart';
import '../recognition/rim_estimator.dart';
import '../recognition/ring_edge_evidence.dart';
import '../recognition/sheet_calibration.dart';
import '../recognition/target_selection.dart';
import 'impact_marker.dart';
import 'magnifier_lens.dart';
import 'wa_colors.dart';

/// Tap-to-score on the end photo, with perspective correction and
/// recognition proposals (docs/DESIGN.md, "Input strategy").
///
/// Calibration is user-guided: tap the outer ring's top, right,
/// bottom and left extremes — four point pairs determine the
/// homography from *photo-pixel* space to face space, kept in photo
/// pixels so it survives layout changes and feeds the recognizer
/// directly. Once calibrated, the injected [engine] runs on the
/// rectified photo and its candidates — matched against the face's
/// known holes — become *proposals* (docs/DESIGN.md, "Hole
/// subtraction", visible and reversible):
///
/// - unmatched proposals are outlined; tapping one confirms it
///   (`recognized`);
/// - proposals matching an already-counted hole are dimmed but
///   promotable — tapping one scores it (`corrected`), because
///   arrows sometimes land in old holes;
/// - a long-press dismisses a false proposal;
/// - tapping elsewhere positions an arrow by hand (`corrected` once
///   recognition has run — those taps are the recognizer's misses;
///   `manual` when recognition never succeeded);
/// - the arrow-count gap is called out ("2 arrows missing — tap
///   where they went"), covering the same-hole case two arrows in
///   one hole can never be told apart in a photo.
///
/// Undo needs no special handling: proposal consumption is *derived*
/// by matching the current end's arrows against the candidates, so
/// removing an arrow restores its proposal.
///
/// Multi-spot faces (#24): calibration fits the whole printed
/// sheet — automatically through the sheet-level joint fit, or
/// manually with four taps spanning the sheet — recognition runs
/// per spot (candidates carry their spot), and a manual tap
/// attributes the spot whose calibrated face it lands nearest.
/// Spots whose rim the fit never saw are placed from the printed
/// layout and flagged in the status chip.

/// Where recognition work runs. The pipeline — JPEG decode, the
/// rectification warp, detection — is seconds of pure CPU on a real
/// photo; running it on the UI isolate would freeze input past
/// Android's ANR timeout and never paint the progress chips. The
/// default runs it in a background isolate; widget tests inject an
/// inline runner because fake-async cannot host real isolates.
///
/// The work closures come pre-built from isolate_work.dart: one
/// written inline here would share its context with the setState
/// callbacks of the same method, dragging the State — and the
/// element tree — into a message `Isolate.run` refuses to send.
typedef RecognitionRunner = Future<T> Function<T>(FutureOr<T> Function() work);

Future<T> _runInIsolate<T>(FutureOr<T> Function() work) => Isolate.run(work);

/// Where the app runs recognition work. The isolate is the only
/// production answer; the provider exists as the app-level seam so
/// widget tests can substitute an inline runner — fake-async cannot
/// host real isolates, so the default there leaves every recognition
/// future pending and no run ever finalizes. (View-level tests hand
/// their runner to the constructor directly.)
final recognitionRunnerProvider = Provider<RecognitionRunner>(
  (ref) => _runInIsolate,
);

class PhotoScoringView extends StatefulWidget {
  const PhotoScoringView({
    super.key,
    required this.photoBytes,
    required this.face,
    required this.currentArrows,
    required this.knownHoles,
    required this.knownHolesForRecognition,
    required this.remainingArrows,
    required this.engine,
    this.learnedRim,
    this.learnedConic,
    this.recordRuns = false,
    this.runWork = _runInIsolate,
    this.lensSize = LensSize.large,
    this.showValueReadout = true,
    this.markerDiameterMm = defaultImpactMarkerDiameterMm,
    required this.onArrow,
    this.onRunSnapshot,
    this.onScoreWithoutPhoto,
    this.onHelp,
    this.endDeclares = 0,
    this.onEndDeclared,
  });

  final Uint8List photoBytes;
  final TargetFace face;

  /// Arrows of the end in progress (bright markers).
  final List<ScoredArrow> currentArrows;

  /// Already-counted holes on the face in use, excluding the current
  /// end's arrows — the display set (those arrows draw bright).
  final List<ArrowHole> knownHoles;

  /// The recognition hole set: every positioned arrow on the face in
  /// use *including* the current end's confirmed arrows, so
  /// re-running recognition subtracts them (DESIGN.md).
  final List<ArrowHole> knownHolesForRecognition;

  /// Arrows still to fill in the current end; drives the
  /// arrow-count gap banner. Null for free practice (#106): no
  /// count exists — the end closes on a Next press, and neither
  /// the banner nor the count-based run finalization applies.
  final int? remainingArrows;

  /// Free practice's Next presses, as a monotonic counter from
  /// the parent (#106). Each increase finalizes the live run with
  /// `endCompleted: true` — while this view is still mounted and
  /// its [currentArrows] are the declared end's — then hands the
  /// actual declare back through [onEndDeclared].
  final int endDeclares;

  /// The declare callback: fires after the run is finalized, so
  /// the end advances with the record already closed.
  final VoidCallback? onEndDeclared;

  /// The recognition engine (injected; the settings panel selects
  /// the provider).
  final ArrowRecognitionEngine engine;

  /// The learned single-face proposer, when its asset is ready.
  /// Null keeps the classical chain alone; multi-spot faces ignore
  /// it (the sheet fit owns their geometry).
  final RimEstimator? learnedRim;

  /// The learned conic proposer (experimental, behind the
  /// `LEARNED_CONIC` flag), when enabled and its assets are ready.
  final RingEdgeEvidence? learnedConic;

  /// The long-press lens's size — the user's setting, defaulting
  /// to large.
  final LensSize lensSize;

  /// Whether the lens shows its value readout (#203) — the user's
  /// setting, on by default.
  final bool showValueReadout;

  /// Equivalent arrow-shaft diameter of the impact marker, in
  /// millimetres.
  final double markerDiameterMm;

  /// Executes the recognition pipeline. Injectable so tests can run
  /// it inline; the closure it receives (and what it captures) must
  /// stay sendable across isolates.
  final RecognitionRunner runWork;

  /// Whether finalized recognition runs are reported through
  /// [onRunSnapshot] (M0 corpus capture — opt-in, never silent).
  final bool recordRuns;

  /// Receives a run's own facts when it is finalized: the end
  /// completed around it, it was replaced by a re-run/recalibration,
  /// or the view is going away. The scoring screen completes the
  /// snapshot into a [RunRecord] with the session context.
  final void Function(RunSnapshot snapshot)? onRunSnapshot;

  /// #103's fallback exit: the mismatch panel's "score without the
  /// photo" hands scoring back to the painted face — never through
  /// the rejected calibration. The scoring screen wires this to
  /// disabling photo scoring for the end.
  final VoidCallback? onScoreWithoutPhoto;

  /// Opens the plain-language photo-scoring help (#139) from the
  /// calibration flow. Null hides the help affordance.
  final VoidCallback? onHelp;

  /// Same contract as [TargetFaceView.onArrow], plus the
  /// provenance: confirming a proposal is `recognized`, promoting a
  /// known-hole match or positioning by hand is `corrected`.
  final void Function(
    int value,
    bool isX,
    int spot,
    double x,
    double y,
    ArrowSource source,
  )
  onArrow;

  @override
  State<PhotoScoringView> createState() => _PhotoScoringViewState();
}

class _PhotoScoringViewState extends State<PhotoScoringView> {
  /// Calibration order: top, right, bottom, left of the outer ring;
  /// face-space y is screen-down, so the top edge is (0, -1).
  static const List<(double, double)> _facePoints = [
    (0.0, -1.0),
    (1.0, 0.0),
    (0.0, 1.0),
    (-1.0, 0.0),
  ];

  /// Calibration edge names, localized, in tap order.
  List<String> _labels(AppLocalizations l10n) => [
    l10n.edgeTop,
    l10n.edgeRight,
    l10n.edgeBottom,
    l10n.edgeLeft,
  ];

  /// Photo dimensions, from a header parse — the pixels themselves
  /// are only decoded when recognition runs.
  img.DecodeInfo? _photoInfo;

  /// Calibration taps, in photo-pixel space.
  final List<Offset> _calibrationPoints = [];

  /// Photo-pixel space → face space, one entry per spot (a
  /// single-entry list on single-spot faces — the flow is the
  /// same either way).
  List<Homography>? _spotHomographies;

  /// Photo-pixel space → sheet centimeters; multi-spot faces only.
  Homography? _sheetHomography;

  /// How the sheet fit obtained each spot; multi-spot only, null
  /// for manual calibrations.
  List<SpotProvenance>? _spotProvenance;

  String? _calibrationError;

  /// Recognition results and state.
  List<CandidateMatch> _matches = const [];
  final Set<ArrowCandidate> _dismissed = {};
  bool _recognizing = false;
  bool _recognitionSucceeded = false;
  bool _recognitionFailed = false;

  /// What recognition died of, when it died — shown (verbose) or
  /// reduced to the generic fallback.
  Object? _recognitionError;
  bool _autoCalibrating = false;

  // Calibration provenance, for the run record: how the transform
  // in force was obtained, and what happened along the way.
  bool _calibrationFromAuto = false;
  bool _autoAttempted = false;
  bool _autoFailed = false;
  String? _autoFailureReason;

  /// Which auto-calibration chain stage produced the transform
  /// ('rimContour' | 'gradientVote') — null when manual.
  String? _autoEstimator;
  bool _recalibrated = false;

  /// The calibration snapshot belonging to the current run (taken
  /// when the run starts), and whether that run has already been
  /// reported through [PhotoScoringView.onRunSnapshot].
  RunCalibration? _runCalibration;
  bool _runFinalized = true;

  /// The current run's per-spot layout-check telemetry (#63's v2
  /// record), in the record's shape — captured when recognition
  /// answers (the work result, or the mismatch exception's
  /// checks-so-far), null when the run produced none.
  List<RunLayoutCheck>? _runLayoutChecks;

  /// The current run's target selection (#63), in the record's
  /// shape — captured when the auto-calibration chain answers,
  /// success or failure (a failed attempt's selection is exactly
  /// the interesting telemetry). Null when it never ran.
  RunSelection? _runSelection;

  /// The ambiguous selection awaiting the user's one-tap answer
  /// (#63's exception path): the numbered circles are up, the
  /// chain is paused — the answer aims it.
  SelectionResult? _pendingQuestion;

  /// The BoxFit.contain mapping for the current layout, assigned
  /// during build — the painter draws through it, taps convert back.
  _PhotoDisplayTransform? _display;

  /// The magnifier lens (#61): the crosshair's position while a
  /// long-press drags, null otherwise. A notifier, not setState: a
  /// drag rebuilds the lens alone — the photo and its overlay stay
  /// put, and their RepaintBoundary keeps the raster cached.
  final ValueNotifier<Offset?> _lensFocal = ValueNotifier(null);

  @override
  void initState() {
    super.initState();
    _photoInfo = _decodeInfo(widget.photoBytes);
    // Automatic calibration always runs — the only behavior; the
    // manual four-tap flow is its fallback, not a mode. Post-frame:
    // the run reports its failures through localizations, which
    // cannot be resolved from initState.
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => unawaited(_autoCalibrate()),
    );
  }

  /// Automatic calibration: estimate the homography from the face's
  /// rings. Falls back to the manual four-point flow (with the
  /// reason shown where the calibration prompt lives) when the
  /// estimator is unavailable or unconvinced.
  Future<void> _autoCalibrate() async {
    final l10n = AppLocalizations.of(context)!;
    if (_spotHomographies != null || !OpenCvEngine.isAvailable) {
      _noteAutoFailure(l10n.autoCalibrationUnavailable);
      return;
    }
    setState(() {
      _autoCalibrating = true;
      _autoAttempted = true;
    });
    try {
      final bytes = widget.photoBytes;
      final face = widget.face;
      if (face.spotCount > 1) {
        // The sheet-level joint fit: every rim matched to the
        // printed layout, unseen spots placed from it — the
        // selection (#102) scoring the layout hypotheses first, so
        // a mixed frame picks its sheet instead of rejecting both.
        final sheet = await widget.runWork(sheetCalibrationWork(bytes, face));
        if (!mounted) return;
        setState(() {
          _autoCalibrating = false;
          // The selection ran regardless of the fit's outcome — a
          // failed attempt's selection is exactly the interesting
          // telemetry (#102), and it rides the run record when
          // recording (consent-gated upload) is on.
          _runSelection = _recordSelection(sheet?.selection);
          // The exception path (#63's, inherited): an ambiguous
          // sheet selection pauses the flow and asks — one tap on
          // the numbered circles, the answer calibrates that sheet.
          // Nothing is accepted before the answer.
          _pendingQuestion =
              sheet?.selection != null && sheet!.selection!.ambiguous
              ? sheet.selection
              : null;
        });
        if (_pendingQuestion != null) return;
        if (sheet == null || !sheet.accepted) {
          _noteAutoFailure(l10n.autoCalibrationFailed);
          return;
        }
        setState(() {
          _spotHomographies = [for (final spot in sheet.spots) spot.homography];
          _sheetHomography = sheet.sheetHomography;
          _spotProvenance = [for (final spot in sheet.spots) spot.provenance];
          _calibrationFromAuto = true;
          _autoEstimator = 'sheetFit';
          _autoFailed = false;
          _autoFailureReason = null;
        });
        unawaited(_startRecognition());
        return;
      }
      // Both proposers run and arbitrate through the verify/refine
      // gate — the single automatic path.
      final dual = await widget.runWork(
        arbitratedCalibrationWork(
          bytes,
          face,
          learned: widget.learnedRim,
          learnedConic: widget.learnedConic,
        ),
      );
      if (!mounted) return;
      final selection = dual?.selection;
      final homography = dual?.homography;
      final stage = dual?.stage;
      debugEvent('auto_calibration', {
        'ok': homography != null,
        'stage': stage?.name,
        'verdict': dual?.winner?.verdict?.name,
        'disagreement': dual?.winner?.geometricDisagreement != null,
        'ambiguous': selection?.ambiguous,
      });
      // The selection ran regardless of the chain's outcome — a
      // failed attempt's selection is exactly the interesting
      // telemetry (#63), so it is captured before the branch.
      setState(() {
        _autoCalibrating = false;
        _runSelection = _recordSelection(selection);
        // The exception path: an ambiguous selection pauses the
        // chain and asks — one tap on the numbered circles, the
        // answer aims the calibration. The relaxed lock the seam
        // produced is not accepted; the run is not calibrated yet.
        _pendingQuestion = selection != null && selection.ambiguous
            ? selection
            : null;
      });
      if (_pendingQuestion != null) return;
      if (homography == null) {
        _noteAutoFailure(l10n.autoCalibrationFailed);
        return;
      }
      // #186's escalation: a contested winner whose verdict is not
      // a pass has no independent evidence resolving the conflict
      // — the proposers disagree and neither was verified, so the
      // tie-break alone would be deciding between incompatible
      // transforms. Require the manual calibration (the dim-photo
      // case). A contested winner WITH a pass verdict proceeds:
      // the pass is the independent evidence, the flag records
      // the disagreement.
      final winner = dual?.winner;
      if (winner != null &&
          winner.geometricDisagreement != null &&
          winner.verdict != SpotLayoutVerdict.pass) {
        _noteAutoFailure(l10n.autoCalibrationFailed);
        return;
      }
      setState(() {
        _spotHomographies = [homography];
        _calibrationFromAuto = true;
        _autoEstimator = stage?.name ?? 'auto';
        _autoFailed = false;
        _autoFailureReason = null;
      });
      unawaited(_startRecognition());
    } on Object catch (error) {
      debugEvent('auto_calibration', {
        'ok': false,
        'error_type': error.runtimeType.toString(),
      });
      if (!mounted) return;
      setState(() => _autoCalibrating = false);
      _noteAutoFailure(l10n.autoCalibrationFailed);
    }
  }

  void _noteAutoFailure(String reason) {
    setState(() {
      _calibrationError = AppLocalizations.of(context)!
          .calibrationFailedHint(reason);
      _autoFailed = true;
      _autoFailureReason = reason;
    });
  }

  /// The ambiguity question's answer (#63): the tapped candidate
  /// aims the chain, and the pick rides the selection telemetry.
  Future<void> _answerSelectionQuestion(int index) async {
    final question = _pendingQuestion;
    if (question == null || index < 0 || index >= question.candidates.length) {
      return;
    }
    final l10n = AppLocalizations.of(context)!;
    setState(() {
      _pendingQuestion = null;
      _autoCalibrating = true;
    });
    try {
      if (widget.face.spotCount > 1) {
        // The sheet half (#102): the answer indexes the layout
        // hypotheses, which the work re-enumerates deterministically
        // — no re-scoring, mirroring the single-spot contract.
        final sheet = await widget.runWork(
          sheetCalibrationWork(
            widget.photoBytes,
            widget.face,
            pickHypothesis: question.candidates[index].poolIndex,
          ),
        );
        if (!mounted) return;
        setState(() => _autoCalibrating = false);
        if (sheet == null || !sheet.accepted) {
          _noteAutoFailure(l10n.autoCalibrationFailed);
          return;
        }
        setState(() {
          _spotHomographies = [for (final spot in sheet.spots) spot.homography];
          _sheetHomography = sheet.sheetHomography;
          _spotProvenance = [for (final spot in sheet.spots) spot.provenance];
          _calibrationFromAuto = true;
          _autoEstimator = 'sheetFit';
          _autoFailed = false;
          _autoFailureReason = null;
          // The answered question's telemetry: the original
          // selection, the user's pick on it.
          _runSelection = _recordSelection(question, userPick: index);
        });
        unawaited(_startRecognition());
        return;
      }
      final result = await widget.runWork(
        faceCalibrationWork(
          widget.photoBytes,
          widget.face,
          pickPoolIndex: question.candidates[index].poolIndex,
        ),
      );
      if (!mounted) return;
      setState(() => _autoCalibrating = false);
      final homography = result?.homography;
      if (result == null || homography == null) {
        _noteAutoFailure(l10n.autoCalibrationFailed);
        return;
      }
      setState(() {
        _spotHomographies = [homography];
        _calibrationFromAuto = true;
        _autoEstimator = result.stage.name;
        _autoFailed = false;
        _autoFailureReason = null;
        // The answered question's telemetry: the original
        // selection, the user's pick on it.
        _runSelection = _recordSelection(question, userPick: index);
      });
      unawaited(_startRecognition());
    } on Object {
      if (!mounted) return;
      setState(() => _autoCalibrating = false);
      _noteAutoFailure(l10n.autoCalibrationFailed);
    }
  }

  @override
  void didUpdateWidget(PhotoScoringView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.photoBytes != widget.photoBytes) {
      // A new photo invalidates the calibration. (The scoring screen
      // keys this view by content hash, so this is belt-and-braces.)
      setState(() {
        _photoInfo = _decodeInfo(widget.photoBytes);
        _calibrationPoints.clear();
        _spotHomographies = null;
        _sheetHomography = null;
        _spotProvenance = null;
        _calibrationError = null;
        _resetRecognition();
      });
    }
    // Settings load asynchronously, so the view can mount with the
    // loading defaults (any engine) before the saved selection
    // arrives — react when it does.
    if (oldWidget.engine != widget.engine && _spotHomographies != null) {
      // Proposals from the previous engine must not linger: they
      // would misattribute arrows to the wrong provider.
      unawaited(_startRecognition());
    }
    // The end completed around the current run: its leftover
    // proposals are implicit acceptances now. Count-discipline
    // sessions only — free practice closes its ends on Next.
    if (oldWidget.remainingArrows != null &&
        oldWidget.remainingArrows! > 0 &&
        widget.remainingArrows == 0) {
      _finalizeRun(endCompleted: true);
    }
    // Free practice's Next (#106): the end is being declared with
    // this view still mounted — finalize the run with the end's
    // arrows ([currentArrows] is still the declared end's; the
    // declare itself happens in the callback), then hand the
    // declare back.
    if (widget.endDeclares > oldWidget.endDeclares) {
      _finalizeRun(endCompleted: true);
      widget.onEndDeclared?.call();
    }
    // Switching automatic → manual keeps any existing calibration:
    // it is valid geometry however it was obtained.
  }

  static img.DecodeInfo? _decodeInfo(Uint8List bytes) =>
      img.findDecoderForData(bytes)?.startDecode(bytes);

  @override
  void dispose() {
    // A run still unfinalized when the view goes away (photo
    // replaced, end advanced) is reported as pending, not accepted.
    _finalizeRun(endCompleted: false);
    _lensFocal.dispose();
    super.dispose();
  }

  // -- Run recording (M0 corpus capture) ---------------------------------

  /// The calibration as the current run sees it: the transform, how
  /// it was obtained, and what happened along the way.
  RunCalibration? get _calibrationSnapshot {
    final spotHomographies = _spotHomographies;
    if (spotHomographies == null) return null;
    // Multi-spot records serialize the sheet transform (photo →
    // sheet cm); single-spot records the face transform, as ever.
    final matrix = (_sheetHomography ?? spotHomographies.single).matrix;
    return RunCalibration(
      mode: _calibrationFromAuto
          ? RunCalibrationMode.automatic
          : RunCalibrationMode.manual,
      taps: [for (final tap in _calibrationPoints) (tap.dx, tap.dy)],
      homography: matrix,
      autoAttempted: _autoAttempted,
      autoFailed: _autoFailed,
      failureReason: _autoFailureReason,
      redone: _recalibrated,
      estimator: _calibrationFromAuto ? _autoEstimator : null,
      spotProvenance: _spotProvenance == null
          ? null
          : [for (final provenance in _spotProvenance!) provenance.name],
    );
  }

  /// Reports the current run through [PhotoScoringView.onRunSnapshot],
  /// once: when the end completed around it ([endCompleted] true,
  /// [completingArrow] carrying the arrow that filled it), or when
  /// it is being replaced or abandoned (false — the record's
  /// pending outcome). Runs that never executed (no calibration, or
  /// recognition never attempted) have nothing to report.
  void _finalizeRun({
    required bool endCompleted,
    ScoredArrow? completingArrow,
  }) {
    final calibration = _runCalibration;
    if (!widget.recordRuns ||
        _runFinalized ||
        calibration == null ||
        (!_recognitionSucceeded && !_recognitionFailed)) {
      return;
    }
    _runFinalized = true;
    widget.onRunSnapshot?.call(
      RunSnapshot(
        engineId: widget.engine.id.name,
        photoWidth: _photoInfo?.width ?? 0,
        photoHeight: _photoInfo?.height ?? 0,
        calibration: calibration,
        matches: List.of(_matches),
        dismissed: Set.of(_dismissed),
        arrows: [...widget.currentArrows, ?completingArrow],
        endCompleted: endCompleted,
        degradedToManual: _recognitionFailed && !_recognitionSucceeded,
        layoutChecks: _runLayoutChecks,
        selection: _runSelection,
      ),
    );
  }

  bool get _calibrating => _spotHomographies == null;

  void _resetRecognition() {
    // Whatever run was in flight dies here (a new photo, a
    // recalibration): report it before its state is gone.
    _finalizeRun(endCompleted: false);
    _matches = const [];
    _dismissed.clear();
    _recognizing = false;
    _recognitionSucceeded = false;
    _recognitionFailed = false;
    _recognitionError = null;
    _autoCalibrating = false;
    _runCalibration = null;
    _runLayoutChecks = null;
    _runSelection = null;
    _pendingQuestion = null;
    _runFinalized = true;
  }

  // -- Recognition ---------------------------------------------------------

  /// Runs the engine on the rectified photo and matches its
  /// candidates against the known holes (the current end's confirmed
  /// arrows included, so re-runs subtract them).
  Future<void> _startRecognition() async {
    final spotHomographies = _spotHomographies;
    if (spotHomographies == null || _recognizing) return;
    // The run being replaced — its outcomes are final as of now.
    _finalizeRun(endCompleted: false);
    setState(() {
      _recognizing = true;
      _recognitionSucceeded = false;
      _recognitionFailed = false;
      _recognitionError = null;
      _matches = const [];
      _dismissed.clear();
      // The calibration this run executes under, snapshotted before
      // anything can change it.
      _runCalibration = _calibrationSnapshot;
      _runLayoutChecks = null;
      _runFinalized = false;
    });
    final engine = widget.engine;
    try {
      final bytes = widget.photoBytes;
      final face = widget.face;
      // #62's derived-spot gate: only geometry-placed spots must
      // earn a layout pass — rim-confirmed (seenRefined) and
      // hand-tapped (manual: no provenance list) spots keep the
      // check's can't-verify tolerance.
      final requireLayoutPass = [
        for (final provenance in _spotProvenance ?? const <SpotProvenance>[])
          provenance == SpotProvenance.derived,
      ];
      final watch = Stopwatch()..start();
      final result = await widget.runWork(
        recognitionWork(
          bytes: bytes,
          face: face,
          engine: engine,
          spotHomographies: spotHomographies,
          requireLayoutPass: requireLayoutPass,
        ),
      );
      debugEvent('recognition_run', {
        'engine': engine.id.name,
        'photo_bytes': bytes.length,
        'run_ms': watch.elapsedMilliseconds,
        'candidates': result.candidates.length,
        'ok': true,
      });
      if (!mounted) return;
      setState(() {
        _matches = matchAgainstKnownHoles(
          candidates: result.candidates,
          knownHoles: widget.knownHolesForRecognition,
          face: widget.face,
        );
        _runLayoutChecks = _recordLayoutChecks(result.checks);
        _recognizing = false;
        _recognitionSucceeded = true;
      });
    } on Object catch (error) {
      debugEvent('recognition_run', {
        'engine': engine.id.name,
        'ok': false,
        'error_type': error.runtimeType.toString(),
      });
      // The photo flow must survive engine failures: fall back to
      // plain tap-to-score. The reason rides the run record.
      if (!mounted) return;
      setState(() {
        _recognizing = false;
        _recognitionFailed = true;
        _recognitionError = error;
        // A mismatched run is an interesting run (#63): its per-spot
        // verdicts ride the degraded record too.
        if (error is LayoutMismatchException) {
          _runLayoutChecks = _recordLayoutChecks(error.checks);
        }
      });
    }
  }

  /// Maps the recognition layer's per-spot checks into the record's
  /// shape — the summary vocabulary into the record's (#63's v2
  /// telemetry; the record cannot import the recognition layer, so
  /// the view translates, as it does for spot provenance).
  List<RunLayoutCheck> _recordLayoutChecks(List<SpotLayoutCheck> checks) => [
    for (final check in checks)
      RunLayoutCheck(
        spot: check.spot,
        verdict: switch (check.verdict) {
          SpotLayoutVerdict.pass => RunLayoutCheckVerdict.pass,
          SpotLayoutVerdict.mismatch => RunLayoutCheckVerdict.mismatch,
          SpotLayoutVerdict.cantVerify => RunLayoutCheckVerdict.cantVerify,
          SpotLayoutVerdict.skipped => RunLayoutCheckVerdict.skipped,
        },
        reason: check.reason,
        unclassifiableShare: check.unclassifiableShare,
        measured: check.measured,
      ),
  ];

  /// Maps the recognition layer's selection result into the
  /// record's shape (#63's `selection` telemetry — the record
  /// cannot import the recognition layer, the same translation
  /// pattern as the layout checks). [userPick] records the
  /// ambiguity question's answer when it fired.
  RunSelection? _recordSelection(SelectionResult? selection, {int? userPick}) =>
      selection == null
      ? null
      : RunSelection(
          candidates: [
            for (final candidate in selection.candidates)
              RunSelectionCandidate(
                x: candidate.x,
                y: candidate.y,
                radius: candidate.radius,
                source: candidate.source,
                typeScore: candidate.typeScore,
              ),
          ],
          winner: selection.winner,
          margin: selection.margin,
          ambiguous: selection.ambiguous,
          relaxed: selection.relaxed,
          userPick: userPick,
        );

  /// Proposals already turned into arrows — derived from the current
  /// end's arrows, so undo restores a proposal by itself.
  Set<ArrowCandidate> get _consumed {
    final tolerance = holeTolerance(widget.face);
    final consumed = <ArrowCandidate>{};
    for (final arrow in widget.currentArrows) {
      if (!arrow.hasPosition) continue;
      for (final match in _matches) {
        if (match.matchesKnown) continue;
        final candidate = match.candidate;
        if (candidate.spot != arrow.spot) continue;
        final distance = math.sqrt(
          (candidate.x - arrow.x!) * (candidate.x - arrow.x!) +
              (candidate.y - arrow.y!) * (candidate.y - arrow.y!),
        );
        if (distance <= tolerance) consumed.add(candidate);
      }
    }
    return consumed;
  }

  /// Unmatched, unconfirmed, undismissed proposals — the end's
  /// likely arrows.
  List<ArrowCandidate> get _pending => [
    for (final match in _matches)
      if (!match.matchesKnown &&
          !_consumed.contains(match.candidate) &&
          !_dismissed.contains(match.candidate))
        match.candidate,
  ];

  /// Proposals sitting on already-counted holes — dimmed, but
  /// promotable (arrows do land in old holes).
  List<ArrowCandidate> get _promotable => [
    for (final match in _matches)
      if (match.matchesKnown && !_dismissed.contains(match.candidate))
        match.candidate,
  ];

  // -- Input ---------------------------------------------------------------

  void _handleTap(Offset position) {
    final display = _display;
    // An undecodable photo has no pixel space to map into; the
    // capture pipeline guarantees decodability, so this is a guard,
    // not a flow.
    if (display == null) return;
    if (_calibrating) {
      _handleCalibrationTap(display.toPixel(position));
      return;
    }
    _handleScoringTap(position);
  }

  void _handleCalibrationTap(Offset pixel) {
    setState(() {
      _calibrationPoints.add(pixel);
      if (_calibrationPoints.length == _facePoints.length) {
        try {
          if (widget.face.spotCount > 1) {
            // Four taps spanning the sheet; the printed layout
            // places every spot from them.
            final points = widget.face.sheetCalibrationPointsCm;
            final sheet = Homography.fromPointPairs([
              for (var i = 0; i < points.length; i++)
                HomographyPointPair(
                  photoX: _calibrationPoints[i].dx,
                  photoY: _calibrationPoints[i].dy,
                  faceX: points[i].x,
                  faceY: points[i].y,
                ),
            ]);
            _sheetHomography = sheet;
            _spotProvenance = null; // Manual: taps placed everything.
            _spotHomographies = [
              for (var spot = 0; spot < widget.face.spotCount; spot++)
                spotFromUnitCircle(widget.face, spot).inverse.compose(sheet),
            ];
          } else {
            _spotHomographies = [
              Homography.fromPointPairs([
                for (var i = 0; i < _facePoints.length; i++)
                  HomographyPointPair(
                    photoX: _calibrationPoints[i].dx,
                    photoY: _calibrationPoints[i].dy,
                    faceX: _facePoints[i].$1,
                    faceY: _facePoints[i].$2,
                  ),
              ]),
            ];
          }
          _calibrationError = null;
          _calibrationFromAuto = false;
          _autoEstimator = null;
        } on ArgumentError {
          _calibrationError = AppLocalizations.of(context)!
              .calibrationInvalidPoints;
          _calibrationPoints.clear();
          return;
        }
      }
    });
    if (_spotHomographies != null) {
      unawaited(_startRecognition());
    }
  }

  /// The proposal a release at [position] would snap to, and
  /// whether it sits on a known hole (promotable) — the shared
  /// half of the scoring tap and the lens readout (#203), so the
  /// preview names exactly what the release will do.
  (ArrowCandidate, bool)? _snapTarget(Offset position) {
    // Snap to the nearest proposal within one hole diameter (the
    // hole-matching tolerance) — deliberately generous so proposals
    // are easy to hit.
    final snapRadius = _snapRadiusView;
    var best = snapRadius;
    ArrowCandidate? target;
    var promote = false;
    for (final candidate in _pending) {
      final distance = (position - _candidateView(candidate)).distance;
      if (distance < best) {
        best = distance;
        target = candidate;
        promote = false;
      }
    }
    for (final candidate in _promotable) {
      final distance = (position - _candidateView(candidate)).distance;
      if (distance < best) {
        best = distance;
        target = candidate;
        promote = true;
      }
    }
    return target == null ? null : (target, promote);
  }

  /// The hand-placement mapping for a view-space position away
  /// from every proposal: the nearest calibrated spot's frame and
  /// its face-normalized coordinates — shared by the scoring tap
  /// and the lens readout (#203).
  (int, double, double) _handPlacement(Offset position) {
    final pixel = _display!.toPixel(position);
    var spot = 0;
    var bestRadial = double.infinity;
    for (var i = 0; i < _spotHomographies!.length; i++) {
      final (tu, tv) = _spotHomographies![i].apply(pixel.dx, pixel.dy);
      final radial = math.sqrt(tu * tu + tv * tv);
      if (radial < bestRadial) {
        bestRadial = radial;
        spot = i;
      }
    }
    final (u, v) = _spotHomographies![spot].apply(pixel.dx, pixel.dy);
    return (spot, u, v);
  }

  void _handleScoringTap(Offset position) {
    // #103's block: the mismatch state owns its exits — the panel's
    // recalibrate or score-without-photo — and a tap through the
    // rejected calibration is not one of them. Production only;
    // the developer gate keeps taps live for debugging.
    if (_mismatchBlocked) return;
    final snap = _snapTarget(position);
    if (snap != null) {
      final (target, promote) = snap;
      _confirm(
        target,
        promote ? ArrowSource.corrected : ArrowSource.recognized,
      );
      return;
    }

    // A tap away from every proposal positions an arrow by hand —
    // on a multi-spot face, the spot whose calibrated face the tap
    // lands nearest (its center at that face's origin).
    final (spot, u, v) = _handPlacement(position);
    final score = scoreArrow(widget.face, u, v);
    _emitArrow(
      score.value,
      score.isX,
      spot,
      u,
      v,
      // Once recognition has run, hand-positioned arrows are its
      // misses — that is what `corrected` measures.
      _recognitionSucceeded ? ArrowSource.corrected : ArrowSource.manual,
    );
  }

  /// The lens's readout (#203): names what a release at the
  /// crosshair will do — the proposal a release there would snap
  /// to (its own score), otherwise the hand-placed arrow's score
  /// at the position. Mirrors the scoring tap exactly; states
  /// where a release would not score (calibrating, the mismatch
  /// block, no calibration yet) show nothing.
  Widget? _lensReadout(Offset position) {
    if (_calibrating || _mismatchBlocked || _spotHomographies == null) {
      return null;
    }
    final display = _display;
    if (display == null) return null;
    final ArrowScore score;
    final snap = _snapTarget(position);
    if (snap != null) {
      score = scoreArrow(widget.face, snap.$1.x, snap.$1.y);
    } else {
      final (_, u, v) = _handPlacement(position);
      score = scoreArrow(widget.face, u, v);
    }
    return LensReadout(
      label: score.notation,
      background: score.value == 0
          ? null
          : faceRingColor(widget.face, score.value),
      foreground: score.value == 0
          ? null
          : faceOnRingColor(widget.face, score.value),
    );
  }

  /// Emits an arrow to the parent — and, when that arrow completes
  /// the end, finalizes the run record right here: the domain
  /// auto-advances the instant the last arrow lands (the current
  /// end empties, `remainingArrows` resets, this view unmounts), so
  /// there is no later moment where the completion is still
  /// observable. The completing arrow rides along explicitly — the
  /// parent's arrow list will not include it until the next build.
  void _emitArrow(
    int value,
    bool isX,
    int spot,
    double x,
    double y,
    ArrowSource source,
  ) {
    widget.onArrow(value, isX, spot, x, y, source);
    if (widget.remainingArrows != null && widget.remainingArrows! <= 1) {
      _finalizeRun(
        endCompleted: true,
        completingArrow: ScoredArrow(
          value: value,
          isX: isX,
          spot: spot,
          x: x,
          y: y,
          source: source,
        ),
      );
    }
  }

  /// Dismisses a false-positive proposal — the ✕ chip's path
  /// (#61; formerly the long-press, which the lens now owns). The
  /// `dismissed` run-record outcome is unchanged: only the gesture
  /// moved.
  void _dismiss(ArrowCandidate candidate) {
    setState(() => _dismissed.add(candidate));
  }

  void _confirm(ArrowCandidate candidate, ArrowSource source) {
    final score = scoreArrow(widget.face, candidate.x, candidate.y);
    _emitArrow(
      score.value,
      score.isX,
      candidate.spot,
      candidate.x,
      candidate.y,
      source,
    );
  }

  // Face-space helpers over the current calibration.

  /// A spot-local face-space point in view coordinates.
  Offset _spotToView(int spot, double x, double y) {
    final (px, py) = _spotHomographies![spot].inverse.apply(x, y);
    return _display!.toWidget(Offset(px, py));
  }

  Offset _candidateView(ArrowCandidate candidate) =>
      _spotToView(candidate.spot, candidate.x, candidate.y);

  /// The semantics label for a confirmable candidate (#112): the
  /// score it would land, in notation form, with its spot on a
  /// multi-spot face.
  String _candidateSemanticsLabel(
    AppLocalizations l10n,
    ArrowCandidate candidate, {
    required bool promotable,
  }) {
    final score = scoreArrow(widget.face, candidate.x, candidate.y);
    final value = promotable
        ? l10n.promotableSemantics(score.notation)
        : l10n.proposalSemantics(score.notation);
    if (widget.face.spotCount == 1) return value;
    return '${l10n.spotLabel(candidate.spot + 1)}, $value';
  }

  /// One hole radius in view pixels — the snap radius: how close a
  /// tap must be to a proposal to confirm it.
  double get _snapRadiusView =>
      (_spotToView(0, 0, 0) - _spotToView(0, holeTolerance(widget.face), 0))
          .distance;

  // -- Build ---------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context)!;
    return LensGestureDetector(
      key: const ValueKey('photo-scoring-view'),
      onTap: _handleTap,
      // #61: the lens owns long-press — press-and-hold opens it
      // above the finger, the drag moves the crosshair, and the
      // release runs the tap semantics at the crosshair: the same
      // snap-to-proposal confirm or hand placement a tap there
      // would do. Dismissal moved to the ✕ chip on each proposal.
      onFocalChange: (focal) => _lensFocal.value = focal,
      onPlace: (focal) {
        _lensFocal.value = null;
        final display = _display;
        if (display == null) return;
        if (_calibrating) {
          // The calibration taps get the lens too (#61): precise
          // ring extremes mean a better homography for the end.
          _handleCalibrationTap(display.toPixel(focal));
        } else {
          _handleScoringTap(focal);
        }
      },
      child: LayoutBuilder(
        builder: (context, constraints) {
          final info = _photoInfo;
          _display = (info == null)
              ? null
              : _PhotoDisplayTransform(
                  photoSize: Size(
                    info.width.toDouble(),
                    info.height.toDouble(),
                  ),
                  widgetSize: constraints.biggest,
                );
          final contentSize = constraints.biggest;
          // The photo and its overlay — rendered once full-size and
          // again inside the lens (a decode-cache hit and a cheap
          // repaint), so the lens magnifies exactly what the eye
          // sees, proposals included.
          Widget photoContent() => Stack(
            fit: StackFit.expand,
            children: [
              Image.memory(
                widget.photoBytes,
                fit: BoxFit.contain,
                gaplessPlayback: true,
              ),
              // #112: the painted overlay — rings, markers,
              // proposals — stays decorative in the semantics tree;
              // the actionable nodes are the Stack-positioned
              // semantics nodes and chips above.
              ExcludeSemantics(
                child: CustomPaint(
                  painter: _PhotoOverlayPainter(
                    calibrationPoints: List.of(_calibrationPoints),
                    display: _display,
                    spotHomographies: _spotHomographies == null
                        ? null
                        : List.of(_spotHomographies!),
                    face: widget.face,
                    currentArrows: widget.currentArrows,
                    knownHoles: widget.knownHoles,
                    pending: _pending,
                    promotable: _promotable,
                    proposalColor: theme.colorScheme.primary,
                    chipClear: _spotHomographies == null
                        ? 0
                        : _snapRadiusView + _dismissChipGap,
                    markerDiameterMm: widget.markerDiameterMm,
                  ),
                ),
              ),
            ],
          );
          // #112: the proposals' confirm affordance, carried to
          // assistive tech. The markers are canvas-painted and
          // confirmed by the snap-to-proposal tap; each gets a
          // semantics-only node on its marker — button role, the
          // score it would land (its spot on a multi-spot face),
          // and the same confirm the tap performs. No child, so
          // no pointer presence: the surface's own tap routing
          // is untouched.
          Widget proposalSemantics(
            Key key,
            ArrowCandidate candidate, {
            required bool promotable,
          }) {
            final view = _candidateView(candidate);
            final side = math.max(2 * _snapRadiusView, 40.0);
            return Positioned(
              key: key,
              left: (view.dx - side / 2).clamp(
                0,
                math.max(0, contentSize.width - side),
              ),
              top: (view.dy - side / 2).clamp(
                0,
                math.max(0, contentSize.height - side),
              ),
              width: side,
              height: side,
              child: Semantics(
                // A node of its own: without the container the
                // annotations would merge into the photo surface's
                // ancestor node (#112).
                container: true,
                button: true,
                label: _candidateSemanticsLabel(
                  l10n,
                  candidate,
                  promotable: promotable,
                ),
                onTap: () => _confirm(
                  candidate,
                  promotable ? ArrowSource.corrected : ArrowSource.recognized,
                ),
              ),
            );
          }

          return Stack(
            fit: StackFit.expand,
            children: [
              // The photo and its overlay are static while the lens drags:
              // their own layer keeps the raster cached, so a drag
              // costs the lens, not a full-screen repaint.
              RepaintBoundary(child: photoContent()),
              // #63's ambiguity question: one numbered circle per
              // candidate target, and the prompt — one tap answers,
              // the answer aims the chain. (The manual calibration
              // taps stay available underneath: the user who
              // ignores the circles and taps rim extremes is
              // answering the same question their way.)
              if (_pendingQuestion != null)
                Positioned(
                  key: const ValueKey('selection-question'),
                  top: 8,
                  left: 8,
                  right: 8,
                  child: Material(
                    color: theme.colorScheme.inverseSurface,
                    borderRadius: BorderRadius.circular(8),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      child: Text(
                        l10n.selectionQuestion,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: theme.colorScheme.onInverseSurface,
                        ),
                      ),
                    ),
                  ),
                ),
              if (_pendingQuestion case final question?)
                for (final (index, candidate) in question.candidates.indexed)
                  () {
                    final view = _display?.toWidget(
                      Offset(candidate.x, candidate.y),
                    );
                    if (view == null) return const SizedBox.shrink();
                    return Positioned(
                      key: ValueKey('selection-pick-$index'),
                      left: (view.dx - 20).clamp(
                        0,
                        math.max(0, contentSize.width - 40),
                      ),
                      top: (view.dy - 20).clamp(
                        0,
                        math.max(0, contentSize.height - 40),
                      ),
                      child: _SelectionPickChip(
                        number: index + 1,
                        onTap: () => _answerSelectionQuestion(index),
                      ),
                    );
                  }(),
              // The ✕ chips (#61): one per pending proposal, at its
              // top-right — a full snap radius plus the chip's half
              // clear of the marker, so a confirming tap inside the
              // snap circle can never land on the chip (the snap
              // radius is small on big faces — a fraction of it is
              // not enough clearance).
              for (final (index, candidate) in _pending.indexed)
                () {
                  final view = _candidateView(candidate);
                  final clear = _snapRadiusView + _dismissChipGap;
                  return Positioned(
                    key: ValueKey('dismiss-proposal-$index'),
                    left: (view.dx + clear - 12).clamp(
                      0,
                      math.max(0, contentSize.width - 24),
                    ),
                    top: (view.dy - clear - 12).clamp(
                      0,
                      math.max(0, contentSize.height - 24),
                    ),
                    child: _DismissChip(
                      semanticsLabel: l10n.dismissProposal,
                      onDismiss: () => _dismiss(candidate),
                    ),
                  );
                }(),
              // #112: the proposals' confirm affordance, carried to
              // assistive tech (the builder-local node builder sits
              // beside photoContent, above the Stack).
              for (final (index, candidate) in _pending.indexed)
                proposalSemantics(
                  ValueKey('proposal-semantics-$index'),
                  candidate,
                  promotable: false,
                ),
              for (final (index, candidate) in _promotable.indexed)
                proposalSemantics(
                  ValueKey('promotable-semantics-$index'),
                  candidate,
                  promotable: true,
                ),
              // #112: the lens magnifies the eye's view — transient, and its
              // crosshair is decoration; excluded from the semantics
              // tree rather than noise. The focal notifier rebuilds
              // the lens alone: the photo beneath is not re-laid-out
              // or repainted while the finger drags.
              LensOverlay(
                focal: _lensFocal,
                contentSize: contentSize,
                size: widget.lensSize,
                excludeSemantics: true,
                // #203: the notation a release at the crosshair will
                // enter — the snap-or-place outcome, not the raw
                // position — unless the user turned the readout off.
                readoutBuilder: widget.showValueReadout ? _lensReadout : null,
                // Photo pixels soften past native resolution at 3× —
                // expected; the rings stay readable.
                child: photoContent(),
              ),
              if (widget.onHelp != null)
                Align(
                  alignment: Alignment.topLeft,
                  child: Padding(
                    padding: const EdgeInsets.all(4),
                    child: IconButton(
                      key: const ValueKey('photo-help'),
                      tooltip: AppLocalizations.of(context)!.photoHelpTitle,
                      icon: const Icon(Icons.help_outline),
                      onPressed: widget.onHelp,
                    ),
                  ),
                ),
              if (_calibrating)
                Align(
                  alignment: Alignment.topCenter,
                  child: Padding(
                    padding: const EdgeInsets.all(8),
                    child: _calibrationChip(theme),
                  ),
                )
              else ...[
                // The corner recalibrate steps aside while the
                // mismatch panel is up — it carries its own.
                if (_mismatchPanel == null)
                  Align(
                    alignment: Alignment.topRight,
                    child: Padding(
                      padding: const EdgeInsets.all(8),
                      child: TextButton(
                        key: const ValueKey('recalibrate'),
                        // Recalibrate always means the manual flow:
                        // pressing it after an automatic calibration
                        // means the user disagrees with that result.
                        onPressed: _startRecalibration,
                        child: Text(AppLocalizations.of(context)!.recalibrate),
                      ),
                    ),
                  ),
                if (_mismatchPanel case final panel?)
                  Align(
                    alignment: Alignment.topCenter,
                    child: Padding(
                      padding: const EdgeInsets.all(8),
                      child: panel,
                    ),
                  )
                else if (_statusText != null)
                  Align(
                    alignment: Alignment.topCenter,
                    child: Padding(
                      padding: const EdgeInsets.all(8),
                      child: _statusChip(theme, _statusText!),
                    ),
                  ),
              ],
            ],
          );
        },
      ),
    );
  }

  /// Informational chip: never eats input — a decorated container is
  /// hit-testable, which would block the photo (and the recalibrate
  /// button) underneath.
  Widget _statusChip(ThemeData theme, String text) => IgnorePointer(
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Text(
        text,
        key: const ValueKey('recognition-status'),
        style: theme.textTheme.bodyMedium,
      ),
    ),
  );

  /// The calibration prompt chip — #107: on sheets the words gain
  /// the arrangement's miniature beside them, the next tap marked
  /// on the rim it belongs to. The ask becomes a picture per
  /// scenario (a column for vertical sheets, a triangle for
  /// triangular ones), not words the user must map onto an angled
  /// or rotated photo.
  Widget _calibrationChip(ThemeData theme) {
    final prompt = _calibrationPrompt;
    if (widget.face.spotCount == 1) {
      return _statusChip(theme, prompt);
    }
    return IgnorePointer(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: theme.colorScheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            _SheetTapDiagram(
              face: widget.face,
              next: _calibrationPoints.length,
            ),
            const SizedBox(width: 10),
            Flexible(
              child: Text(
                prompt,
                key: const ValueKey('recognition-status'),
                style: theme.textTheme.bodyMedium,
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// The recognition status line: progress, failure (with its reason
  /// when verbose), or the arrow-count gap.
  /// #103's block: a measured contradiction between the
  /// calibration and the face type hard-blocks photo tap-scoring —
  /// taps would score through known-wrong geometry (a ~20%
  /// compressed calibration reads a 10 as a 9). The mismatch
  /// panel's actions are this state's exits.
  bool get _mismatchBlocked =>
      _recognitionFailed && _recognitionError is LayoutMismatchException;

  /// Recalibrate always means the manual flow: pressing it after an
  /// automatic calibration means the user disagrees with that
  /// result — and after a mismatch (#103) it is THE way back to
  /// scoring on this photo.
  void _startRecalibration() {
    setState(() {
      // A redo of an accepted calibration — one of the signals the
      // run record cares about.
      _recalibrated = _spotHomographies != null;
      _calibrationPoints.clear();
      _spotHomographies = null;
      _sheetHomography = null;
      _spotProvenance = null;
      _calibrationError = null;
      _resetRecognition();
    });
  }

  /// #103's actionable failure panel: the mismatch state's plain
  /// cause, the measured reading as the detail line, the retype
  /// suggestion where the table names a type, and the two ways out
  /// — recalibrate (primary, keeps the photo) or score without it
  /// (the painted face, never through the rejected transform).
  Widget? get _mismatchPanel {
    final error = _recognitionError;
    if (!_recognitionFailed || error is! LayoutMismatchException) {
      return null;
    }
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context)!;
    final suggestion = _spotSheetSignature(error.checks)
        ? l10n.looksLikeSpotFace
        : null;
    return Container(
      key: const ValueKey('mismatch-panel'),
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
      decoration: BoxDecoration(
        color: theme.colorScheme.errorContainer,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            l10n.ringsDontMatch,
            style: theme.textTheme.titleSmall?.apply(
              color: theme.colorScheme.onErrorContainer,
            ),
          ),
          if (suggestion != null) ...[
            const SizedBox(height: 2),
            Text(
              suggestion,
              style: theme.textTheme.bodySmall?.apply(
                color: theme.colorScheme.onErrorContainer,
                fontStyle: FontStyle.italic,
              ),
            ),
          ],
          const SizedBox(height: 4),
          // Wrap, not Row: the actions flow to a second line on
          // narrow screens and long locales rather than overflow.
          // One quiet style for both — the panel is the visual
          // event; position carries the emphasis (recalibrate
          // rightmost, the conventional primary slot).
          Wrap(
            alignment: WrapAlignment.end,
            spacing: 8,
            runSpacing: 4,
            children: [
              TextButton(
                key: const ValueKey('mismatch-score-without-photo'),
                onPressed: widget.onScoreWithoutPhoto,
                child: Text(l10n.scoreWithoutPhoto),
              ),
              TextButton(
                key: const ValueKey('mismatch-recalibrate'),
                onPressed: _startRecalibration,
                child: Text(l10n.recalibrate),
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// Whether the mismatch's measured tables carry the 5-zone spot
  /// signature — gold→red at ~0.4, red→blue at ~0.8, no black or
  /// white readable — while a 10-zone single is selected: the
  /// field-verified confusion the retype suggestion names.
  bool _spotSheetSignature(List<SpotLayoutCheck> checks) {
    if (widget.face.spotCount != 1 || widget.face.zoneCount != 10) {
      return false;
    }
    for (final check in checks) {
      final r = check.measured['R'];
      final b = check.measured['B'];
      if (r == null || b == null) continue;
      if ((r - 0.4).abs() <= 0.1 &&
          (b - 0.8).abs() <= 0.1 &&
          !check.measured.containsKey('K') &&
          !check.measured.containsKey('W')) {
        return true;
      }
    }
    return false;
  }

  String? get _statusText {
    final l10n = AppLocalizations.of(context)!;
    if (_recognizing) return l10n.recognizing;
    if (_recognitionFailed) {
      return l10n.recognitionFailed;
    }
    final remaining = widget.remainingArrows;
    if (remaining != null) {
      final missing = remaining - _pending.length;
      if (missing > 0) return l10n.arrowsMissing(missing);
    }
    final placed =
        _spotProvenance
            ?.where((provenance) => provenance == SpotProvenance.derived)
            .length ??
        0;
    if (placed > 0) return l10n.spotsFromLayout(placed);
    return null;
  }

  String get _calibrationPrompt {
    final l10n = AppLocalizations.of(context)!;
    if (_autoCalibrating) return l10n.calibrating;
    // Once the user starts tapping, the tap-by-tap guidance takes
    // priority over the failure that sent them here — the recovery
    // must not stay stuck on the error message (the live-device
    // find: the manual flow's edges went unnamed after tap one).
    if (_calibrationError != null && _calibrationPoints.isEmpty) {
      return _calibrationError!;
    }
    final next = _calibrationPoints.length;
    if (widget.face.spotCount > 1) {
      // The taps span the sheet, so the prompt names the spot each
      // edge belongs to.
      final points = widget.face.sheetCalibrationPointsCm;
      return l10n.sheetCalibrationPrompt(
        _labels(l10n)[next],
        _sheetSpotName(l10n, points[next].spot),
        next + 1,
        points.length,
      );
    }
    return l10n.calibrationPrompt(
      _labels(l10n)[next],
      next + 1,
      _facePoints.length,
    );
  }

  /// The localized positional name of a spot, for the manual sheet
  /// calibration prompts.
  String _sheetSpotName(AppLocalizations l10n, int spot) =>
      switch ((widget.face.spotArrangement, spot)) {
        (SpotArrangement.triangular, 0) => l10n.sheetSpotTop,
        (SpotArrangement.triangular, 1) => l10n.sheetSpotBottomLeft,
        (SpotArrangement.triangular, 2) => l10n.sheetSpotBottomRight,
        (_, 0) => l10n.sheetSpotTop,
        (_, 1) => l10n.sheetSpotMiddle,
        (_, _) => l10n.sheetSpotBottom,
      };
}

/// The `BoxFit.contain` mapping between photo pixels and widget
/// coordinates: the photo scales by the smaller axis ratio and
/// centers. Taps convert through [toPixel] (making the calibration
/// layout-independent); drawing maps back through [toWidget].
class _PhotoDisplayTransform {
  factory _PhotoDisplayTransform({
    required Size photoSize,
    required Size widgetSize,
  }) {
    final scale = math.min(
      widgetSize.width / photoSize.width,
      widgetSize.height / photoSize.height,
    );
    return _PhotoDisplayTransform._(
      scale: scale,
      offset: Offset(
        (widgetSize.width - photoSize.width * scale) / 2,
        (widgetSize.height - photoSize.height * scale) / 2,
      ),
    );
  }

  const _PhotoDisplayTransform._({required this.scale, required this.offset});

  /// Photo pixels per widget (logical) pixel.
  final double scale;

  /// Top-left of the contained photo, in widget coordinates.
  final Offset offset;

  /// Photo pixel → widget coordinate.
  Offset toWidget(Offset pixel) => pixel * scale + offset;

  /// Widget coordinate → photo pixel.
  Offset toPixel(Offset position) => (position - offset) / scale;
}

/// #107's visual pointer: a miniature of the sheet's printed
/// arrangement beside the calibration prompt — the next tap a
/// bright dot on the rim it belongs to, the taps already made dim
/// dots. A picture per scenario (a column for vertical sheets, a
/// triangle for triangular ones) instead of words the user must
/// map onto an angled or rotated photo; the prompt's text stays
/// beside it for screen readers and the word-preferring.
class _SheetTapDiagram extends StatelessWidget {
  const _SheetTapDiagram({required this.face, required this.next});

  final TargetFace face;

  /// The tap the prompt is asking for, 0-based.
  final int next;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SizedBox(
      key: const ValueKey('sheet-tap-diagram'),
      width: 56,
      height: 72,
      child: CustomPaint(
        painter: _SheetTapDiagramPainter(
          face: face,
          next: next,
          outline: theme.colorScheme.onSurfaceVariant,
          nextColor: theme.colorScheme.primary,
          doneColor: theme.colorScheme.outline,
        ),
      ),
    );
  }
}

class _SheetTapDiagramPainter extends CustomPainter {
  const _SheetTapDiagramPainter({
    required this.face,
    required this.next,
    required this.outline,
    required this.nextColor,
    required this.doneColor,
  });

  final TargetFace face;
  final int next;
  final Color outline;
  final Color nextColor;
  final Color doneColor;

  @override
  void paint(Canvas canvas, Size size) {
    // Sheet centimeters → the diagram's box: the spots' extent
    // plus a rim's margin, fitted and centered.
    final centers = face.sheetSpotCentersCm;
    final r = face.radiusCm;
    final points = face.sheetCalibrationPointsCm;
    var minX = -r, maxX = r, minY = -r, maxY = r;
    for (final (x, y) in centers) {
      minX = math.min(minX, x - r);
      maxX = math.max(maxX, x + r);
      minY = math.min(minY, y - r);
      maxY = math.max(maxY, y + r);
    }
    final scale = math.min(
      size.width / (maxX - minX),
      size.height / (maxY - minY),
    );
    final midX = (minX + maxX) / 2;
    final midY = (minY + maxY) / 2;
    Offset map(double x, double y) => Offset(
      size.width / 2 + (x - midX) * scale,
      size.height / 2 + (y - midY) * scale,
    );

    final spotPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2
      ..color = outline;
    for (final (x, y) in centers) {
      canvas.drawCircle(map(x, y), r * scale, spotPaint);
    }
    // The taps: the one being asked for bright and bold, the ones
    // already made small and dim — the mapping between diagram and
    // photo builds as the user taps.
    for (var i = 0; i < points.length; i++) {
      final point = points[i];
      final paint = Paint()..color = i == next ? nextColor : doneColor;
      canvas.drawCircle(map(point.x, point.y), i == next ? 4.0 : 2.5, paint);
    }
  }

  @override
  bool shouldRepaint(_SheetTapDiagramPainter oldDelegate) =>
      oldDelegate.next != next || oldDelegate.face != face;
}

/// #63's ambiguity question: one numbered circle per candidate
/// target — one tap answers, the answer aims the calibration
/// chain at that target.
class _SelectionPickChip extends StatelessWidget {
  const _SelectionPickChip({required this.number, required this.onTap});

  final int number;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Semantics(
      // #112: its own node — a container, or the label merges into
      // the photo surface's ancestor node.
      container: true,
      button: true,
      // The number is the visible text; the label names the action
      // the tap performs.
      label: AppLocalizations.of(context)!.selectTargetSemantics(number),
      child: SizedBox(
        width: 40,
        height: 40,
        child: Material(
          color: theme.colorScheme.primary,
          shape: const CircleBorder(),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: Center(
              // #112: the number is the visible affordance; the
              // node's label already carries it — excluded so the
              // announcement isn't "Select target 1, 1".
              child: ExcludeSemantics(
                child: Text(
                  '$number',
                  style: TextStyle(
                    color: theme.colorScheme.onPrimary,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// How far, beyond the snap radius, a dismiss chip's centre sits from
/// its proposal on each axis. The painter draws the leader line to it.
const double _dismissChipGap = 14;

/// The ✕ chip on a pending proposal (#61): dismissal's new home —
/// the lens took the long-press. A small circle at the proposal's
/// top-right, outside the snap radius so confirming taps and chip
/// taps cannot collide.
class _DismissChip extends StatelessWidget {
  const _DismissChip({required this.onDismiss, required this.semanticsLabel});

  final VoidCallback onDismiss;
  final String semanticsLabel;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Semantics(
      // #112: its own node — a container, or the label merges into
      // the photo surface's ancestor node.
      container: true,
      label: semanticsLabel,
      button: true,
      child: SizedBox(
        width: 24,
        height: 24,
        child: Material(
          color: theme.colorScheme.surfaceContainerHighest,
          shape: const CircleBorder(),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onDismiss,
            child: Icon(
              Symbols.close_rounded,
              size: 16,
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ),
      ),
    );
  }
}

/// One stroke of a calibration ring: the warped circle's path and
/// the paint that draws it. The halo and the core share a path.
class _RingStroke {
  const _RingStroke(this.path, this.paint);

  final Path path;
  final Paint paint;
}

class _PhotoOverlayPainter extends CustomPainter {
  _PhotoOverlayPainter({
    required this.calibrationPoints,
    required this.display,
    required this.spotHomographies,
    required this.face,
    required this.currentArrows,
    required this.knownHoles,
    required this.pending,
    required this.promotable,
    required this.proposalColor,
    required this.chipClear,
    this.markerDiameterMm = defaultImpactMarkerDiameterMm,
  });

  /// Calibration taps, in photo-pixel space.
  final List<Offset> calibrationPoints;
  final _PhotoDisplayTransform? display;

  /// Photo-pixel space → face space, one per spot.
  final List<Homography>? spotHomographies;
  final TargetFace face;
  final List<ScoredArrow> currentArrows;
  final List<ArrowHole> knownHoles;

  /// Recognition proposals to draw: unmatched (outlined, bright) and
  /// known-hole matches (dimmed, promotable).
  final List<ArrowCandidate> pending;
  final List<ArrowCandidate> promotable;
  final Color proposalColor;

  /// Offset of a proposal's dismiss chip centre from the proposal, on
  /// each axis (right and up) — the leader line runs to it.
  final double chipClear;

  /// Equivalent arrow-shaft diameter. The painter measures the
  /// local photo-to-widget scale at each marker, so the same
  /// physical arrow stays the same size across the face even under
  /// perspective.
  final double markerDiameterMm;

  // -- Per-painter caches -------------------------------------------------
  // The lens reuses one painter instance across a drag (the
  // surface's content widget is built once, and the focal notifier
  // rebuilds only the lens), so the ring geometry — 72 homography-
  // mapped segments per zone per spot, plus the inverse transforms —
  // is built once and replayed, not rebuilt every frame. Same
  // pixels, less UI-isolate work on low-end devices.
  List<_RingStroke>? _rings;
  List<Homography>? _toPhoto;

  List<Homography> get _toPhotoCache =>
      _toPhoto ??= [for (final h in spotHomographies!) h.inverse];

  Paint? _haloRim;
  Paint? _haloZone;
  Paint? _coreRim;
  Paint? _coreZone;

  Paint _halo({required bool rim}) {
    if (rim) {
      return _haloRim ??= Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.5
        ..color = const Color(0x99000000);
    }
    return _haloZone ??= Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5
      ..color = const Color(0x99000000);
  }

  Paint _core({required bool rim}) {
    if (rim) {
      return _coreRim ??= Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0
        ..color = const Color(0xFFFFFFFF);
    }
    return _coreZone ??= Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0
      ..color = const Color(0xE6FFFFFF);
  }

  Paint? _proposalPaint;
  Paint? _proposalHaloPaint;
  Paint? _crossPaint;

  @override
  void paint(Canvas canvas, Size size) {
    final spotHomographies = this.spotHomographies;
    final display = this.display;
    if (spotHomographies == null || display == null) {
      _paintCalibrationCrosses(canvas, display);
      return;
    }

    // Every spot's rings, warped through that spot's calibration,
    // as feedback that it is correct — on a multi-spot face the
    // whole printed layout lights up. #104: each ring is a dual
    // stroke — a dark halo beneath a bright core — so it reads on
    // any zone color (the old 60%-alpha white hairline vanished
    // over the white outer zone and sheet paper, exactly where
    // the rim runs). The hierarchy is weight: the rim is the
    // calibration's ground truth and carries the heaviest stroke;
    // inner zone boundaries stay light.
    final toPhoto = _toPhotoCache;
    final rings = _rings ??= _buildRings(toPhoto, display);
    for (final ring in rings) {
      canvas.drawPath(ring.path, ring.paint);
    }

    for (final hole in knownHoles) {
      _paintMarker(
        canvas,
        toPhoto[hole.spot],
        display,
        hole.x,
        hole.y,
        dimmed: true,
      );
    }
    for (final candidate in promotable) {
      _paintMarker(
        canvas,
        toPhoto[candidate.spot],
        display,
        candidate.x,
        candidate.y,
        dimmed: true,
      );
    }
    for (final arrow in currentArrows) {
      if (arrow.hasPosition) {
        _paintMarker(
          canvas,
          toPhoto[arrow.spot],
          display,
          arrow.x!,
          arrow.y!,
          dimmed: false,
        );
      }
    }
    for (final candidate in pending) {
      _paintProposal(canvas, toPhoto[candidate.spot], display, candidate, size);
    }
  }

  /// The rings' geometry and paints, built once per painter. The
  /// path is shared by the halo and the core — same curve, two
  /// strokes.
  List<_RingStroke> _buildRings(
    List<Homography> toPhoto,
    _PhotoDisplayTransform display,
  ) {
    final rings = <_RingStroke>[];
    void addRing(Homography toPhoto, double radius, {required bool rim}) {
      final path = _warpedCirclePath(toPhoto, display, radius);
      rings
        ..add(_RingStroke(path, _halo(rim: rim)))
        ..add(_RingStroke(path, _core(rim: rim)));
    }

    for (var spot = 0; spot < toPhoto.length; spot++) {
      for (var zone = 1; zone <= face.zoneCount; zone++) {
        addRing(
          toPhoto[spot],
          face.zoneOuterRadiusFraction(zone - 1),
          rim: zone == face.zoneCount,
        );
      }
      if (face.hasXRing) {
        addRing(toPhoto[spot], face.xRingRadiusCm / face.radiusCm, rim: false);
      }
    }
    return rings;
  }

  Path _warpedCirclePath(
    Homography toPhoto,
    _PhotoDisplayTransform display,
    double radius,
  ) {
    const segments = 72;
    (double, double) map(double fx, double fy) {
      final (px, py) = toPhoto.apply(fx, fy);
      final widget = display.toWidget(Offset(px, py));
      return (widget.dx, widget.dy);
    }

    final start = map(0, -radius);
    final path = Path()..moveTo(start.$1, start.$2);
    for (var i = 1; i <= segments; i++) {
      final angle = 2 * math.pi * i / segments;
      final mapped = map(radius * math.sin(angle), -radius * math.cos(angle));
      path.lineTo(mapped.$1, mapped.$2);
    }
    return path;
  }

  void _paintCalibrationCrosses(
    Canvas canvas,
    _PhotoDisplayTransform? display,
  ) {
    final paint = _crossPaint ??= Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..color = const Color(0xEEFFFFFF);
    for (final point in calibrationPoints) {
      // Crosses are stored in photo pixels; without a display
      // transform (undecodable photo) there is nothing to draw.
      final widgetPoint = display?.toWidget(point);
      if (widgetPoint == null) continue;
      canvas.drawLine(
        widgetPoint - const Offset(8, 0),
        widgetPoint + const Offset(8, 0),
        paint,
      );
      canvas.drawLine(
        widgetPoint - const Offset(0, 8),
        widgetPoint + const Offset(0, 8),
        paint,
      );
    }
  }

  void _paintMarker(
    Canvas canvas,
    Homography toPhoto,
    _PhotoDisplayTransform display,
    double x,
    double y, {
    required bool dimmed,
  }) {
    final (px, py) = toPhoto.apply(x, y);
    final center = display.toWidget(Offset(px, py));
    final normalized = impactMarkerNormalizedRadius(
      face,
      diameterMm: markerDiameterMm,
    );
    final (edgeX, edgeY) = toPhoto.apply(x + normalized, y);
    final edge = display.toWidget(Offset(edgeX, edgeY));
    final radius = math.max((edge - center).distance, minImpactMarkerRadiusPx);
    paintImpactMarker(canvas, center, radius, dimmed: dimmed);
  }

  /// A pending proposal: an outlined circle the size of a hole, in
  /// the theme's highlight color over a dark halo so it reads on any
  /// zone color, joined by a leader line to its dismiss chip so the
  /// chip is attributable to its proposal when many sit close together.
  void _paintProposal(
    Canvas canvas,
    Homography toPhoto,
    _PhotoDisplayTransform display,
    ArrowCandidate candidate,
    Size size,
  ) {
    const radius = 9.0;
    const chipRadius = 12.0;
    final (px, py) = toPhoto.apply(candidate.x, candidate.y);
    final center = display.toWidget(Offset(px, py));
    final halo = _proposalHaloPaint ??= Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4
      ..color = const Color(0x99000000);
    final core = _proposalPaint ??= Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..color = proposalColor;
    // The chip sits on the up-right diagonal; the line spans the gap
    // between the ring and the chip's edge. The chip's Positioned box
    // is clamped to the content bounds, so clamp the leader's target
    // the same way instead of pointing where the chip would have been.
    const direction = Offset(math.sqrt1_2, -math.sqrt1_2);
    final chipDistance = chipClear * math.sqrt2;
    final unclamped = center + direction * chipDistance;
    final chipCenter = Offset(
      unclamped.dx.clamp(
        chipRadius,
        math.max(chipRadius, size.width - chipRadius),
      ),
      unclamped.dy.clamp(
        chipRadius,
        math.max(chipRadius, size.height - chipRadius),
      ),
    );
    final toChip = chipCenter - center;
    final distance = toChip.distance;
    if (distance > radius + chipRadius) {
      final unit = toChip / distance;
      canvas.drawLine(
        center + unit * radius,
        chipCenter - unit * chipRadius,
        core,
      );
    }
    canvas.drawCircle(center, radius, halo);
    canvas.drawCircle(center, radius, core);
  }

  @override
  bool shouldRepaint(_PhotoOverlayPainter oldDelegate) =>
      oldDelegate.calibrationPoints.length != calibrationPoints.length ||
      oldDelegate.display != display ||
      oldDelegate.spotHomographies != spotHomographies ||
      oldDelegate.currentArrows != currentArrows ||
      oldDelegate.knownHoles != knownHoles ||
      oldDelegate.pending != pending ||
      oldDelegate.promotable != promotable ||
      oldDelegate.chipClear != chipClear ||
      oldDelegate.markerDiameterMm != markerDiameterMm;
}
