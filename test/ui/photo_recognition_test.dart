import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/semantics.dart' show SemanticsAction;
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:material_ui/material_ui.dart';
import 'package:upshot/domain/holes.dart';
import 'package:upshot/domain/rounds.dart';
import 'package:upshot/domain/session.dart';
import 'package:upshot/domain/target_face.dart';
import 'package:upshot/l10n/delegates.dart';
import 'package:upshot/photos/run_record.dart';
import 'package:upshot/recognition/auto_calibration.dart';
import 'package:upshot/recognition/engine.dart';
import 'package:upshot/recognition/isolate_work.dart';
import 'package:upshot/recognition/sheet_calibration.dart';
import 'package:upshot/ui/magnifier_lens.dart';
import 'package:upshot/ui/photo_scoring_view.dart';

import '../recognition/synthetic_face.dart';

/// Widget tests run under fake-async, which cannot host the real
/// isolates the app runs recognition in.
Future<T> _runInline<T>(FutureOr<T> Function() work) => Future.sync(work);

/// A real painted-face photo with boss margin (the rim must be
/// inside the frame for automatic calibration).
Uint8List _paintedFacePhoto() {
  final face = paintFace(face40Single, resolution: 400);
  final padded = img.Image(
    width: face.width + 80,
    height: face.height + 80,
    numChannels: 3,
  );
  img.fillRect(
    padded,
    x1: 0,
    y1: 0,
    x2: padded.width - 1,
    y2: padded.height - 1,
    color: img.ColorRgb8(112, 102, 92),
  );
  img.compositeImage(padded, face, dstX: 40, dstY: 40);
  return Uint8List.fromList(img.encodeJpg(padded));
}

/// A painted 5-zone 3-spot spot at the manual-tap rim geometry —
/// what the flow sees when the wrong face type is selected (#62's
/// mismatch case: the spot's gold-to-0.4 layout cannot match a
/// 10-zone table).
Uint8List _paintedSpotPhoto() => paintedFacePhotoBytes(face40Triple);

/// Two same-type faces, symmetric and equal — the same-type
/// multiplicity that makes the selection ambiguous and fires the
/// one-tap question.
Uint8List _twoFacesPhoto() {
  final canvas = img.Image(width: 1000, height: 500, numChannels: 3);
  img.fillRect(
    canvas,
    x1: 0,
    y1: 0,
    x2: 999,
    y2: 499,
    color: img.ColorRgb8(112, 102, 92),
  );
  for (final center in const [(300.0, 250.0), (700.0, 250.0)]) {
    final face = paintFace(metricFace122, resolution: 200);
    img.compositeImage(
      canvas,
      face,
      dstX: (center.$1 - face.width / 2).round(),
      dstY: (center.$2 - face.height / 2).round(),
    );
  }
  return Uint8List.fromList(img.encodeJpg(canvas, quality: 92));
}

/// A featureless mid-gray photo: no rings for the automatic chain,
/// and nothing classifiable for the layout check — can't-verify,
/// proceed. (Black would not do: it classifies as the black zone,
// and the check would reject the "face".)
Uint8List _grayPhoto() {
  final photo = img.Image(width: 400, height: 400, numChannels: 3);
  img.fillRect(
    photo,
    x1: 0,
    y1: 0,
    x2: 399,
    y2: 399,
    color: img.ColorRgb8(128, 128, 128),
  );
  return Uint8List.fromList(img.encodeJpg(photo));
}

/// The recognition confirmation flow (docs/DESIGN.md, "Hole
/// subtraction"): proposals after calibration, snap-confirm as
/// recognized, promote known-hole matches, gap-fill taps as
/// corrected, dismissal, undo restoring proposals, engine failure
/// degrading to manual taps.
///
/// Geometry: the photo is a 400×400 JPEG in a 400×400 box (identity
/// display transform), calibrated with the face as a circle of
/// radius 100 around the widget center — so face (u, v) sits at view
/// (200 + 100u, 200 + 100v).

/// The mixed two-sheet frame (#102) as the view sees it: the
/// user's sheet near the frame center, the neighbor's smaller and
/// off to the side — the field failure the selection exists for.
Uint8List _twoSheetPhotoBytes() {
  const face = face40Triple;
  final canvas = img.Image(width: 1950, height: 1450, numChannels: 3);
  img.fillRect(
    canvas,
    x1: 0,
    y1: 0,
    x2: 1949,
    y2: 1449,
    color: img.ColorRgb8(112, 102, 92),
  );
  final user = paintSheet(face, cmToPx: 14);
  final neighbor = paintSheet(face, cmToPx: 12);
  img.compositeImage(canvas, user, dstX: 500, dstY: 120);
  img.compositeImage(canvas, neighbor, dstX: 1350, dstY: 250);
  return Uint8List.fromList(img.encodeJpg(canvas, quality: 92));
}

class _CapturedArrow {
  int value = -1;
  bool isX = false;
  int spot = -1;
  double x = 0;
  double y = 0;
  ArrowSource? source;
}

class _FakeEngine implements ArrowRecognitionEngine {
  _FakeEngine(this.candidates);

  final List<ArrowCandidate> candidates;

  @override
  RecognitionEngineId get id => RecognitionEngineId.dartCv;

  @override
  Future<List<ArrowCandidate>> detectArrows(RecognitionImage image) async =>
      candidates;
}

/// An engine that waits for a gate before answering — keeps
/// recognition in flight so the progress chip is observable.
class _GatedEngine implements ArrowRecognitionEngine {
  _GatedEngine(this.candidates);

  final List<ArrowCandidate> candidates;
  final gate = Completer<void>();

  @override
  RecognitionEngineId get id => RecognitionEngineId.dartCv;

  @override
  Future<List<ArrowCandidate>> detectArrows(RecognitionImage image) async {
    await gate.future;
    return candidates;
  }
}

class _ThrowingEngine implements ArrowRecognitionEngine {
  @override
  RecognitionEngineId get id => RecognitionEngineId.openCv;

  @override
  Future<List<ArrowCandidate>> detectArrows(RecognitionImage image) async {
    throw StateError('engine unavailable');
  }
}

/// The manual-flow tests' runner: automatic calibration FAILS (the
/// calibration work hands back a null result), exactly as a photo
/// that defeats the automatic path does in production — the manual
/// four-tap fallback is what those tests exercise. Recognition and
/// every other work still runs, inline.
Future<T> _runAutoFails<T>(FutureOr<T> Function() work) async {
  final result = await Future.sync(work);
  return switch (result) {
    ArbitratedCalibrationResult() ||
    AutoCalibrationResult() ||
    SheetEstimateResult() => null as T,
    _ => result,
  };
}

