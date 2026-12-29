/// #139: the plain-language photo-scoring help, with the algorithm
/// names kept in a secondary technical section.
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:upshot/l10n/delegates.dart';
import 'package:upshot/ui/photo_scoring_help.dart';

void main() {
  testWidgets('help explains the stages before the algorithms', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: appLocalizationDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: Builder(
            builder: (context) => FilledButton(
              onPressed: () => showPhotoScoringHelp(context),
              child: const Text('open help'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('open help'));
    await tester.pumpAndSettle();

    expect(find.text('Photo scoring help'), findsOneWidget);
    expect(find.textContaining('Photo scoring is optional'), findsOneWidget);
    expect(find.text('Face alignment'), findsOneWidget);
    expect(find.text('Impact detection'), findsOneWidget);
    expect(find.text('Manual paths'), findsOneWidget);
    expect(find.textContaining('Hybrid (default)'), findsNothing);

    await tester.ensureVisible(
      find.byKey(const ValueKey('photo-help-technical')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('photo-help-technical')));
    await tester.pumpAndSettle();

    expect(find.textContaining('Hybrid (default)'), findsOneWidget);
    expect(find.textContaining('Peak:'), findsOneWidget);
    expect(find.textContaining('Holes:'), findsOneWidget);
    expect(find.textContaining('AI:'), findsOneWidget);
    // The calibration mode descriptions retired with the picker —
    // the engines are the technical section's whole content now.
    expect(find.textContaining('Contour:'), findsNothing);
    expect(find.textContaining('Neural:'), findsNothing);
  });
}
