import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:upshot/domain/session_reflection.dart';
import 'package:upshot/l10n/delegates.dart';
import 'package:upshot/ui/session_controller.dart';
import 'package:upshot/ui/session_reflection_screen.dart';

import 'fake_repository.dart';

void main() {
  testWidgets(
    'SessionReflectionScreen displays reflection form and updates selections',
    (tester) async {
      final repo = FakeSessionRepository();

      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: appLocalizationDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: SessionReflectionScreen(sessionId: 's1', repository: repo),
        ),
      );

      await tester.pumpAndSettle();

      // Verify screen title and section titles are visible
      expect(find.text('Session Reflection'), findsOneWidget);
      expect(find.textContaining('Exhausted'), findsOneWidget);

      // Tap Exhausted
      await tester.tap(find.textContaining('Exhausted'));
      await tester.pumpAndSettle();

      // Tap a focus chip
      await tester.tap(find.text('Technique'));
      await tester.pumpAndSettle();

      // Save
      await tester.tap(find.byIcon(Icons.check).first);
      await tester.pumpAndSettle();

      // Verify reflection saved in repo
      final saved = await repo.loadSessionReflection('s1');
      expect(saved, isNotNull);
      expect(saved!.fitness, ReflectionFitness.exhausted);
      expect(saved.mainFocus, ReflectionFocus.technique);
    },
  );

  testWidgets(
    'SessionReflectionCard displays Add reflection button when empty, and low-profile card opening summary sheet when saved',
    (tester) async {
      final repo = FakeSessionRepository();

      await tester.pumpWidget(
        ProviderScope(
          overrides: [repositoryProvider.overrideWithValue(repo)],
          child: MaterialApp(
            localizationsDelegates: appLocalizationDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: const Scaffold(body: SessionReflectionCard(sessionId: 's1')),
          ),
        ),
      );

      await tester.pumpAndSettle();

      // Initially no reflection exists -> shows "Add reflection"
      expect(find.text('Add reflection'), findsOneWidget);

      // Save a reflection in repo
      await repo.saveSessionReflection(
        SessionReflection(
          sessionId: 's1',
          feeling: ReflectionFeeling.great,
          fitness: ReflectionFitness.high,
          mainFocus: ReflectionFocus.technique,
          focusDetails: 'Release practice',
          progress: ReflectionProgress.yes,
          whatWentWell: 'Smooth expansion',
          notes: 'Good session overall',
          createdAt: DateTime.now(),
          modifiedAt: DateTime.now(),
        ),
      );

      await tester.pumpAndSettle();

      // Low profile card is visible
      expect(find.text('Session Reflection'), findsOneWidget);
      expect(
        find.text('Edit reflection'),
        findsNothing,
      ); // Inside sheet initially

      // Tap low profile card to open summary bottom sheet
      await tester.tap(find.text('Session Reflection'));
      await tester.pumpAndSettle();

      // Summary sheet content & Edit reflection button visible
      expect(find.text('Edit reflection'), findsOneWidget);
      expect(find.text('Progress: Yes'), findsOneWidget);
      expect(find.text('Smooth expansion'), findsOneWidget);
      expect(find.text('Good session overall'), findsOneWidget);

      // Tapping "Edit reflection" pops up the reflection screen
      await tester.tap(find.text('Edit reflection'));
      await tester.pumpAndSettle();
      expect(find.text('All text fields are optional.'), findsOneWidget);
    },
  );

  testWidgets('a failed reflection load offers retry instead of a spinner', (
    tester,
  ) async {
    final repo = FakeSessionRepository()..failLoadReflection = true;

    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: appLocalizationDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: SessionReflectionScreen(sessionId: 's1', repository: repo),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Could not load the reflection.'), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsNothing);

    repo.failLoadReflection = false;
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();

    expect(find.text('All text fields are optional.'), findsOneWidget);
  });

  testWidgets('the card surfaces a load failure instead of Add reflection', (
    tester,
  ) async {
    final repo = FakeSessionRepository()..failLoadReflection = true;

    await tester.pumpWidget(
      ProviderScope(
        overrides: [repositoryProvider.overrideWithValue(repo)],
        child: MaterialApp(
          localizationsDelegates: appLocalizationDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const Scaffold(body: SessionReflectionCard(sessionId: 's1')),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Could not load the reflection.'), findsOneWidget);
    expect(find.text('Add reflection'), findsNothing);

    repo.failLoadReflection = false;
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();

    expect(find.text('Add reflection'), findsOneWidget);
  });

  testWidgets('a failed save keeps the form open with an error', (
    tester,
  ) async {
    final repo = FakeSessionRepository()..failSaveReflection = true;

    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: appLocalizationDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: SessionReflectionScreen(sessionId: 's1', repository: repo),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.check).first);
    await tester.pumpAndSettle();

    expect(find.text('Could not save the reflection.'), findsOneWidget);
    expect(find.text('All text fields are optional.'), findsOneWidget);
  });
}