/// Keeps one PhotoScoringView mounted while the parent-side state
/// (arrows of the end, arrows remaining) changes — as the scoring
/// screen would.
class _FlowHarness extends StatefulWidget {
  const _FlowHarness({
    required this.engine,
    required this.onArrow,
    this.remainingArrows = 3,
    this.knownHolesForRecognition = const [],
    this.photoBytes,
    this.face,
    this.developerMode = false,
    this.recordRuns = false,
    this.onRunSnapshot,
    this.onScoreWithoutPhoto,
    this.runWork = _runAutoFails,
  });

  final ArrowRecognitionEngine engine;
  final void Function(int, bool, int, double, double, ArrowSource) onArrow;
  final int remainingArrows;
  final List<ArrowHole> knownHolesForRecognition;

  /// #103's fallback exit, recorded by the mismatch tests.
  final VoidCallback? onScoreWithoutPhoto;

  /// Defaults to a blank 400×400 photo; the automatic-calibration
  /// tests pass a painted face.
  final Uint8List? photoBytes;

  /// Defaults to the 122 cm single; the sheet-pointer tests pass
  /// the 3-spot arrangements (#107).
  final TargetFace? face;

  /// Whether failures explain themselves (developer mode).
  final bool developerMode;

  /// The M0 recording gate and sink, as the scoring screen wires
  /// them.
  final bool recordRuns;
  final void Function(RunSnapshot snapshot)? onRunSnapshot;

  /// How the harness runs recognition work. Defaults to the
  /// manual-flow runner (automatic calibration fails, taps take
  /// over); the automatic-flow tests pass the real inline runner.
  final RecognitionRunner runWork;

  @override
  State<_FlowHarness> createState() => _FlowHarnessState();
}

class _FlowHarnessState extends State<_FlowHarness> {
  // A painted face at the tap-circle rim — not a blank canvas: the
  // layout check (#62) runs before the engine now, and a blank
  // rectification is a legitimate mismatch.
  late final photoBytes =
      widget.photoBytes ?? paintedFacePhotoBytes(metricFace122);
  late final TargetFace face = widget.face ?? metricFace122;
  List<ScoredArrow> arrows = const [];
  late int remaining = widget.remainingArrows;
  late ArrowRecognitionEngine engine = widget.engine;

  /// The scoring screen's photo-scoring switch, mirrored: #103's
  /// fallback exit flips it and the painted face takes over.
  bool photoScoring = true;

  /// Swaps what the parent feeds the view — as the scoring screen
  /// would when the settings load or change.
  void update({
    ArrowRecognitionEngine? engine,
    List<ScoredArrow>? arrows,
    int? remaining,
  }) => setState(() {
    this.engine = engine ?? this.engine;
    this.arrows = arrows ?? this.arrows;
    this.remaining = remaining ?? this.remaining;
  });

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      localizationsDelegates: appLocalizationDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(
        body: Center(
          child: SizedBox(
            width: 400,
            height: 400,
            // The scoring screen's wiring for #103's fallback exit:
            // the callback disables photo scoring and the painted
            // face takes over — the harness mirrors the unmount.
            child: photoScoring
                ? PhotoScoringView(
                    photoBytes: photoBytes,
                    face: face,
                    currentArrows: arrows,
                    knownHoles: const [],
                    knownHolesForRecognition: widget.knownHolesForRecognition,
                    remainingArrows: remaining,
                    engine: engine,
                    developerMode: widget.developerMode,
                    recordRuns: widget.recordRuns,
                    onRunSnapshot: widget.onRunSnapshot,
                    onScoreWithoutPhoto: () {
                      setState(() => photoScoring = false);
                      widget.onScoreWithoutPhoto?.call();
                    },
                    runWork: widget.runWork,
                    onArrow: widget.onArrow,
                  )
                : const SizedBox(key: ValueKey('painted-face-fallback')),
          ),
        ),
      ),
    );
  }
}

/// The engine's fixed proposals: one new arrow at face (0.3, −0.2)
/// (radial 0.36 → a 7 on the 122 cm face) and one sitting on a known
/// hole at (−0.5, 0.5) (radial 0.71 → a 4).
final _newCandidate = const ArrowCandidate(spot: 0, x: 0.3, y: -0.2);
final _knownCandidate = const ArrowCandidate(spot: 0, x: -0.5, y: 0.5);
final _knownHole = const ArrowHole(spot: 0, x: -0.5, y: 0.5, value: 4);

_FlowHarness _harness(
  _CapturedArrow capture, {
  ArrowRecognitionEngine? engine,
  int remainingArrows = 3,
  List<ArrowHole> knownHolesForRecognition = const [],
  Uint8List? photoBytes,
  TargetFace? face,
  bool developerMode = false,
  bool recordRuns = false,
  void Function(RunSnapshot snapshot)? onRunSnapshot,
  VoidCallback? onScoreWithoutPhoto,
  RecognitionRunner runWork = _runAutoFails,
}) => _FlowHarness(
  engine: engine ?? _FakeEngine([_newCandidate, _knownCandidate]),
  remainingArrows: remainingArrows,
  knownHolesForRecognition: knownHolesForRecognition,
  photoBytes: photoBytes,
  face: face,
  developerMode: developerMode,
  recordRuns: recordRuns,
  onRunSnapshot: onRunSnapshot,
  onScoreWithoutPhoto: onScoreWithoutPhoto,
  runWork: runWork,
  onArrow: (value, isX, spot, x, y, source) {
    capture
      ..value = value
      ..isX = isX
      ..spot = spot
      ..x = x
      ..y = y
      ..source = source;
  },
);

Future<void> _calibrate(WidgetTester tester) async {
  final rect = tester.getRect(find.byKey(const ValueKey('photo-scoring-view')));
  await tester.tapAt(rect.center + const Offset(0, -100)); // top
  await tester.pump();
  await tester.tapAt(rect.center + const Offset(100, 0)); // right
  await tester.pump();
  await tester.tapAt(rect.center + const Offset(0, 100)); // bottom
  await tester.pump();
  await tester.tapAt(rect.center + const Offset(-100, 0)); // left
  await tester.pump();
  // The fourth tap starts recognition; let it settle.
  await tester.pumpAndSettle();
}

Rect _viewRect(WidgetTester tester) =>
    tester.getRect(find.byKey(const ValueKey('photo-scoring-view')));

