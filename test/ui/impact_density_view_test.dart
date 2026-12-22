import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:upshot/domain/rounds.dart';
import 'package:upshot/domain/session.dart';
import 'package:upshot/l10n/delegates.dart';
import 'package:upshot/ui/impact_density_view.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('renders single spot density view without toggle', (
    tester,
  ) async {
    final spots = [
      [
        for (var i = 0; i < 8; i++)
          ScoredArrow(value: 10, spot: 0, x: 0.01 * i, y: 0.01 * i),
      ],
    ];

    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: appLocalizationDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: ImpactDensityView(face: face40Single, spots: spots),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('impact-density-view')), findsOneWidget);
    expect(find.byKey(const ValueKey('density-mode-toggle')), findsNothing);
  });

  testWidgets(
    'renders multi spot density view with Overall and Per spot toggle',
    (tester) async {
      final spots = [
        [
          for (var i = 0; i < 4; i++)
            ScoredArrow(value: 10, spot: 0, x: 0.01 * i, y: 0.0),
        ],
        [
          for (var i = 0; i < 4; i++)
            ScoredArrow(value: 10, spot: 1, x: 0.0, y: 0.01 * i),
        ],
        [
          for (var i = 0; i < 4; i++)
            ScoredArrow(value: 9, spot: 2, x: 0.02 * i, y: 0.02 * i),
        ],
      ];

      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: appLocalizationDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: ImpactDensityView(face: face40Triple, spots: spots),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('impact-density-view')), findsOneWidget);
      expect(find.byKey(const ValueKey('density-mode-toggle')), findsOneWidget);
      expect(find.text('Overall'), findsOneWidget);
      expect(find.text('Per spot'), findsOneWidget);

      // Tap 'Per spot' toggle
      await tester.tap(find.text('Per spot'));
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('impact-density-view')), findsOneWidget);

      // Tap 'Overall' toggle
      await tester.tap(find.text('Overall'));
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('impact-density-view')), findsOneWidget);
    },
  );

  testWidgets('renders overall mode on triangular 3-spot face without error', (
    tester,
  ) async {
    final spots = [
      [
        for (var i = 0; i < 8; i++)
          ScoredArrow(value: 10, spot: 0, x: 0.01 * i, y: 0.0),
      ],
      [
        for (var i = 0; i < 8; i++)
          ScoredArrow(value: 10, spot: 1, x: 0.0, y: 0.01 * i),
      ],
      [
        for (var i = 0; i < 8; i++)
          ScoredArrow(value: 10, spot: 2, x: 0.02 * i, y: 0.02 * i),
      ],
    ];

    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: appLocalizationDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: ImpactDensityView(
            face: face40TripleTriangle,
            spots: spots,
            initialMode: DensityMode.overall,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('impact-density-view')), findsOneWidget);
  });
}
