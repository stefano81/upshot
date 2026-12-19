import 'dart:async';
import 'dart:isolate';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:image/image.dart' as img;
import 'package:material_ui/material_ui.dart';

import '../domain/holes.dart';
import '../domain/scoring.dart';
import '../domain/session.dart';
import '../domain/target_face.dart';
import '../l10n/app_localizations.dart';
import '../photos/homography.dart';
import '../photos/rectify.dart';
import '../photos/run_record.dart';
import '../recognition/engine.dart';
import '../recognition/open_cv_engine.dart';
import '../recognition/auto_calibration.dart';
import 'settings_controller.dart';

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
/// Limitation (v1): on multi-spot faces the calibration covers the
/// spot you calibrate on (arrows are recorded with spot 0).

/// Where recognition work runs. The pipeline — JPEG decode, the
/// rectification warp, detection — is seconds of pure CPU on a real
/// photo; running it on the UI isolate would freeze input past
/// Android's ANR timeout and never paint the progress chips. The
/// default runs it in a background isolate; widget tests inject an
/// inline runner because fake-async cannot host real isolates.
typedef RecognitionRunner = Future<T> Function<T>(FutureOr<T> Function() work);

Future<T> _runInIsolate<T>(FutureOr<T> Function() work) => Isolate.run(work);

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
    required this.calibrationMode,
    this.developerMode = false,
    this.recordRuns = false,
    this.runWork = _runInIsolate,
    required this.onArrow,
    this.onRunSnapshot,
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
  /// arrow-count gap banner.
  final int remainingArrows;

  /// The recognition engine (injected; the settings panel selects
  /// the provider).
  final ArrowRecognitionEngine engine;

  /// How the calibration is obtained: automatic ring estimation
  /// first (falling back to manual taps when it fails), or manual
  /// four-point taps only.
  final CalibrationMode calibrationMode;

  /// Whether failures explain themselves: the technical reason joins
  /// the status text, and stack traces reach the console. Wired from
  /// the persisted developer mode; tests pin it explicitly.
  final bool developerMode;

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

  /// Photo-pixel space → face space.
  Homography? _homography;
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

  /// The BoxFit.contain mapping for the current layout, assigned
  /// during build — the painter draws through it, taps convert back.
  _PhotoDisplayTransform? _display;

  @override
  void initState() {
    super.initState();
    _photoInfo = _decodeInfo(widget.photoBytes);
    if (widget.calibrationMode == CalibrationMode.automatic) {
      // Post-frame: the run reports its failures through
      // localizations, which cannot be resolved from initState.
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => unawaited(_autoCalibrate()),
      );
    }
  }

  /// Automatic calibration: estimate the homography from the face's
  /// rings. Falls back to the manual four-point flow (with the
  /// reason shown where the calibration prompt lives) when the
  /// estimator is unavailable or unconvinced.
  Future<void> _autoCalibrate() async {
    final l10n = AppLocalizations.of(context)!;
    if (_homography != null || !OpenCvEngine.isAvailable) {
      _noteAutoFailure(l10n.autoCalibrationUnavailable);
      return;
    }
    setState(() {
      _autoCalibrating = true;
      _autoAttempted = true;
    });
    try {
      final bytes = widget.photoBytes;
      final result = await widget.runWork(() {
        final photo = img.decodeImage(bytes);
        return photo == null
            ? null
            : const AutoCalibration().estimate(photo, widget.face);
      });
      if (!mounted) return;
      setState(() => _autoCalibrating = false);
      final homography = result?.homography;
      if (result == null || homography == null) {
        final reason = result?.failureReason;
        _noteAutoFailure(
          widget.developerMode && reason != null
              ? l10n.autoCalibrationFailedReason(reason.toString())
              : l10n.autoCalibrationFailed,
        );
        return;
      }
      setState(() {
        _homography = homography;
        _calibrationFromAuto = true;
        _autoEstimator = result.stage.name;
        _autoFailed = false;
        _autoFailureReason = null;
      });
      unawaited(_startRecognition());
    } on Object catch (error, stack) {
      if (widget.developerMode) {
        debugPrint('automatic calibration failed: $error\n$stack');
      }
      if (!mounted) return;
      setState(() => _autoCalibrating = false);
      _noteAutoFailure(
        widget.developerMode
            ? l10n.autoCalibrationFailedReason(error.toString())
            : l10n.autoCalibrationFailed,
      );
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

  @override
  void didUpdateWidget(PhotoScoringView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.photoBytes != widget.photoBytes) {
      // A new photo invalidates the calibration. (The scoring screen
      // keys this view by content hash, so this is belt-and-braces.)
      setState(() {
        _photoInfo = _decodeInfo(widget.photoBytes);
        _calibrationPoints.clear();
        _homography = null;
        _calibrationError = null;
        _resetRecognition();
      });
    }
    // Settings load asynchronously, so the view can mount with the
    // loading defaults (any engine, manual calibration) before the
    // saved selection arrives — react when it does.
    if (oldWidget.engine != widget.engine && _homography != null) {
      // Proposals from the previous engine must not linger: they
      // would misattribute arrows to the wrong provider.
      unawaited(_startRecognition());
    }
    if (oldWidget.calibrationMode != widget.calibrationMode &&
        widget.calibrationMode == CalibrationMode.automatic &&
        _homography == null) {
      unawaited(_autoCalibrate());
    }
    // The end completed around the current run: its leftover
    // proposals are implicit acceptances now.
    if (oldWidget.remainingArrows > 0 && widget.remainingArrows == 0) {
      _finalizeRun(endCompleted: true);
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
    super.dispose();
  }

  // -- Run recording (M0 corpus capture) ---------------------------------

  /// The calibration as the current run sees it: the transform, how
  /// it was obtained, and what happened along the way.
  RunCalibration? get _calibrationSnapshot {
    final homography = _homography;
    if (homography == null) return null;
    return RunCalibration(
      mode: _calibrationFromAuto
          ? RunCalibrationMode.automatic
          : RunCalibrationMode.manual,
      taps: [for (final tap in _calibrationPoints) (tap.dx, tap.dy)],
      homography: homography.matrix,
      autoAttempted: _autoAttempted,
      autoFailed: _autoFailed,
      failureReason: _autoFailureReason,
      redone: _recalibrated,
      estimator: _calibrationFromAuto ? _autoEstimator : null,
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
      ),
    );
  }

  bool get _calibrating => _homography == null;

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
    _runFinalized = true;
  }

  // -- Recognition ---------------------------------------------------------

  /// Runs the engine on the rectified photo and matches its
  /// candidates against the known holes (the current end's confirmed
  /// arrows included, so re-runs subtract them).
  Future<void> _startRecognition() async {
    final homography = _homography;
    if (homography == null || _recognizing) return;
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
      _runFinalized = false;
    });
    try {
      final bytes = widget.photoBytes;
      final face = widget.face;
      final engine = widget.engine;
      final candidates = await widget.runWork(() async {
        final photo = img.decodeImage(bytes);
        if (photo == null) throw ArgumentError('undecodable photo');
        final rectified = rectifyToFace(
          photo,
          homography,
          resolution: recognitionResolution(face),
        );
        return engine.detectArrows(
          RecognitionImage(image: rectified, face: face),
        );
      });
      if (!mounted) return;
      setState(() {
        _matches = matchAgainstKnownHoles(
          candidates: candidates,
          knownHoles: widget.knownHolesForRecognition,
          face: widget.face,
        );
        _recognizing = false;
        _recognitionSucceeded = true;
      });
    } on Object catch (error, stack) {
      // The photo flow must survive engine failures: fall back to
      // plain tap-to-score — but say why it did, at least to the
      // console (always) and the status chip (verbose).
      if (widget.developerMode) {
        debugPrint('recognition failed: $error\n$stack');
      }
      if (!mounted) return;
      setState(() {
        _recognizing = false;
        _recognitionFailed = true;
        _recognitionError = error;
      });
    }
  }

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
          _homography = Homography.fromPointPairs([
            for (var i = 0; i < _facePoints.length; i++)
              HomographyPointPair(
                photoX: _calibrationPoints[i].dx,
                photoY: _calibrationPoints[i].dy,
                faceX: _facePoints[i].$1,
                faceY: _facePoints[i].$2,
              ),
          ]);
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
    if (_homography != null) {
      unawaited(_startRecognition());
    }
  }

  void _handleScoringTap(Offset position) {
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
    if (target != null) {
      _confirm(
        target,
        promote ? ArrowSource.corrected : ArrowSource.recognized,
      );
      return;
    }

    // A tap away from every proposal positions an arrow by hand.
    final display = _display!;
    final pixel = display.toPixel(position);
    final (u, v) = _homography!.apply(pixel.dx, pixel.dy);
    final score = scoreArrow(widget.face, u, v);
    _emitArrow(
      score.value,
      score.isX,
      0,
      u,
      v,
      // Once recognition has run, hand-positioned arrows are its
      // misses — that is what `corrected` measures.
      _recognitionSucceeded ? ArrowSource.corrected : ArrowSource.manual,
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
    if (widget.remainingArrows <= 1) {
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

  void _handleLongPress(Offset position) {
    // Dismiss the nearest pending proposal — false positives should
    // not nag until the end fills.
    final snapRadius = _snapRadiusView;
    var best = snapRadius;
    ArrowCandidate? target;
    for (final candidate in _pending) {
      final distance = (position - _candidateView(candidate)).distance;
      if (distance < best) {
        best = distance;
        target = candidate;
      }
    }
    if (target == null) return;
    final dismissed = target;
    setState(() => _dismissed.add(dismissed));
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

  /// A face-space point in view coordinates.
  Offset _toView(double x, double y) {
    final (px, py) = _homography!.inverse.apply(x, y);
    return _display!.toWidget(Offset(px, py));
  }

  Offset _candidateView(ArrowCandidate candidate) =>
      _toView(candidate.x, candidate.y);

  /// One hole radius in view pixels — the snap radius: how close a
  /// tap must be to a proposal to confirm it.
  double get _snapRadiusView =>
      (_toView(0, 0) - _toView(holeTolerance(widget.face), 0)).distance;

  // -- Build ---------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return GestureDetector(
      key: const ValueKey('photo-scoring-view'),
      behavior: HitTestBehavior.opaque,
      onTapUp: (details) => _handleTap(details.localPosition),
      onLongPressEnd: (details) => _handleLongPress(details.localPosition),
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
          return Stack(
            fit: StackFit.expand,
            children: [
              Image.memory(
                widget.photoBytes,
                fit: BoxFit.contain,
                gaplessPlayback: true,
              ),
              CustomPaint(
                painter: _PhotoOverlayPainter(
                  calibrationPoints: List.of(_calibrationPoints),
                  display: _display,
                  homography: _homography,
                  face: widget.face,
                  currentArrows: widget.currentArrows,
                  knownHoles: widget.knownHoles,
                  pending: _pending,
                  promotable: _promotable,
                  proposalColor: theme.colorScheme.primary,
                ),
              ),
              if (_calibrating)
                Align(
                  alignment: Alignment.topCenter,
                  child: Padding(
                    padding: const EdgeInsets.all(8),
                    child: _statusChip(theme, _calibrationPrompt),
                  ),
                )
              else ...[
                Align(
                  alignment: Alignment.topRight,
                  child: Padding(
                    padding: const EdgeInsets.all(8),
                    child: TextButton(
                      key: const ValueKey('recalibrate'),
                      // Recalibrate always means the manual flow:
                      // pressing it after an automatic calibration
                      // means the user disagrees with that result.
                      onPressed: () => setState(() {
                        // A redo of an accepted calibration — one of
                        // the signals the run record cares about.
                        _recalibrated = _homography != null;
                        _calibrationPoints.clear();
                        _homography = null;
                        _calibrationError = null;
                        _resetRecognition();
                      }),
                      child: Text(AppLocalizations.of(context)!.recalibrate),
                    ),
                  ),
                ),
                if (_statusText != null)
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

  /// The recognition status line: progress, failure (with its reason
  /// when verbose), or the arrow-count gap.
  String? get _statusText {
    final l10n = AppLocalizations.of(context)!;
    if (_recognizing) return l10n.recognizing;
    if (_recognitionFailed) {
      final error = _recognitionError;
      if (widget.developerMode && error != null) {
        return l10n.recognitionFailedDetail(error.toString());
      }
      return l10n.recognitionFailed;
    }
    final missing = widget.remainingArrows - _pending.length;
    if (missing <= 0) return null;
    return l10n.arrowsMissing(missing);
  }

  String get _calibrationPrompt {
    final l10n = AppLocalizations.of(context)!;
    if (_autoCalibrating) return l10n.calibrating;
    if (_calibrationError != null) return _calibrationError!;
    final next = _calibrationPoints.length;
    return l10n.calibrationPrompt(
      _labels(l10n)[next],
      next + 1,
      _facePoints.length,
    );
  }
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

class _PhotoOverlayPainter extends CustomPainter {
  const _PhotoOverlayPainter({
    required this.calibrationPoints,
    required this.display,
    required this.homography,
    required this.face,
    required this.currentArrows,
    required this.knownHoles,
    required this.pending,
    required this.promotable,
    required this.proposalColor,
  });

  /// Calibration taps, in photo-pixel space.
  final List<Offset> calibrationPoints;
  final _PhotoDisplayTransform? display;

  /// Photo-pixel space → face space.
  final Homography? homography;
  final TargetFace face;
  final List<ScoredArrow> currentArrows;
  final List<ArrowHole> knownHoles;

  /// Recognition proposals to draw: unmatched (outlined, bright) and
  /// known-hole matches (dimmed, promotable).
  final List<ArrowCandidate> pending;
  final List<ArrowCandidate> promotable;
  final Color proposalColor;

  @override
  void paint(Canvas canvas, Size size) {
    final homography = this.homography;
    final display = this.display;
    if (homography == null || display == null) {
      _paintCalibrationCrosses(canvas, display);
      return;
    }

    // The face's rings, warped through the calibration, as feedback
    // that it is correct.
    final toPhoto = homography.inverse;
    final ringPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = const Color(0x99FFFFFF);
    for (var zone = 1; zone <= face.zoneCount; zone++) {
      _paintWarpedCircle(
        canvas,
        toPhoto,
        display,
        zone / face.zoneCount,
        ringPaint,
      );
    }
    if (face.hasXRing) {
      _paintWarpedCircle(
        canvas,
        toPhoto,
        display,
        0.5 / face.zoneCount,
        ringPaint,
      );
    }

    for (final hole in knownHoles) {
      _paintMarker(canvas, toPhoto, display, hole.x, hole.y, dimmed: true);
    }
    for (final candidate in promotable) {
      _paintMarker(
        canvas,
        toPhoto,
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
          toPhoto,
          display,
          arrow.x!,
          arrow.y!,
          dimmed: false,
        );
      }
    }
    for (final candidate in pending) {
      _paintProposal(canvas, toPhoto, display, candidate);
    }
  }

  void _paintWarpedCircle(
    Canvas canvas,
    Homography toPhoto,
    _PhotoDisplayTransform display,
    double radius,
    Paint paint,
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
    canvas.drawPath(path, paint);
  }

  void _paintCalibrationCrosses(
    Canvas canvas,
    _PhotoDisplayTransform? display,
  ) {
    final paint = Paint()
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
    canvas.drawCircle(
      center,
      5,
      Paint()
        ..color = dimmed ? const Color(0x55212121) : const Color(0xEEFAFAFA),
    );
    canvas.drawCircle(
      center,
      5,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5
        ..color = dimmed ? const Color(0x55212121) : const Color(0xEE212121),
    );
  }

  /// A pending proposal: an outlined circle the size of a hole, in
  /// the theme's highlight color.
  void _paintProposal(
    Canvas canvas,
    Homography toPhoto,
    _PhotoDisplayTransform display,
    ArrowCandidate candidate,
  ) {
    final (px, py) = toPhoto.apply(candidate.x, candidate.y);
    final center = display.toWidget(Offset(px, py));
    canvas.drawCircle(
      center,
      9,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = proposalColor,
    );
  }

  @override
  bool shouldRepaint(_PhotoOverlayPainter oldDelegate) =>
      oldDelegate.calibrationPoints.length != calibrationPoints.length ||
      oldDelegate.display != display ||
      oldDelegate.homography != homography ||
      oldDelegate.currentArrows != currentArrows ||
      oldDelegate.knownHoles != knownHoles ||
      oldDelegate.pending != pending ||
      oldDelegate.promotable != promotable;
}
