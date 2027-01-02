import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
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

class _ArrowCapture {
  int value = -1;
  bool isX = false;
  int spot = -1;
  double x = 0;
  double y = 0;
  ArrowSource? source;
}

Widget _harness(PhotoScoringView view) => MaterialApp(
  localizationsDelegates: appLocalizationDelegates,
  supportedLocales: AppLocalizations.supportedLocales,
  home: Scaffold(
    body: Center(child: SizedBox(width: 400, height: 400, child: view)),
  ),
);

/// Widget tests run under fake-async, which cannot host the real
/// isolates the app runs recognition in.
/// The manual-flow tests' runner: automatic calibration FAILS (the
/// runner hands the calibration work a null result), exactly as a
/// photo that defeats the automatic path does in production — the
/// manual four-tap fallback is what these tests exercise. Every
/// other work (recognition) runs for real, inline — widget tests
/// cannot host the app's real isolates.
Future<T> _runAutoFails<T>(FutureOr<T> Function() work) async {
  final result = await Future.sync(work);
  return switch (result) {
    ArbitratedCalibrationResult() ||
    AutoCalibrationResult() ||
    SheetEstimateResult() => null as T,
    _ => result,
  };
}

/// An engine that finds nothing, successfully — the plain
/// tap-to-score flow with recognition in the loop.
class _NoopEngine implements ArrowRecognitionEngine {
  const _NoopEngine();

  @override
  RecognitionEngineId get id => RecognitionEngineId.dartCv;

  @override
  Future<List<ArrowCandidate>> detectArrows(RecognitionImage image) async =>
      const [];
}

/// The photo every test scores on: a painted face at the
/// tap-circle rim — the layout check (#62) runs before the engine
/// now, so the fixture must be a real face, not a blank canvas.
final photoBytes = paintedFacePhotoBytes(metricFace122);

/// The sheet photo for the 3-spot tests: rims at 50 px, spot
/// centers where _calibrateSheet's taps put them.
final sheetPhotoBytes = paintedSheetPhotoBytes(face40Triple);

PhotoScoringView _view(
  void Function(int, bool, int, double, double, ArrowSource) onArrow, {
  List<ScoredArrow> currentArrows = const [],
  TargetFace face = metricFace122,
  ArrowRecognitionEngine engine = const _NoopEngine(),
  Uint8List? photo,
  int? remainingArrows = 6,
  int endDeclares = 0,
  VoidCallback? onEndDeclared,
  bool recordRuns = false,
  void Function(RunSnapshot)? onRunSnapshot,
  VoidCallback? onHelp,
}) => PhotoScoringView(
  photoBytes: photo ?? photoBytes,
  face: face,
  currentArrows: currentArrows,
  knownHoles: const [],
  knownHolesForRecognition: const [],
  remainingArrows: remainingArrows,
  endDeclares: endDeclares,
  onEndDeclared: onEndDeclared,
  recordRuns: recordRuns,
  onRunSnapshot: onRunSnapshot,
  onHelp: onHelp,
  engine: engine,
  runWork: _runAutoFails,
  onArrow: onArrow,
);

/// Calibrates the sheet on a multi-spot view: the vertical 3-spot's
/// span-the-sheet taps (top spot's top, middle's right, bottom
/// spot's bottom, middle's left) at 5 px/cm around the widget
/// center — spot centers land at (200, 95), (200, 200) and
/// (200, 305), rims at 50 px.
Future<void> _calibrateSheet(WidgetTester tester) async {
  final rect = tester.getRect(find.byKey(const ValueKey('photo-scoring-view')));
  await tester.tapAt(rect.topLeft + const Offset(200, 45)); // top spot, top
  await tester.pump();
  await tester.tapAt(rect.topLeft + const Offset(250, 200)); // middle, right
  await tester.pump();
  await tester.tapAt(rect.topLeft + const Offset(200, 355)); // bottom, bottom
  await tester.pump();
  await tester.tapAt(rect.topLeft + const Offset(150, 200)); // middle, left
  await tester.pump();
  await tester.pumpAndSettle();
}

/// Calibrates the view with the face as a circle of radius 100 around
/// the widget center: top, right, bottom, left edge taps.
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

/// An engine that proposes one fixed candidate per rectified spot —
/// three proposals on a 3-spot face, one per spot, each stamped by
/// the view's per-spot loop.
class _FixedCandidateEngine implements ArrowRecognitionEngine {
  int calls = 0;

  @override
  RecognitionEngineId get id => RecognitionEngineId.dartCv;

  @override
  Future<List<ArrowCandidate>> detectArrows(RecognitionImage image) async {
    calls++;
    return const [ArrowCandidate(spot: 0, x: 0.2, y: -0.1, confidence: 0.9)];
  }
}