/// Captures [debugPrint] output while [body] runs. The developer-mode
/// failure-path tests below exercise the view's console log on
/// purpose; capturing it keeps the expected "recognition failed: …"
/// line (stack trace included) out of the runner output, where it
/// reads like breakage. The `finally` restore is not optional: the
/// test binding asserts `debugPrint` is back to its own value after
/// every test.
Future<List<String>> _captureConsole(Future<void> Function() body) async {
  final previous = debugPrint;
  final lines = <String>[];
  debugPrint = (message, {wrapWidth}) => lines.add(message ?? '');
  try {
    await body();
  } finally {
    debugPrint = previous;
  }
  return lines;
}

/// Press-and-hold opens the lens (#61); the drag moves the
/// crosshair from [start] to [end]; the release places at it.
Future<void> _lensPlace(WidgetTester tester, Offset start, Offset end) async {
  final gesture = await tester.startGesture(start);
  // Past the long-press timeout: the lens opens with the crosshair
  // at the press position.
  await tester.pump(const Duration(milliseconds: 600));
  await gesture.moveBy(end - start);
  await tester.pump();
  await gesture.up();
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('proposals appear and the gap banner counts the missing', (
    tester,
  ) async {
    final capture = _CapturedArrow();
    await tester.pumpWidget(
      _harness(capture, knownHolesForRecognition: [_knownHole]),
    );
    await _calibrate(tester);

    // One pending proposal (the new arrow), one dimmed (the known
    // hole), three arrows to fill: two missing.
    expect(find.text('2 arrows missing — tap where they went'), findsOneWidget);
  });

  testWidgets('tapping a proposal confirms it as recognized', (tester) async {
    final capture = _CapturedArrow();
    await tester.pumpWidget(
      _harness(capture, knownHolesForRecognition: [_knownHole]),
    );
    await _calibrate(tester);

    // The new candidate sits at view (200 + 30, 200 − 20).
    await tester.tapAt(_viewRect(tester).topLeft + const Offset(230, 180));
    await tester.pumpAndSettle();

    expect(capture.value, 7);
    expect(capture.isX, isFalse);
    expect(capture.spot, 0);
    expect(capture.x, closeTo(0.3, 0.01));
    expect(capture.y, closeTo(-0.2, 0.01));
    expect(capture.source, ArrowSource.recognized);

    // The parent records the arrow and the end moves on: two arrows
    // left, no pending proposals.
    final state = tester.state<_FlowHarnessState>(find.byType(_FlowHarness));
    state.update(
      arrows: [
        ScoredArrow(
          value: capture.value,
          isX: capture.isX,
          spot: capture.spot,
          x: capture.x,
          y: capture.y,
          source: capture.source!,
        ),
      ],
      remaining: 2,
    );
    await tester.pump();
    expect(find.text('2 arrows missing — tap where they went'), findsOneWidget);
  });

  testWidgets('undo restores the proposal it consumed', (tester) async {
    final capture = _CapturedArrow();
    await tester.pumpWidget(
      _harness(capture, knownHolesForRecognition: [_knownHole]),
    );
    await _calibrate(tester);

    await tester.tapAt(_viewRect(tester).topLeft + const Offset(230, 180));
    await tester.pumpAndSettle();
    expect(capture.source, ArrowSource.recognized);

    // Undo: the arrow disappears from the end.
    final state = tester.state<_FlowHarnessState>(find.byType(_FlowHarness));
    state.update(arrows: [], remaining: 3);
    await tester.pump();

    // The proposal is back — tapping its position confirms it as
    // recognized again (a consumed proposal would score `corrected`).
    await tester.tapAt(_viewRect(tester).topLeft + const Offset(230, 180));
    await tester.pumpAndSettle();
    expect(capture.source, ArrowSource.recognized);
    expect(capture.x, closeTo(0.3, 0.01));
  });

  testWidgets('tapping a known-hole match promotes it as corrected', (
    tester,
  ) async {
    final capture = _CapturedArrow();
    await tester.pumpWidget(
      _harness(capture, knownHolesForRecognition: [_knownHole]),
    );
    await _calibrate(tester);

    // The matched candidate sits at view (150, 250), drawn dimmed.
    await tester.tapAt(_viewRect(tester).topLeft + const Offset(150, 250));
    await tester.pumpAndSettle();

    expect(capture.value, 4);
    expect(capture.x, closeTo(-0.5, 0.01));
    expect(capture.y, closeTo(0.5, 0.01));
    expect(capture.source, ArrowSource.corrected);
  });

  // #112: the painted markers carry semantics — the proposal
  // confirms, the known-hole match promotes, each its own node with
  // the score it would land (the label names the action; the
  // activation takes the same path the snap-to-proposal tap does).
  testWidgets('proposal markers carry confirm semantics', (tester) async {
    final capture = _CapturedArrow();
    await tester.pumpWidget(
      _harness(capture, knownHolesForRecognition: [_knownHole]),
    );
    await _calibrate(tester);

    final handle = tester.ensureSemantics();

    // The new arrow at (0.3, −0.2): a 7 on the 122 cm face.
    final proposal = tester.getSemantics(
      find.byKey(const ValueKey('proposal-semantics-0')),
    );
    expect(
      proposal,
      matchesSemantics(
        label: 'Arrow proposal, value 7 — tap to confirm',
        isButton: true,
        hasTapAction: true,
      ),
    );

    // The ✕ chip beside it: its own node now (#112 gave it a
    // container — before, its label merged into the photo
    // surface's ancestor node).
    expect(
      tester.getSemantics(find.byKey(const ValueKey('dismiss-proposal-0'))),
      matchesSemantics(
        label: 'Dismiss this proposal',
        isButton: true,
        isFocusable: true,
        hasTapAction: true,
        hasFocusAction: true,
      ),
    );

    proposal.owner!.performAction(proposal.id, SemanticsAction.tap);
    await tester.pumpAndSettle();
    expect(capture.value, 7);
    expect(capture.source, ArrowSource.recognized);

    // The known-hole match at (−0.5, 0.5): a 4, promotable — the
    // activation promotes it as a correction.
    final promotable = tester.getSemantics(
      find.byKey(const ValueKey('promotable-semantics-0')),
    );
    expect(
      promotable,
      matchesSemantics(
        label: 'Known hole, value 4 — tap to count it in this end',
        isButton: true,
        hasTapAction: true,
      ),
    );
    promotable.owner!.performAction(promotable.id, SemanticsAction.tap);
    await tester.pumpAndSettle();
    expect(capture.value, 4);
    expect(capture.source, ArrowSource.corrected);

    handle.dispose();
  });

  testWidgets('taps away from proposals are corrected once recognition ran', (
    tester,
  ) async {
    final capture = _CapturedArrow();
    await tester.pumpWidget(
      _harness(capture, knownHolesForRecognition: [_knownHole]),
    );
    await _calibrate(tester);

    // A gap-fill tap at face (0, 0.6) → a 5 on the 122 cm face.
    await tester.tapAt(_viewRect(tester).topLeft + const Offset(200, 260));
    await tester.pumpAndSettle();

    expect(capture.value, 5);
    expect(capture.x, closeTo(0, 0.01));
    expect(capture.y, closeTo(0.6, 0.01));
    expect(capture.source, ArrowSource.corrected);
  });

  // #61: the ✕ chip is dismissal's home now — the lens took the
  // long-press. The outcome taxonomy is unchanged.
  testWidgets('the ✕ chip dismisses a false proposal', (tester) async {
    final capture = _CapturedArrow();
    await tester.pumpWidget(
      _harness(
        capture,
        engine: _FakeEngine([_newCandidate]),
        remainingArrows: 2,
      ),
    );
    await _calibrate(tester);

    expect(find.text('1 arrow missing — tap where they went'), findsOneWidget);
    expect(find.byKey(const ValueKey('dismiss-proposal-0')), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('dismiss-proposal-0')));
    await tester.pumpAndSettle();

    // The dismissed proposal no longer counts toward the end.
    expect(find.text('2 arrows missing — tap where they went'), findsOneWidget);
  });

  // #61: the lens owns long-press. Press-and-hold opens it above
  // the finger; dragging moves the crosshair; releasing on a
  // proposal confirms it — the same snap semantics a tap there
  // has.
  testWidgets('a lens release on a proposal confirms it as recognized', (
    tester,
  ) async {
    final capture = _CapturedArrow();
    await tester.pumpWidget(
      _harness(capture, knownHolesForRecognition: [_knownHole]),
    );
    await _calibrate(tester);

    final proposal = _viewRect(tester).topLeft + const Offset(230, 180);
    // Start away from the proposal, drag the crosshair onto it.
    await _lensPlace(tester, proposal + const Offset(-60, 40), proposal);

    expect(capture.value, 7);
    expect(capture.source, ArrowSource.recognized);
    expect(capture.x, closeTo(0.3, 0.01));
    expect(capture.y, closeTo(-0.2, 0.01));
  });

  testWidgets('a lens release away from proposals places a hand arrow', (
    tester,
  ) async {
    final capture = _CapturedArrow();
    await tester.pumpWidget(
      _harness(capture, knownHolesForRecognition: [_knownHole]),
    );
    await _calibrate(tester);

    // The same gap-fill point the plain-tap test uses: face
    // (0, 0.6) → a 5 — the lens must place exactly where the
    // crosshair lands, tap semantics at that position.
    final target = _viewRect(tester).topLeft + const Offset(200, 260);
    await _lensPlace(tester, target + const Offset(40, -40), target);

    expect(capture.value, 5);
    expect(capture.x, closeTo(0, 0.01));
    expect(capture.y, closeTo(0.6, 0.01));
    expect(capture.source, ArrowSource.corrected);
  });

  testWidgets(
    'the lens appears while the press holds and vanishes on release',
    (tester) async {
      final capture = _CapturedArrow();
      await tester.pumpWidget(
        _harness(capture, knownHolesForRecognition: [_knownHole]),
      );
      await _calibrate(tester);

      final start = _viewRect(tester).center;
      final gesture = await tester.startGesture(start);
      await tester.pump(const Duration(milliseconds: 600));
      expect(find.byType(MagnifierLens), findsOneWidget);
      await gesture.moveBy(const Offset(20, 10));
      await tester.pump();
      expect(find.byType(MagnifierLens), findsOneWidget);
      await gesture.up();
      await tester.pumpAndSettle();
      expect(find.byType(MagnifierLens), findsNothing);
    },
  );

  testWidgets('calibration points land through the lens', (tester) async {
    final capture = _CapturedArrow();
    await tester.pumpWidget(
      _harness(capture, knownHolesForRecognition: [_knownHole]),
    );

    // The same four ring extremes _calibrate taps, placed through
    // the lens instead: precise extremes, same homography flow —
    // the fourth point starts recognition, proposals appear.
    final center = _viewRect(tester).center;
    for (final offset in const [
      Offset(0, -100),
      Offset(100, 0),
      Offset(0, 100),
      Offset(-100, 0),
    ]) {
      await _lensPlace(tester, center, center + offset);
    }
    // Calibration completed (no prompt chip) and recognition ran —
    // the gap banner is up, counting the engine's proposals.
    expect(find.textContaining('arrows missing'), findsOneWidget);
    expect(find.byKey(const ValueKey('dismiss-proposal-0')), findsWidgets);
  });

  testWidgets('an engine failure degrades to manual taps', (tester) async {
    final capture = _CapturedArrow();
    await tester.pumpWidget(_harness(capture, engine: _ThrowingEngine()));
    await _calibrate(tester);

    expect(find.text('Recognition failed — tap to score'), findsOneWidget);

    await tester.tapAt(_viewRect(tester).topLeft + const Offset(200, 260));
    await tester.pumpAndSettle();

    expect(capture.value, 5);
    expect(capture.source, ArrowSource.manual);
  });

  testWidgets('developer mode shows the recognition failure reason', (
    tester,
  ) async {
    final capture = _CapturedArrow();
    await tester.pumpWidget(
      _harness(capture, engine: _ThrowingEngine(), developerMode: true),
    );
    final console = await _captureConsole(() => _calibrate(tester));

    // The chip carries the engine's reason alongside the fallback
    // instruction, instead of a bare "it failed" — and the console,
    // the always-on half of the deal, says it too.
    expect(find.textContaining('Recognition failed'), findsOneWidget);
    expect(
      find.textContaining('Bad state: engine unavailable'),
      findsOneWidget,
    );
    expect(console.join('\n'), contains('engine unavailable'));
  });

  testWidgets('a spot calibrated as a single fails the layout check', (
    tester,
  ) async {
    final capture = _CapturedArrow();
    await tester.pumpWidget(_harness(capture, photoBytes: _paintedSpotPhoto()));
    await _calibrate(tester);

    // #62: the rectified face contradicts the selected 10-zone
    // type, so recognition refuses rather than scores the wrong
    // layout — and #103: the refusal is actionable, and photo taps
    // no longer score through the rejected geometry.
    expect(find.byKey(const ValueKey('mismatch-panel')), findsOneWidget);
    await tester.tapAt(_viewRect(tester).topLeft + const Offset(200, 260));
    await tester.pumpAndSettle();
    expect(capture.source, isNull);
  });

  testWidgets('developer mode names the displaced boundary', (tester) async {
    final capture = _CapturedArrow();
    await tester.pumpWidget(
      _harness(capture, photoBytes: _paintedSpotPhoto(), developerMode: true),
    );
    final console = await _captureConsole(() => _calibrate(tester));

    // The panel carries the check's measurement: the gold→red
    // boundary sits where the 10-zone table cannot have it — on
    // the console as well.
    expect(find.byKey(const ValueKey('mismatch-panel')), findsOneWidget);
    expect(find.textContaining('gold→red'), findsOneWidget);
    expect(console.join('\n'), contains('layout mismatch on spot 0'));
  });

  testWidgets('automatic mode calibrates from the rings', (tester) async {
    // A real painted face photo (with boss margin, so the rim is
    // inside the frame) and a candidate at the center: the view must
    // calibrate itself from the rings, run recognition, and confirm
    // the proposal on tap.
    final capture = _CapturedArrow();

    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: appLocalizationDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 400,
              height: 400,
              child: PhotoScoringView(
                photoBytes: _paintedFacePhoto(),
                face: face40Single,
                currentArrows: const [],
                knownHoles: const [],
                knownHolesForRecognition: const [],
                remainingArrows: 2,
                engine: _FakeEngine([
                  const ArrowCandidate(spot: 0, x: 0, y: 0),
                ]),
                runWork: _runInline,
                onArrow: (value, isX, spot, x, y, source) {
                  capture
                    ..value = value
                    ..isX = isX
                    ..spot = spot
                    ..x = x
                    ..y = y
                    ..source = source;
                },
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Calibrated without any taps, and recognition ran.
    expect(find.byKey(const ValueKey('recalibrate')), findsOneWidget);
    expect(find.text('1 arrow missing — tap where they went'), findsOneWidget);

    // The face center is the box center (the photo contains
    // square); tapping it confirms the center proposal.
    await tester.tapAt(
      tester.getRect(find.byKey(const ValueKey('photo-scoring-view'))).center,
    );
    await tester.pumpAndSettle();

    expect(capture.value, 10);
    // The 40 cm face has no X ring (#17): a centered confirmation
    // records a plain 10.
    expect(capture.isX, isFalse);
    expect(capture.x, closeTo(0, 0.03));
    expect(capture.y, closeTo(0, 0.03));
    expect(capture.source, ArrowSource.recognized);
  });

  testWidgets('automatic failure falls back to manual calibration', (
    tester,
  ) async {
    final capture = _CapturedArrow();
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: appLocalizationDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 400,
              height: 400,
              child: PhotoScoringView(
                // A featureless mid-gray photo: no rings for the
                // automatic chain (its failure is the premise), and
                // nothing classifiable for the layout check either —
                // can't-verify, proceed — so the manual flow scores.
                // (Black would not do: it classifies as the black
                // zone, and the check would reject the "face".)
                photoBytes: _grayPhoto(),
                face: face40Single,
                currentArrows: const [],
                knownHoles: const [],
                knownHolesForRecognition: const [],
                remainingArrows: 2,
                engine: _FakeEngine([
                  const ArrowCandidate(spot: 0, x: 0, y: 0),
                ]),
                runWork: _runInline,
                onArrow: (value, isX, spot, x, y, source) {
                  capture
                    ..value = value
                    ..isX = isX
                    ..spot = spot
                    ..x = x
                    ..y = y
                    ..source = source;
                },
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // A blank photo has no rings: the reason shows where the
    // calibration prompt lives, and the manual flow takes over.
    expect(find.textContaining('Automatic calibration failed'), findsOneWidget);
    expect(find.textContaining('tap the four ring extremes'), findsOneWidget);

    await _calibrate(tester);
    expect(find.text('1 arrow missing — tap where they went'), findsOneWidget);
  });

  testWidgets('the manual recovery names each edge once tapping starts', (
    tester,
  ) async {
    final capture = _CapturedArrow();
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: appLocalizationDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 400,
              height: 400,
              child: PhotoScoringView(
                photoBytes: _grayPhoto(),
                face: face40Single,
                currentArrows: const [],
                knownHoles: const [],
                knownHolesForRecognition: const [],
                remainingArrows: 2,
                engine: _FakeEngine([
                  const ArrowCandidate(spot: 0, x: 0, y: 0),
                ]),
                runWork: _runInline,
                onArrow: (value, isX, spot, x, y, source) {
                  capture
                    ..value = value
                    ..isX = isX
                    ..spot = spot
                    ..x = x
                    ..y = y
                    ..source = source;
                },
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('Automatic calibration failed'), findsOneWidget);

    // The live-device find: after the first tap, the tap-by-tap
    // guidance takes over — the failure that sent the user here
    // must not keep masking which edge is next.
    final rect = tester.getRect(
      find.byKey(const ValueKey('photo-scoring-view')),
    );
    await tester.tapAt(rect.center + const Offset(0, -100));
    await tester.pump();
    expect(find.textContaining('2 of 4'), findsOneWidget);
    expect(find.textContaining('Automatic calibration failed'), findsNothing);
  });

  testWidgets('the recognizing chip shows while the engine works', (
    tester,
  ) async {
    final capture = _CapturedArrow();
    final engine = _GatedEngine([_newCandidate]);
    await tester.pumpWidget(
      _harness(capture, engine: engine, remainingArrows: 2),
    );
    await _calibrate(tester);

    // Recognition is in flight: the chip paints (it never could when
    // the pipeline ran synchronously on the UI isolate).
    expect(find.text('Recognizing…'), findsOneWidget);

    engine.gate.complete();
    await tester.pumpAndSettle();
    expect(find.text('Recognizing…'), findsNothing);
    expect(find.text('1 arrow missing — tap where they went'), findsOneWidget);
  });

  testWidgets('automatic calibration announces itself while working', (
    tester,
  ) async {
    final gate = Completer<void>();
    Future<T> gated<T>(FutureOr<T> Function() work) async {
      await gate.future;
      return work();
    }

    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: appLocalizationDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 400,
              height: 400,
              child: PhotoScoringView(
                photoBytes: _paintedFacePhoto(),
                face: face40Single,
                currentArrows: const [],
                knownHoles: const [],
                knownHolesForRecognition: const [],
                remainingArrows: 2,
                engine: _FakeEngine([
                  const ArrowCandidate(spot: 0, x: 0, y: 0),
                ]),
                runWork: gated,
                onArrow: (value, isX, spot, x, y, source) {},
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    expect(find.text('Calibrating…'), findsOneWidget);

    gate.complete();
    await tester.pumpAndSettle();
    expect(find.text('Calibrating…'), findsNothing);
    expect(find.byKey(const ValueKey('recalibrate')), findsOneWidget);
  });

  testWidgets('a completed end finalizes its run record', (tester) async {
    final snapshots = <RunSnapshot>[];
    final capture = _CapturedArrow();
    await tester.pumpWidget(
      _harness(
        capture,
        remainingArrows: 1,
        recordRuns: true,
        onRunSnapshot: snapshots.add,
      ),
    );
    await _calibrate(tester);

    // Confirm the proposal: one arrow placed.
    await tester.tapAt(_viewRect(tester).topLeft + const Offset(230, 180));
    await tester.pumpAndSettle();

    // The parent records the arrow and the end completes around the
    // run.
    final state = tester.state<_FlowHarnessState>(find.byType(_FlowHarness));
    state.update(
      arrows: [
        ScoredArrow(
          value: capture.value,
          isX: capture.isX,
          spot: capture.spot,
          x: capture.x,
          y: capture.y,
          source: capture.source!,
        ),
      ],
      remaining: 0,
    );
    await tester.pump();

    expect(snapshots, hasLength(1));
    expect(snapshots.single.endCompleted, isTrue);
    expect(snapshots.single.matches, hasLength(2));
    expect(snapshots.single.arrows, hasLength(1));
    expect(snapshots.single.degradedToManual, isFalse);
    // The manual calibration's four taps ride along.
    expect(snapshots.single.calibration.taps, hasLength(4));
    expect(snapshots.single.calibration.mode, RunCalibrationMode.manual);
  });

  testWidgets('the run snapshot carries the per-spot layout verdicts', (
    tester,
  ) async {
    final snapshots = <RunSnapshot>[];
    final capture = _CapturedArrow();
    await tester.pumpWidget(
      _harness(
        capture,
        remainingArrows: 1,
        recordRuns: true,
        onRunSnapshot: snapshots.add,
      ),
    );
    await _calibrate(tester);

    // Confirm the proposal and complete the end around the run.
    await tester.tapAt(_viewRect(tester).topLeft + const Offset(230, 180));
    await tester.pumpAndSettle();
    final state = tester.state<_FlowHarnessState>(find.byType(_FlowHarness));
    state.update(
      arrows: [
        ScoredArrow(
          value: capture.value,
          isX: capture.isX,
          spot: capture.spot,
          x: capture.x,
          y: capture.y,
          source: capture.source!,
        ),
      ],
      remaining: 0,
    );
    await tester.pump();

    // #63's telemetry: the painted 122 cm face under a true
    // calibration passes the layout check, and the snapshot
    // carries the measurement — all four boundaries read at their
    // zone positions (gold→red at 0.2, black→white at 0.8 on the
    // 10-zone table), the quantitative payload.
    expect(snapshots, hasLength(1));
    final checks = snapshots.single.layoutChecks!;
    expect(checks, hasLength(1));
    expect(checks.single.spot, 0);
    expect(checks.single.verdict, RunLayoutCheckVerdict.pass);
    expect(checks.single.measured.keys, containsAll(['R', 'B', 'K', 'W']));
    expect(checks.single.measured['R'], closeTo(0.2, 0.05));
    expect(checks.single.measured['W'], closeTo(0.8, 0.05));
    expect(checks.single.unclassifiableShare, lessThan(0.5));
  });

  testWidgets('the run snapshot carries the target selection', (tester) async {
    final snapshots = <RunSnapshot>[];
    final capture = _CapturedArrow();
    await tester.pumpWidget(
      _harness(
        capture,
        remainingArrows: 1,
        recordRuns: true,
        onRunSnapshot: snapshots.add,
        runWork: _runInline,
      ),
    );
    // Automatic calibration: the selection runs with the chain —
    // the painted 122 cm face is the only target in frame, so the
    // pool's winner is its rim, type-verified.
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('recalibrate')), findsOneWidget);

    // Confirm the proposal and complete the end around the run.
    await tester.tapAt(_viewRect(tester).topLeft + const Offset(230, 180));
    await tester.pumpAndSettle();
    final state = tester.state<_FlowHarnessState>(find.byType(_FlowHarness));
    state.update(
      arrows: [
        ScoredArrow(
          value: capture.value,
          isX: capture.isX,
          spot: capture.spot,
          x: capture.x,
          y: capture.y,
          source: capture.source!,
        ),
      ],
      remaining: 0,
    );
    await tester.pump();

    // #63's telemetry: the scored pool, the winner, and the aim it
    // gave the contour stage — the single target passes the type
    // check, nothing relaxed, nothing ambiguous.
    expect(snapshots, hasLength(1));
    expect(snapshots.single.calibration.mode, RunCalibrationMode.automatic);
    final selection = snapshots.single.selection!;
    expect(selection.relaxed, isFalse);
    expect(selection.ambiguous, isFalse);
    expect(selection.candidates, isNotEmpty);
    final winner = selection.candidates[selection.winner];
    expect(winner.typeScore, 1.0);
    expect(winner.source, 'rimContour');
  });

  // #102: the mixed two-sheet frame through the whole view — the
  // selection picks the user's sheet, the calibration lands, and
  // the selection telemetry rides the run record (the consented
  // corpus sees the strict-min rule at work).
  testWidgets('a mixed two-sheet photo calibrates and records its selection', (
    tester,
  ) async {
    final snapshots = <RunSnapshot>[];
    final capture = _CapturedArrow();
    await tester.pumpWidget(
      _harness(
        capture,
        photoBytes: _twoSheetPhotoBytes(),
        face: face40Triple,
        remainingArrows: 1,
        recordRuns: true,
        runWork: _runInline,
        onRunSnapshot: snapshots.add,
      ),
    );
    await tester.pumpAndSettle();

    // The user's sheet won: calibrated, no question, no failure.
    expect(find.byKey(const ValueKey('recalibrate')), findsOneWidget);
    expect(find.byKey(const ValueKey('selection-question')), findsNothing);

    // Complete the end around the run — the record finalizes then.
    // The tap lands in the frame's clear top-left (photo (146, 195)
    // under the 0.205 letterbox scale): a hand-placed arrow away
    // from the sheets — the mid-frame furniture (chips, semantics
    // nodes) sits over the sheets themselves.
    await tester.tapAt(_viewRect(tester).topLeft + const Offset(30, 30));
    await tester.pumpAndSettle();
    final state = tester.state<_FlowHarnessState>(find.byType(_FlowHarness));
    state.update(
      arrows: [
        ScoredArrow(
          value: capture.value,
          isX: capture.isX,
          spot: capture.spot,
          x: capture.x,
          y: capture.y,
          source: capture.source!,
        ),
      ],
      remaining: 0,
    );
    await tester.pump();

    // The telemetry percolated: the record's selection is the sheet
    // hypothesis scorer's, not the single-face one.
    expect(snapshots, isNotEmpty);
    final selection = snapshots.last.selection;
    expect(selection, isNotNull);
    expect(selection!.candidates, isNotEmpty);
    expect(selection.candidates[selection.winner].source, 'sheetHypothesis');
    expect(selection.relaxed, isFalse);
  });

  testWidgets('an ambiguous selection asks, and the answer aims the chain', (
    tester,
  ) async {
    final snapshots = <RunSnapshot>[];
    final capture = _CapturedArrow();
    await tester.pumpWidget(
      _harness(
        capture,
        photoBytes: _twoFacesPhoto(),
        remainingArrows: 1,
        recordRuns: true,
        runWork: _runInline,
        onRunSnapshot: snapshots.add,
      ),
    );
    await tester.pumpAndSettle();

    // The question is up: the prompt, a numbered circle per
    // candidate, and the chain paused — nothing is calibrated yet,
    // so there is no recalibrate button.
    expect(find.byKey(const ValueKey('selection-question')), findsOneWidget);
    expect(find.byKey(const ValueKey('selection-pick-0')), findsOneWidget);
    expect(find.byKey(const ValueKey('selection-pick-1')), findsOneWidget);
    expect(find.byKey(const ValueKey('recalibrate')), findsNothing);

    // #112: the numbered circles are actionable nodes — the label
    // names the action, not just the number.
    final handle = tester.ensureSemantics();
    expect(
      tester.getSemantics(find.byKey(const ValueKey('selection-pick-0'))),
      matchesSemantics(
        label: 'Select target 1',
        isButton: true,
        isFocusable: true,
        hasTapAction: true,
        hasFocusAction: true,
      ),
    );
    handle.dispose();

    // The answer: tap the second circle. The chain calibrates that
    // candidate and recognition runs.
    await tester.tap(find.byKey(const ValueKey('selection-pick-1')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('selection-question')), findsNothing);
    expect(find.byKey(const ValueKey('recalibrate')), findsOneWidget);

    // Confirm the proposal and complete the end around the run.
    await tester.tapAt(_viewRect(tester).topLeft + const Offset(230, 180));
    await tester.pumpAndSettle();
    final state = tester.state<_FlowHarnessState>(find.byType(_FlowHarness));
    state.update(
      arrows: [
        ScoredArrow(
          value: capture.value,
          isX: capture.isX,
          spot: capture.spot,
          x: capture.x,
          y: capture.y,
          source: capture.source!,
        ),
      ],
      remaining: 0,
    );
    await tester.pump();

    // The record carries the answered question: the ambiguous
    // selection with the user's pick on it.
    expect(snapshots, hasLength(1));
    final selection = snapshots.single.selection!;
    expect(selection.ambiguous, isTrue);
    expect(selection.userPick, 1);
    expect(selection.candidates, hasLength(2));
  });

  testWidgets('a mismatched run carries its verdicts into the record', (
    tester,
  ) async {
    final snapshots = <RunSnapshot>[];
    final capture = _CapturedArrow();
    await tester.pumpWidget(
      _harness(
        capture,
        photoBytes: _paintedSpotPhoto(),
        recordRuns: true,
        onRunSnapshot: snapshots.add,
      ),
    );
    await _calibrate(tester);

    // #62: the spot's 5-zone layout cannot match the selected
    // 10-zone table — recognition refuses, and #103's panel says
    // so with its ways out.
    expect(find.byKey(const ValueKey('mismatch-panel')), findsOneWidget);
    expect(find.text('The rings don\'t match this face'), findsOneWidget);
    expect(find.byKey(const ValueKey('mismatch-recalibrate')), findsOneWidget);
    expect(
      find.byKey(const ValueKey('mismatch-score-without-photo')),
      findsOneWidget,
    );
    // Production keeps the one-liner: the measured reason is
    // developer-mode detail (its palette codes are recognizer
    // vocabulary, not user language).
    expect(find.textContaining('gold→red'), findsNothing);

    // The degraded run still reports, and its mismatch verdict
    // rides along (#63: mismatches are the interesting runs).
    final state = tester.state<_FlowHarnessState>(find.byType(_FlowHarness));
    state.update(remaining: 0);
    await tester.pump();

    expect(snapshots, hasLength(1));
    expect(snapshots.single.degradedToManual, isTrue);
    final checks = snapshots.single.layoutChecks!;
    expect(checks.single.verdict, RunLayoutCheckVerdict.mismatch);
    expect(checks.single.reason, contains('gold→red'));
    // The displacement itself: the spot's gold runs to 0.4 where
    // the 10-zone table has red start at 0.2.
    expect(checks.single.measured['R'], closeTo(0.4, 0.05));
  });

  testWidgets('a mismatch blocks photo taps and offers the ways out', (
    tester,
  ) async {
    final capture = _CapturedArrow();
    var scoreWithoutPhoto = 0;
    await tester.pumpWidget(
      _harness(
        capture,
        photoBytes: _paintedSpotPhoto(),
        recordRuns: true,
        onScoreWithoutPhoto: () => scoreWithoutPhoto++,
      ),
    );
    await _calibrate(tester);
    expect(find.byKey(const ValueKey('mismatch-panel')), findsOneWidget);

    // The measured table names the type: the spot signature reads
    // gold→red at ~0.4, red→blue at ~0.8, no black or white — the
    // retype suggestion says so.
    expect(find.text('This looks like a 3-spot face'), findsOneWidget);

    // The block: a tap on the photo does not score through the
    // rejected calibration (production — the harness defaults to
    // developer mode off). Aim clear of the panel: with the test
    // font's square glyphs the panel reaches mid-view, and this
    // tap must land on the photo, not the exit.
    await tester.tapAt(_viewRect(tester).bottomLeft + const Offset(80, -60));
    await tester.pumpAndSettle();
    expect(capture.source, isNull);

    // The exits: score without the photo fires the fallback;
    // recalibrate restarts the manual flow and the panel goes.
    await tester.tap(
      find.byKey(const ValueKey('mismatch-score-without-photo')),
    );
    await tester.pumpAndSettle();
    expect(scoreWithoutPhoto, 1);
    expect(find.byKey(const ValueKey('mismatch-panel')), findsNothing);
  });

  testWidgets('the mismatch block yields to the developer gate', (
    tester,
  ) async {
    final capture = _CapturedArrow();
    await tester.pumpWidget(
      _harness(capture, photoBytes: _paintedSpotPhoto(), developerMode: true),
    );
    await _calibrate(tester);
    expect(find.byKey(const ValueKey('mismatch-panel')), findsOneWidget);

    // Developer mode keeps taps live through the rejected
    // calibration — debugging needs to see what the wrong geometry
    // would score. Aim clear of the panel (the test font's square
    // glyphs put it mid-view).
    await tester.tapAt(_viewRect(tester).bottomLeft + const Offset(80, -60));
    await tester.pumpAndSettle();
    expect(capture.source, isNotNull);
  });

  testWidgets('sheet calibration shows the arrangement diagram (#107)', (
    tester,
  ) async {
    final capture = _CapturedArrow();
    await tester.pumpWidget(
      _harness(
        capture,
        photoBytes: paintedSheetPhotoBytes(face40Triple),
        face: face40Triple,
      ),
    );

    // The vertical column's ask: the miniature beside the words,
    // the next tap marked on it.
    expect(find.byKey(const ValueKey('sheet-tap-diagram')), findsOneWidget);
    expect(find.textContaining('top spot'), findsOneWidget);

    // The four sheet taps (the fixture's painted geometry: spot
    // centers x=140, rims 50) complete the calibration with the
    // diagram riding along.
    final topLeft = _viewRect(tester).topLeft;
    for (final offset in const [
      Offset(140, 45),
      Offset(190, 200),
      Offset(140, 355),
      Offset(90, 200),
    ]) {
      expect(find.byKey(const ValueKey('sheet-tap-diagram')), findsOneWidget);
      await tester.tapAt(topLeft + offset);
      await tester.pump();
    }
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('recalibrate')), findsOneWidget);
  });

  testWidgets('the triangular sheet asks with its own diagram (#107)', (
    tester,
  ) async {
    final capture = _CapturedArrow();
    await tester.pumpWidget(
      _harness(
        capture,
        photoBytes: paintedSheetPhotoBytes(face40TripleTriangle),
        face: face40TripleTriangle,
      ),
    );

    // The triangle's own picture — same widget, different painted
    // arrangement — and its words name the apex.
    expect(find.byKey(const ValueKey('sheet-tap-diagram')), findsOneWidget);
    expect(find.textContaining('top spot'), findsOneWidget);
  });

  testWidgets('a single face calibrates without the diagram', (tester) async {
    final capture = _CapturedArrow();
    await tester.pumpWidget(_harness(capture, runWork: _runInline));
    expect(find.byKey(const ValueKey('sheet-tap-diagram')), findsNothing);
    expect(find.byKey(const ValueKey('recognition-status')), findsOneWidget);
  });

  testWidgets('an engine failure reports no layout checks', (tester) async {
    final snapshots = <RunSnapshot>[];
    final capture = _CapturedArrow();
    await tester.pumpWidget(
      _harness(
        capture,
        engine: _ThrowingEngine(),
        recordRuns: true,
        onRunSnapshot: snapshots.add,
      ),
    );
    await _calibrate(tester);
    expect(find.text('Recognition failed — tap to score'), findsOneWidget);

    final state = tester.state<_FlowHarnessState>(find.byType(_FlowHarness));
    state.update(remaining: 0);
    await tester.pump();

    // The engine died after the check passed but before any result
    // came back: no checks to carry, and the field stays absent.
    expect(snapshots, hasLength(1));
    expect(snapshots.single.layoutChecks, isNull);
  });

  testWidgets('a re-run finalizes the previous run as pending', (tester) async {
    final snapshots = <RunSnapshot>[];
    final capture = _CapturedArrow();
    final oneCandidate = _FakeEngine([_newCandidate]);
    final twoCandidates = _FakeEngine([
      _newCandidate,
      const ArrowCandidate(spot: 0, x: -0.3, y: 0.2),
    ]);
    await tester.pumpWidget(
      _harness(
        capture,
        engine: oneCandidate,
        remainingArrows: 2,
        recordRuns: true,
        onRunSnapshot: snapshots.add,
      ),
    );
    await _calibrate(tester);

    // The settings arrive and swap the engine: the first run's
    // outcomes are final as of now — pending, not accepted.
    tester
        .state<_FlowHarnessState>(find.byType(_FlowHarness))
        .update(engine: twoCandidates);
    await tester.pumpAndSettle();

    expect(snapshots, hasLength(1));
    expect(snapshots.single.endCompleted, isFalse);
    // The replaced run's proposals, not the new engine's.
    expect(snapshots.single.matches, hasLength(1));
  });

  testWidgets('recording stays silent unless opted in', (tester) async {
    final snapshots = <RunSnapshot>[];
    final capture = _CapturedArrow();
    await tester.pumpWidget(
      _harness(capture, remainingArrows: 1, onRunSnapshot: snapshots.add),
    );
    await _calibrate(tester);

    final state = tester.state<_FlowHarnessState>(find.byType(_FlowHarness));
    state.update(remaining: 0);
    await tester.pump();

    expect(snapshots, isEmpty);
  });

  testWidgets('an engine change re-runs recognition', (tester) async {
    final capture = _CapturedArrow();
    final oneCandidate = _FakeEngine([_newCandidate]);
    final twoCandidates = _FakeEngine([
      _newCandidate,
      const ArrowCandidate(spot: 0, x: -0.3, y: 0.2),
    ]);
    await tester.pumpWidget(
      _harness(capture, engine: oneCandidate, remainingArrows: 2),
    );
    await _calibrate(tester);
    expect(find.text('1 arrow missing — tap where they went'), findsOneWidget);

    // The settings load late and swap the engine: the old engine's
    // proposals must not linger.
    tester
        .state<_FlowHarnessState>(find.byType(_FlowHarness))
        .update(engine: twoCandidates);
    await tester.pumpAndSettle();

    // Two pending proposals fill the end: no gap left to call out.
    expect(find.textContaining('missing — tap where they went'), findsNothing);
    // ...and one of the new engine's proposals confirms normally.
    await tester.tapAt(_viewRect(tester).topLeft + const Offset(170, 220));
    await tester.pumpAndSettle();
    expect(capture.source, ArrowSource.recognized);
    expect(capture.x, closeTo(-0.3, 0.01));
    expect(capture.y, closeTo(0.2, 0.01));
  });

  testWidgets('a painted face auto-calibrates on mount, no taps', (
    tester,
  ) async {
    // The mode picker is gone: automatic calibration is the only
    // behavior, so it runs on mount unconditionally — the premise
    // this test used to guard (a manual loading default flipped by
    // a late settings arrival) no longer exists.
    final capture = _CapturedArrow();
    await tester.pumpWidget(
      _harness(
        capture,
        engine: _FakeEngine([_newCandidate]),
        remainingArrows: 2,
        photoBytes: _paintedFacePhoto(),
        runWork: _runInline,
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('recalibrate')), findsOneWidget);
    expect(find.text('1 arrow missing — tap where they went'), findsOneWidget);
  });
}
