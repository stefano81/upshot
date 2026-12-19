/// The startup splash (lib/ui/splash_screen.dart): the brand
/// moment on cold start — the logo over obsidian, a gold loading
/// bar, a floor it holds before handing off to the app's first
/// screen. Pins what it shows, the floor, and the app-root wiring.
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:upshot/main.dart';
import 'package:upshot/ui/session_controller.dart';
import 'package:upshot/ui/splash_screen.dart';

import 'fake_repository.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('the splash shows the logo and a loading bar', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          splashMinimumDurationProvider.overrideWithValue(Duration.zero),
        ],
        child: const MaterialApp(home: SplashScreen()),
      ),
    );

    expect(find.byType(Image), findsOneWidget);
    expect(find.byType(LinearProgressIndicator), findsOneWidget);
  });

  testWidgets('the floor holds, then the splash hands off', (tester) async {
    var finished = false;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          splashMinimumDurationProvider.overrideWithValue(
            const Duration(milliseconds: 300),
          ),
        ],
        child: MaterialApp(
          home: SplashScreen(onFinished: () => finished = true),
        ),
      ),
    );

    // Halfway through the floor: still up.
    await tester.pump(const Duration(milliseconds: 150));
    expect(finished, isFalse);

    await tester.pumpAndSettle();
    expect(finished, isTrue);
  });

  testWidgets('the app opens on the splash, then reaches home', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          repositoryProvider.overrideWithValue(FakeSessionRepository()),
        ],
        child: const ArcheryScorerApp(),
      ),
    );

    // The real floor (1200 ms) has not elapsed: still the splash.
    expect(find.byType(SplashScreen), findsOneWidget);

    await tester.pumpAndSettle();
    expect(find.byType(SplashScreen), findsNothing);
    expect(find.byKey(const ValueKey('home-new-session')), findsOneWidget);
  });
}
