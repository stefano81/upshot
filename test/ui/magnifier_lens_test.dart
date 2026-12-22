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
}
