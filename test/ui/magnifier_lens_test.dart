import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:upshot/ui/magnifier_lens.dart';

void main() {
  // #113: the lens's child must lay out at contentSize — the
  // surface's own size — never at the lens diameter. A SizedBox
  // under the Stack's expand fit could not override the tight
  // diameter constraint, so constraint-following children (the
  // photo's contain-fitted Image) rendered at the diameter while
  // the overlays painted in contentSize coordinates: photo and
  // circles parted ways. The OverflowBox re-issues contentSize.
  testWidgets('the lens lays its child out at contentSize, not the diameter', (
    tester,
  ) async {
    const contentSize = Size(400, 300);
    final childKey = GlobalKey();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: MagnifierLens(
              focalPoint: const Offset(200, 150),
              contentSize: contentSize,
              diameter: 208,
              // A constraint-follower: expands to whatever the
              // lens hands it — the photo Image's behavior.
              child: ColoredBox(key: childKey, color: Colors.red),
            ),
          ),
        ),
      ),
    );

    expect(tester.getSize(find.byKey(childKey)), contentSize);
  });

  // The lens is a drag surface: every pointer move used to rebuild
  // the whole surface (photo, overlay paths, semantics) because the
  // focal point lived in the surface's setState. LensOverlay keeps
  // the drag local — the content it magnifies is built once and the
  // same widget instance is reused, so the element subtree under it
  // is not rebuilt when the focal point moves.
  testWidgets('a focal drag rebuilds the lens, not its content', (
    tester,
  ) async {
    final focal = ValueNotifier<Offset?>(const Offset(200, 150));
    addTearDown(focal.dispose);
    var contentBuilds = 0;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 400,
              height: 300,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  LensOverlay(
                    focal: focal,
                    contentSize: const Size(400, 300),
                    size: LensSize.large,
                    child: Builder(
                      builder: (context) {
                        contentBuilds++;
                        return const ColoredBox(color: Colors.red);
                      },
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );

    expect(find.byType(MagnifierLens), findsOneWidget);
    expect(contentBuilds, 1);

    // Drag: the lens moves, the content is not rebuilt.
    focal.value = const Offset(220, 170);
    await tester.pump();
    expect(find.byType(MagnifierLens), findsOneWidget);
    expect(contentBuilds, 1);

    // Closing the lens removes it; reopening reuses the same content.
    focal.value = null;
    await tester.pump();
    expect(find.byType(MagnifierLens), findsNothing);
    focal.value = const Offset(180, 130);
    await tester.pump();
    expect(find.byType(MagnifierLens), findsOneWidget);
    expect(contentBuilds, 2);
  });

  group('lens placement', () {
    const bounds = Size(400, 600);
    const diameter = 208.0;
    const clearance = 40.0;

    LensPlacement place(
      Offset focal, {
      Size at = bounds,
      LensSide? previousSide,
    }) {
      return placeLens(
        focal: focal,
        bounds: at,
        diameter: diameter,
        clearance: clearance,
        previousSide: previousSide,
      );
    }

    test('prefers above with the full clearance', () {
      final placement = place(const Offset(200, 300));
      expect(placement.side, LensSide.above);
      expect(placement.rect, const Rect.fromLTWH(96, 52, diameter, diameter));
    });

    test('flips below near the top instead of clamping under the finger', () {
      final placement = place(const Offset(200, 60));
      expect(placement.side, LensSide.below);
      expect(placement.rect, const Rect.fromLTWH(96, 100, diameter, diameter));
      expect(placement.rect.contains(const Offset(200, 60)), isFalse);
    });

    test('keeps a clamped above placement while the finger stays clear', () {
      // The ideal above slot is 8 px off-surface, but clamping to
      // the top still leaves a 32 px gap — no reason to flip.
      final placement = place(const Offset(200, 240), at: const Size(400, 480));
      expect(placement.side, LensSide.above);
      expect(placement.rect.top, 0);
      expect(240 - placement.rect.bottom, 32);
      expect(placement.rect.contains(const Offset(200, 240)), isFalse);
    });

    test('flips below when the clamped above gap is too small', () {
      final placement = place(const Offset(200, 220), at: const Size(400, 480));
      expect(placement.side, LensSide.below);
      expect(placement.rect.top, 260);
      expect(placement.rect.contains(const Offset(200, 220)), isFalse);
    });

    test('a below lens flips back above only with hysteresis slack', () {
      // At 240 the above gap is 32 px: clear, but not enough to
      // justify moving a lens that is already below the finger.
      final held = place(
        const Offset(200, 240),
        at: const Size(400, 480),
        previousSide: LensSide.below,
      );
      expect(held.side, LensSide.below);

      // At 248 the above gap is the full 40 px: switch back.
      final released = place(
        const Offset(200, 248),
        at: const Size(400, 480),
        previousSide: LensSide.below,
      );
      expect(released.side, LensSide.above);
    });

    test('uses the roomier horizontal side when vertical slots fail', () {
      const short = Size(400, 250);
      final right = place(const Offset(100, 125), at: short);
      expect(right.side, LensSide.right);
      expect(right.rect, const Rect.fromLTWH(140, 21, diameter, diameter));
      expect(right.rect.contains(const Offset(100, 125)), isFalse);

      final left = place(const Offset(300, 125), at: short);
      expect(left.side, LensSide.left);
      expect(left.rect, const Rect.fromLTWH(52, 21, diameter, diameter));
      expect(left.rect.contains(const Offset(300, 125)), isFalse);
    });

    test('keeps the current horizontal side while both still fit', () {
      const wide = Size(600, 250);
      final placement = place(
        const Offset(300, 125),
        at: wide,
        previousSide: LensSide.left,
      );
      // A fresh placement would prefer the right on the tie.
      expect(place(const Offset(300, 125), at: wide).side, LensSide.right);
      expect(placement.side, LensSide.left);
    });

    test('stays inside the surface at the corners', () {
      final topLeft = place(Offset.zero);
      expect(topLeft.side, LensSide.below);
      expect(topLeft.rect, const Rect.fromLTWH(0, 40, diameter, diameter));
      expect(topLeft.rect.contains(Offset.zero), isFalse);

      final bottomRight = place(const Offset(400, 600));
      expect(bottomRight.side, LensSide.above);
      expect(
        bottomRight.rect,
        const Rect.fromLTWH(192, 352, diameter, diameter),
      );
      expect(bottomRight.rect.contains(const Offset(400, 600)), isFalse);
    });

    test('a region with no clear slot keeps the previous side', () {
      // A 208 px lens cannot clear the centre of a 360 px square
      // with a 40 px gap: every clamped slot contains the focal
      // point. The fallback must at least be stable.
      const tight = Size(360, 360);
      expect(place(const Offset(180, 180), at: tight).side, LensSide.above);
      expect(
        place(
          const Offset(180, 180),
          at: tight,
          previousSide: LensSide.below,
        ).side,
        LensSide.below,
      );
    });
  });

  testWidgets('the lens moves clear of a focal point near the top', (
    tester,
  ) async {
    final focal = ValueNotifier<Offset?>(const Offset(200, 60));
    addTearDown(focal.dispose);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 400,
              height: 480,
              child: Stack(
                children: [
                  LensOverlay(
                    focal: focal,
                    contentSize: const Size(400, 480),
                    size: LensSize.large,
                    child: const ColoredBox(color: Colors.red),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );

    Rect lensRect() {
      final positioned = tester.widget<Positioned>(
        find.descendant(
          of: find.byType(LensOverlay),
          matching: find.byType(Positioned),
        ),
      );
      return Rect.fromLTWH(
        positioned.left!,
        positioned.top!,
        LensSize.large.diameter,
        LensSize.large.diameter,
      );
    }

    expect(lensRect().contains(const Offset(200, 60)), isFalse);
    expect(lensRect().top, 100);
    expect(
      tester.widget<MagnifierLens>(find.byType(MagnifierLens)).focalPoint,
      const Offset(200, 60),
    );

    // Drag to the bottom: the lens moves back above the finger.
    focal.value = const Offset(200, 420);
    await tester.pump();
    expect(lensRect().contains(const Offset(200, 420)), isFalse);
    expect(lensRect().top, 172);
    expect(
      tester.widget<MagnifierLens>(find.byType(MagnifierLens)).focalPoint,
      const Offset(200, 420),
    );
  });

  // #203: the readout is an annotation of the lens, not magnified
  // content — it renders from the focal, hides when the builder
  // declines, and stays out of the photo surface's semantics
  // exclusion (a release preview is information, not decoration).
  testWidgets('the readout tracks the focal and survives semantics exclusion', (
    tester,
  ) async {
    final focal = ValueNotifier<Offset?>(null);
    addTearDown(focal.dispose);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 400,
              height: 300,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  LensOverlay(
                    focal: focal,
                    contentSize: const Size(400, 300),
                    size: LensSize.medium,
                    excludeSemantics: true,
                    readoutBuilder: (focal) =>
                        focal.dx < 200 ? const LensReadout(label: '9') : null,
                    child: const ColoredBox(color: Colors.red),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );

    // No focal, no readout.
    expect(find.byType(LensReadout), findsNothing);

    focal.value = const Offset(100, 150);
    await tester.pump();
    expect(find.byType(LensReadout), findsOneWidget);
    // The photo surface excluded the lens's decoration; the readout
    // stays in the semantics tree.
    expect(find.bySemanticsLabel('9'), findsOneWidget);
    // The readout renders inside the lens's rect.
    final lensRect = tester.getRect(find.byType(MagnifierLens));
    final readoutRect = tester.getRect(find.byType(LensReadout));
    expect(lensRect.contains(readoutRect.center), isTrue);

    // The builder declined: hidden again.
    focal.value = const Offset(250, 150);
    await tester.pump();
    expect(find.byType(LensReadout), findsNothing);
  });
}