void main() {
  testWidgets('the photo-calibration flow exposes help', (tester) async {
    var opened = 0;
    await tester.pumpWidget(
      _harness(_view((_, _, _, _, _, _) {}, onHelp: () => opened++)),
    );
    await tester.tap(find.byKey(const ValueKey('photo-help')));
    expect(opened, 1);
  });

  testWidgets('calibration then a center tap scores an X', (tester) async {
    final capture = _ArrowCapture();
    await tester.pumpWidget(
      _harness(
        _view((value, isX, spot, x, y, source) {
          capture
            ..value = value
            ..isX = isX
            ..spot = spot
            ..x = x
            ..y = y
            ..source = source;
        }),
      ),
    );

    // Calibration prompts appear in order.
    expect(find.textContaining('top edge'), findsOneWidget);
    await _calibrate(tester);

    // Calibrated: the recalibrate affordance replaces the prompt.
    expect(find.byKey(const ValueKey('recalibrate')), findsOneWidget);

    await tester.tapAt(
      tester.getRect(find.byKey(const ValueKey('photo-scoring-view'))).center,
    );
    await tester.pump();

    expect(capture.value, 10);
    expect(capture.isX, isTrue);
    expect(capture.spot, 0);
    expect(capture.x, closeTo(0, 0.01));
    expect(capture.y, closeTo(0, 0.01));
    // Recognition ran (and found nothing): hand-positioned taps are
    // its misses, recorded as corrections.
    expect(capture.source, ArrowSource.corrected);
  });

  // #203: the lens names what a release will do before the archer
  // commits — the same snap-or-place path the tap takes.
  testWidgets('the lens readout previews the release on a calibrated photo', (
    tester,
  ) async {
    final capture = _ArrowCapture();
    await tester.pumpWidget(
      _harness(
        _view((value, isX, spot, x, y, source) {
          capture
            ..value = value
            ..isX = isX;
        }),
      ),
    );

    await _calibrate(tester);
    expect(find.byKey(const ValueKey('recalibrate')), findsOneWidget);

    final rect = tester.getRect(
      find.byKey(const ValueKey('photo-scoring-view')),
    );
    final gesture = await tester.startGesture(rect.center);
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.byType(MagnifierLens), findsOneWidget);
    // The center of the calibrated 122 cm face: X, exactly what a
    // release there scores.
    expect(find.byType(LensReadout), findsOneWidget);
    expect(
      find.descendant(of: find.byType(LensReadout), matching: find.text('X')),
      findsOneWidget,
    );

    // The release lands what the readout promised.
    await gesture.up();
    await tester.pump();
    expect(capture.value, 10);
    expect(capture.isX, isTrue);
  });

  // The readout's snap branch: over a proposal, the preview is the
  // proposal's own score — what a release there confirms — not the
  // hand-placed score at the crosshair's raw position.
  testWidgets('the lens readout over a proposal names its score', (
    tester,
  ) async {
    final capture = _ArrowCapture();
    await tester.pumpWidget(
      _harness(
        _view((value, isX, spot, x, y, source) {
          capture
            ..value = value
            ..isX = isX
            ..source = source;
        }, engine: _FixedCandidateEngine()),
      ),
    );

    await _calibrate(tester);
    await tester.pumpAndSettle();

    // The fixed engine proposes one arrow at face (0.2, −0.1) —
    // normalized radius 0.224 → 136.4 mm − 4.65 shaft → zone 2, an
    // 8. The calibration is near-identity, so the proposal sits at
    // the widget center + (20, −10).
    final rect = tester.getRect(
      find.byKey(const ValueKey('photo-scoring-view')),
    );
    final gesture = await tester.startGesture(
      rect.center + const Offset(20, -10),
    );
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.byType(LensReadout), findsOneWidget);
    expect(
      find.descendant(of: find.byType(LensReadout), matching: find.text('8')),
      findsOneWidget,
    );

    // The release confirms the proposal — the engine's arrow, not a
    // hand placement.
    await gesture.up();
    await tester.pump();
    expect(capture.value, 8);
    expect(capture.source, ArrowSource.recognized);
  });

  // #106: free practice has no count discipline — the end closes
  // on the parent's declare signal, and the run record finalizes
  // with the declared end's arrows exactly then, before the
  // session advances (the callback declares).
  testWidgets(
    'free practice: the declare signal finalizes the run, then declares',
    (tester) async {
      final arrows = <ScoredArrow>[];
      var declared = false;
      RunSnapshot? snapshot;
      PhotoScoringView build({required int endDeclares}) => _view(
        (value, isX, spot, x, y, source) => arrows.add(
          ScoredArrow(value: value, isX: isX, spot: spot, x: x, y: y),
        ),
        currentArrows: arrows,
        remainingArrows: null,
        endDeclares: endDeclares,
        onEndDeclared: () => declared = true,
        recordRuns: true,
        onRunSnapshot: (run) => snapshot = run,
      );

      await tester.pumpWidget(_harness(build(endDeclares: 0)));
      await _calibrate(tester);

      // Two arrows land on the photo — a two-arrow end, a size no
      // count ever declared.
      final rect = tester.getRect(
        find.byKey(const ValueKey('photo-scoring-view')),
      );
      await tester.tapAt(rect.center);
      await tester.pump();
      await tester.tapAt(rect.center + const Offset(30, 0));
      await tester.pumpAndSettle();
      expect(arrows, hasLength(2));
      expect(snapshot, isNull); // nothing finalized yet

      // The Next press: the parent bumps the signal — the session
      // has NOT advanced yet, so currentArrows is still the declared
      // end's.
      await tester.pumpWidget(_harness(build(endDeclares: 1)));
      await tester.pump();

      expect(declared, isTrue);
      expect(snapshot, isNotNull);
      expect(snapshot!.endCompleted, isTrue);
      expect(snapshot!.arrows, hasLength(2));

      // The bump is edge-detected, not level: a rebuild without a
      // new press does not re-declare.
      await tester.pumpWidget(_harness(build(endDeclares: 1)));
      await tester.pump();
      expect(declared, isTrue);
    },
  );

  testWidgets('a perspective-tilted calibration still scores correctly', (
    tester,
  ) async {
    final capture = _ArrowCapture();
    await tester.pumpWidget(
      _harness(
        _view((value, isX, spot, x, y, source) {
          capture
            ..value = value
            ..x = x
            ..y = y;
        }),
      ),
    );

    // A known projective tilt (face space → view space, around the
    // widget center at scale 100). The calibration taps are the
    // tilt's images of the cardinal points; a tap at the tilt's image
    // of a known face point must score exactly that point.
    (double, double) tilt(double u, double v) {
      final w = 1 + 0.05 * u;
      return (200 + 100 * (u + 0.15 * v) / w, 200 + 100 * (v - 0.1 * u) / w);
    }

    final rect = tester.getRect(
      find.byKey(const ValueKey('photo-scoring-view')),
    );
    for (final (u, v) in [(0.0, -1.0), (1.0, 0.0), (0.0, 1.0), (-1.0, 0.0)]) {
      final (x, y) = tilt(u, v);
      await tester.tapAt(rect.topLeft + Offset(x, y));
      await tester.pump();
    }

    final (tapX, tapY) = tilt(0.3, -0.2);
    await tester.tapAt(rect.topLeft + Offset(tapX, tapY));
    await tester.pump();

    expect(capture.x, closeTo(0.3, 1e-4));
    expect(capture.y, closeTo(-0.2, 1e-4));
    // r ≈ 0.36 on the 122 cm face → ~220 mm → zone 3 → 7.
    expect(capture.value, 7);
  });

  testWidgets('taps off the calibrated face are misses', (tester) async {
    final capture = _ArrowCapture();
    await tester.pumpWidget(
      _harness(
        _view((value, isX, spot, x, y, source) => capture.value = value),
      ),
    );

    await _calibrate(tester);
    // Far outside the calibrated circle.
    await tester.tapAt(
      tester.getRect(find.byKey(const ValueKey('photo-scoring-view'))).topLeft,
    );
    await tester.pump();

    expect(capture.value, 0);
  });

  testWidgets('recalibrate restarts calibration', (tester) async {
    await tester.pumpWidget(
      _harness(_view((value, isX, spot, x, y, source) {})),
    );

    await _calibrate(tester);
    await tester.tap(find.byKey(const ValueKey('recalibrate')));
    await tester.pump();

    expect(find.textContaining('top edge'), findsOneWidget);
    expect(find.byKey(const ValueKey('recalibrate')), findsNothing);
  });

  testWidgets('calibration survives a layout change', (tester) async {
    final capture = _ArrowCapture();

    // A harness whose box can be resized mid-test: the photo (400×400)
    // starts filling a 400×400 box, then the box becomes 500×300 —
    // the photo re-contains to 300×300, centered.
    var boxSize = const Size(400, 400);
    late void Function(Size) resize;
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: appLocalizationDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: Center(
            child: StatefulBuilder(
              builder: (context, setState) {
                resize = (size) => setState(() => boxSize = size);
                return SizedBox(
                  width: boxSize.width,
                  height: boxSize.height,
                  child: _view((value, isX, spot, x, y, source) {
                    capture
                      ..value = value
                      ..isX = isX
                      ..x = x
                      ..y = y
                      ..source = source;
                  }),
                );
              },
            ),
          ),
        ),
      ),
    );

    await _calibrate(tester);
    resize(const Size(500, 300));
    await tester.pump();

    // Still calibrated — the transform moved to photo pixels, so the
    // layout change must not reset it.
    expect(find.byKey(const ValueKey('recalibrate')), findsOneWidget);

    Rect viewRect() =>
        tester.getRect(find.byKey(const ValueKey('photo-scoring-view')));

    // Face center: the contained 300×300 photo centers in the box, so
    // the widget center is still the face center.
    await tester.tapAt(viewRect().center);
    await tester.pump();
    expect(capture.value, 10);
    expect(capture.x, closeTo(0, 0.01));
    expect(capture.y, closeTo(0, 0.01));

    // Face (0.5, 0): the calibration puts the face radius at 100 px
    // in the 400×400 photo, so this is photo pixel (250, 200), which
    // displays at widget (100 + 250 * 0.75, 200 * 0.75) = (287.5, 150).
    await tester.tapAt(viewRect().topLeft + const Offset(287.5, 150));
    await tester.pump();
    expect(capture.x, closeTo(0.5, 0.01));
    expect(capture.y, closeTo(0, 0.01));
  });

  testWidgets('multi-spot: sheet taps calibrate, prompts name spots', (
    tester,
  ) async {
    final capture = _ArrowCapture();
    await tester.pumpWidget(
      _harness(
        _view(
          (value, isX, spot, x, y, source) {
            capture
              ..value = value
              ..spot = spot
              ..x = x
              ..y = y;
          },
          face: face40Triple,
          photo: sheetPhotoBytes,
        ),
      ),
    );

    // The sheet prompt names the spot each edge belongs to.
    expect(find.textContaining('top spot'), findsOneWidget);
    await _calibrateSheet(tester);
    expect(find.byKey(const ValueKey('recalibrate')), findsOneWidget);
  });

  testWidgets('multi-spot: taps attribute the nearest spot', (tester) async {
    final capture = _ArrowCapture();
    await tester.pumpWidget(
      _harness(
        _view(
          (value, isX, spot, x, y, source) {
            capture
              ..value = value
              ..spot = spot
              ..x = x
              ..y = y;
          },
          face: face40Triple,
          photo: sheetPhotoBytes,
        ),
      ),
    );
    await _calibrateSheet(tester);

    final rect = tester.getRect(
      find.byKey(const ValueKey('photo-scoring-view')),
    );
    // The top spot's center: (200, 95).
    await tester.tapAt(rect.topLeft + const Offset(200, 95));
    await tester.pump();
    expect(capture.spot, 0);
    expect(capture.value, 10); // 5-zone spot: dead center is a 10.
    expect(capture.x, closeTo(0, 0.01));
    expect(capture.y, closeTo(0, 0.01));

    // The bottom spot's center: (200, 305).
    await tester.tapAt(rect.topLeft + const Offset(200, 305));
    await tester.pump();
    expect(capture.spot, 2);
    expect(capture.value, 10);

    // Between the middle and bottom spots, one rim-radius out from
    // the middle: the middle spot wins the attribution and scores
    // the outermost zone.
    await tester.tapAt(rect.topLeft + const Offset(200, 250));
    await tester.pump();
    expect(capture.spot, 1);
    expect(capture.value, 6);
    expect(capture.y, closeTo(1.0, 0.01));
  });

  testWidgets('multi-spot: proposals carry their spot through confirmation', (
    tester,
  ) async {
    final capture = _ArrowCapture();
    // One candidate per rectified spot — the loop stamps each with
    // its spot index.
    final engine = _FixedCandidateEngine();
    await tester.pumpWidget(
      _harness(
        _view(
          (value, isX, spot, x, y, source) {
            capture
              ..value = value
              ..spot = spot
              ..x = x
              ..y = y
              ..source = source;
          },
          face: face40Triple,
          engine: engine,
          photo: sheetPhotoBytes,
        ),
      ),
    );
    await _calibrateSheet(tester);

    // Three proposals, one per spot.
    expect(engine.calls, 3);

    // The spot-2 proposal sits at sheet (2, 20) -> view (210, 300).
    final rect = tester.getRect(
      find.byKey(const ValueKey('photo-scoring-view')),
    );
    await tester.tapAt(rect.topLeft + const Offset(210, 300));
    await tester.pump();

    expect(capture.spot, 2);
    expect(capture.source, ArrowSource.recognized);
    // Radial 0.224 on a 5-zone spot sits ON the 9-ring line — and
    // the shaft (4.65 mm ≈ 0.047 of the 10 cm spot radius) touches
    // it, so the line-breaker rule scores the 10.
    expect(capture.value, 10);
    expect(capture.x, closeTo(0.2, 0.01));
    expect(capture.y, closeTo(-0.1, 0.01));
  });
}
