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
}
