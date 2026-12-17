import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;

import 'package:upshot/domain/rounds.dart';
import 'package:upshot/domain/session.dart';
import 'package:upshot/recognition/engine.dart';
import 'package:upshot/ui/photo_scoring_view.dart';
import 'package:upshot/ui/settings_controller.dart';
import 'package:upshot/l10n/app_localizations.dart';

import 'dart:async';

class _ArrowCapture {
  int value = -1;
  bool isX = false;
  int spot = -1;
  double x = 0;
  double y = 0;
  ArrowSource? source;
}

Widget _harness(PhotoScoringView view) => MaterialApp(
  localizationsDelegates: AppLocalizations.localizationsDelegates,
  supportedLocales: AppLocalizations.supportedLocales,
  home: Scaffold(
    body: Center(child: SizedBox(width: 400, height: 400, child: view)),
  ),
);

/// Widget tests run under fake-async, which cannot host the real
/// isolates the app runs recognition in.
Future<T> _runInline<T>(FutureOr<T> Function() work) => Future.sync(work);

/// An engine that finds nothing, successfully — the plain
/// tap-to-score flow with recognition in the loop.
class _NoopEngine implements ArrowRecognitionEngine {
  @override
  RecognitionEngineId get id => RecognitionEngineId.dartCv;

  @override
  Future<List<ArrowCandidate>> detectArrows(RecognitionImage image) async =>
      const [];
}

/// The photo every test scores on: a plain 400×400 JPEG.
final photoBytes = Uint8List.fromList(
  img.encodeJpg(img.Image(width: 400, height: 400)),
);

PhotoScoringView _view(
  void Function(int, bool, int, double, double, ArrowSource) onArrow, {
  List<ScoredArrow> currentArrows = const [],
}) => PhotoScoringView(
  photoBytes: photoBytes,
  face: metricFace122,
  currentArrows: currentArrows,
  knownHoles: const [],
  knownHolesForRecognition: const [],
  remainingArrows: 6,
  engine: _NoopEngine(),
  calibrationMode: CalibrationMode.manual,
  runWork: _runInline,
  onArrow: onArrow,
);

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

void main() {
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
        localizationsDelegates: AppLocalizations.localizationsDelegates,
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
}
