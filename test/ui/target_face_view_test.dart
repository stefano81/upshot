import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:upshot/domain/rounds.dart';
import 'package:upshot/l10n/delegates.dart';
import 'package:upshot/ui/impact_marker.dart';
import 'package:upshot/ui/magnifier_lens.dart';
import 'package:upshot/ui/target_face_view.dart';

/// Captures the last arrow reported by the view.
class _ArrowCapture {
  int value = -1;
  bool isX = false;
  int spot = -1;
  double x = 0;
  double y = 0;
}

Widget _harness(TargetFaceView view) => MaterialApp(
  localizationsDelegates: appLocalizationDelegates,
  supportedLocales: AppLocalizations.supportedLocales,
  home: Scaffold(
    body: Center(child: SizedBox(width: 400, height: 400, child: view)),
  ),
);

void main() {
  testWidgets('tap on the center of a single-spot face is an X', (
    tester,
  ) async {
    final capture = _ArrowCapture();
    await tester.pumpWidget(
      _harness(
        TargetFaceView(
          face: metricFace122,
          currentArrows: const [],
          knownHoles: const [],
          onArrow: (value, isX, spot, x, y, source) {
            capture
              ..value = value
              ..isX = isX
              ..spot = spot
              ..x = x
              ..y = y;
          },
        ),
      ),
    );

    // The 400x400 harness centers the view; the spot center is the
    // view center.
    final rect = tester.getRect(find.byKey(const ValueKey('target-view')));
    await tester.tapAt(rect.center);
    await tester.pump();

    expect(capture.value, 10);
    expect(capture.isX, isTrue);
    expect(capture.spot, 0);
    expect(capture.x, closeTo(0, 0.01));
    expect(capture.y, closeTo(0, 0.01));
  });

  testWidgets('tap at half the radius scores the right zone', (tester) async {
    final capture = _ArrowCapture();
    await tester.pumpWidget(
      _harness(
        TargetFaceView(
          face: metricFace122,
          currentArrows: const [],
          knownHoles: const [],
          onArrow: (value, isX, spot, x, y, source) {
            capture.value = value;
            capture.x = x;
          },
        ),
      ),
    );

    final rect = tester.getRect(find.byKey(const ValueKey('target-view')));
    // Radius is min(200, 200) * 0.95 = 190.
    await tester.tapAt(rect.center + const Offset(95, 0));
    await tester.pump();

    expect(capture.x, closeTo(0.5, 0.01));
    // 0.5 × 610 mm = 305 mm; minus shaft 4.65 = 300.35; zone 4 → 6.
    expect(capture.value, 6);
  });

  testWidgets('3-spot taps pick the nearest spot with local coordinates', (
    tester,
  ) async {
    final capture = _ArrowCapture();
    await tester.pumpWidget(
      _harness(
        TargetFaceView(
          face: face40Triple,
          currentArrows: const [],
          knownHoles: const [],
          onArrow: (value, isX, spot, x, y, source) {
            capture
              ..value = value
              ..isX = isX
              ..spot = spot
              ..x = x
              ..y = y;
          },
        ),
      ),
    );

    final rect = tester.getRect(find.byKey(const ValueKey('target-view')));
    // Middle spot center; the 40 cm triple has no X ring (#17) —
    // a centered tap is a plain 10.
    await tester.tapAt(rect.center);
    await tester.pump();
    expect(capture.spot, 1);
    expect(capture.value, 10);
    expect(capture.isX, isFalse);

    // Bottom spot center.
    await tester.tapAt(rect.center + Offset(0, rect.height / 3));
    await tester.pump();
    expect(capture.spot, 2);
    expect(capture.x, closeTo(0, 0.01));
    expect(capture.y, closeTo(0, 0.01));
  });

  testWidgets('triangular 3-spot taps pick the nearest spot', (tester) async {
    final capture = _ArrowCapture();
    await tester.pumpWidget(
      _harness(
        TargetFaceView(
          face: face40TripleTriangle,
          currentArrows: const [],
          knownHoles: const [],
          onArrow: (value, isX, spot, x, y, source) {
            capture
              ..value = value
              ..isX = isX
              ..spot = spot
              ..x = x
              ..y = y;
          },
        ),
      ),
    );

    final rect = tester.getRect(find.byKey(const ValueKey('target-view')));
    // Equilateral layout in the 400x400 harness: side 400 / 1.95,
    // one spot at the apex above two at the base. Spot order is
    // reading order: apex, base left, base right.
    // Apex spot center.
    await tester.tapAt(rect.center + const Offset(0, -89));
    await tester.pump();
    expect(capture.spot, 0);
    expect(capture.value, 10);
    // No X ring on 40 cm faces (#17).
    expect(capture.isX, isFalse);

    // Base-left spot center.
    await tester.tapAt(rect.center + const Offset(-103, 89));
    await tester.pump();
    expect(capture.spot, 1);
    expect(capture.x, closeTo(0, 0.05));
    expect(capture.y, closeTo(0, 0.05));

    // Base-right spot center.
    await tester.tapAt(rect.center + const Offset(103, 89));
    await tester.pump();
    expect(capture.spot, 2);
    expect(capture.x, closeTo(0, 0.05));
    expect(capture.y, closeTo(0, 0.05));
  });

  testWidgets('taps off the face are positioned misses', (tester) async {
    final capture = _ArrowCapture();
    await tester.pumpWidget(
      _harness(
        TargetFaceView(
          face: metricFace122,
          currentArrows: const [],
          knownHoles: const [],
          onArrow: (value, isX, spot, x, y, source) {
            capture
              ..value = value
              ..x = x
              ..y = y;
          },
        ),
      ),
    );

    final rect = tester.getRect(find.byKey(const ValueKey('target-view')));
    // Well outside the circle (top-left corner of the view).
    await tester.tapAt(rect.topLeft + const Offset(10, 10));
    await tester.pump();

    expect(capture.value, 0);
    // Position is stored unclamped — a positioned miss is still data.
    // topLeft + (10, 10) is exactly (-1, -1) in face-normalized units.
    expect(capture.x, closeTo(-1.0, 0.01));
    expect(capture.y, closeTo(-1.0, 0.01));
  });

  // The size setting's whole job: the circle the user picked is
  // the circle that opens. Small here — far from the default — so
  // the assertion can't pass by accident.
  testWidgets('the lens opens at the configured size', (tester) async {
    await tester.pumpWidget(
      _harness(
        TargetFaceView(
          face: metricFace122,
          currentArrows: const [],
          knownHoles: const [],
          lensSize: LensSize.small,
          onArrow: (value, isX, spot, x, y, source) {},
        ),
      ),
    );

    final rect = tester.getRect(find.byKey(const ValueKey('target-view')));
    final gesture = await tester.startGesture(rect.center);
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.byType(MagnifierLens), findsOneWidget);
    expect(
      tester.getSize(find.byType(MagnifierLens)),
      Size(LensSize.small.diameter, LensSize.small.diameter),
    );
    await gesture.up();
    await tester.pumpAndSettle();
  });

  testWidgets('the lens ghost uses the physical marker radius', (tester) async {
    await tester.pumpWidget(
      _harness(
        TargetFaceView(
          face: metricFace122,
          currentArrows: const [],
          knownHoles: const [],
          markerDiameterMm: 6,
          onArrow: (value, isX, spot, x, y, source) {},
        ),
      ),
    );

    final overlay = tester.widget<LensOverlay>(find.byType(LensOverlay));
    final layout = SpotLayout.of(const Size(400, 400), metricFace122);
    expect(
      overlay.contentMarkerRadius,
      impactMarkerRadius(layout.radius, metricFace122, diameterMm: 6),
    );
  });

  // #203: the lens's readout names the score a release at the
  // crosshair will enter — the same placement path as the tap, so
  // preview and placement can never disagree.
  testWidgets('the lens readout names the score at the crosshair', (
    tester,
  ) async {
    final capture = _ArrowCapture();
    await tester.pumpWidget(
      _harness(
        TargetFaceView(
          face: metricFace122,
          currentArrows: const [],
          knownHoles: const [],
          onArrow: (value, isX, spot, x, y, source) {
            capture
              ..value = value
              ..isX = isX;
          },
        ),
      ),
    );

    final rect = tester.getRect(find.byKey(const ValueKey('target-view')));
    final gesture = await tester.startGesture(rect.center);
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.byType(MagnifierLens), findsOneWidget);
    // The 122 cm face's center is the X ring.
    expect(find.byType(LensReadout), findsOneWidget);
    expect(
      find.descendant(of: find.byType(LensReadout), matching: find.text('X')),
      findsOneWidget,
    );

    // Half the radius: the same arithmetic the tap test pins —
    // 0.5 × 610 mm − 4.65 mm shaft → zone 4 → 6.
    await gesture.moveBy(const Offset(95, 0));
    await tester.pump();
    expect(
      find.descendant(of: find.byType(LensReadout), matching: find.text('6')),
      findsOneWidget,
    );

    // Off the face entirely: a positioned miss.
    await gesture.moveBy(const Offset(400, 0));
    await tester.pump();
    expect(
      find.descendant(of: find.byType(LensReadout), matching: find.text('M')),
      findsOneWidget,
    );

    // The release lands exactly what the readout promised.
    await gesture.up();
    await tester.pump();
    expect(capture.value, 0);
    expect(capture.isX, isFalse);
  });

  // The readout follows the line-breaker rule: the same crosshair
  // position, two rules — the shaft allowance crosses the zone
  // boundary only when line breakers score.
  testWidgets('the lens readout follows the line-breaker rule', (tester) async {
    // 58 px of the 190 px radius is 0.305 of the face: zone 3 (a
    // 7) by center-of-point, zone 2 (an 8) with the shaft
    // allowance pulling it in.
    for (final (lineBreaker, expected) in [(true, '8'), (false, '7')]) {
      await tester.pumpWidget(
        _harness(
          TargetFaceView(
            face: metricFace122.copyWith(lineBreaker: lineBreaker),
            currentArrows: const [],
            knownHoles: const [],
            onArrow: (value, isX, spot, x, y, source) {},
          ),
        ),
      );
      final rect = tester.getRect(find.byKey(const ValueKey('target-view')));
      final gesture = await tester.startGesture(
        rect.center + const Offset(58, 0),
      );
      await tester.pump(const Duration(milliseconds: 600));
      expect(
        find.descendant(
          of: find.byType(LensReadout),
          matching: find.text(expected),
        ),
        findsOneWidget,
      );
      await gesture.up();
      await tester.pumpAndSettle();
    }
  });

  // A blank bale has no scoring vocabulary (#193) — the lens opens,
  // the readout does not.
  testWidgets('a blank bale shows no lens readout', (tester) async {
    await tester.pumpWidget(
      _harness(
        TargetFaceView(
          face: blankBale122,
          currentArrows: const [],
          knownHoles: const [],
          onArrow: (value, isX, spot, x, y, source) {},
        ),
      ),
    );

    final rect = tester.getRect(find.byKey(const ValueKey('target-view')));
    final gesture = await tester.startGesture(rect.center);
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.byType(MagnifierLens), findsOneWidget);
    expect(find.byType(LensReadout), findsNothing);
    await gesture.up();
    await tester.pumpAndSettle();
  });

  // The setting's off state: the lens opens, the readout does not.
  testWidgets('the lens readout can be turned off', (tester) async {
    await tester.pumpWidget(
      _harness(
        TargetFaceView(
          face: metricFace122,
          currentArrows: const [],
          knownHoles: const [],
          showValueReadout: false,
          onArrow: (value, isX, spot, x, y, source) {},
        ),
      ),
    );

    final rect = tester.getRect(find.byKey(const ValueKey('target-view')));
    final gesture = await tester.startGesture(rect.center);
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.byType(MagnifierLens), findsOneWidget);
    expect(find.byType(LensReadout), findsNothing);
    await gesture.up();
    await tester.pumpAndSettle();
  });
}
