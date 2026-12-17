import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'l10n/app_localizations.dart';
import 'ui/home_screen.dart';
import 'ui/scoring_screen.dart';
import 'ui/session_controller.dart';
import 'ui/settings_controller.dart';

void main() {
  runApp(const ProviderScope(child: ArcheryScorerApp()));
}

class ArcheryScorerApp extends ConsumerWidget {
  const ArcheryScorerApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Null languageCode (or settings still loading) follows the
    // system locale.
    final languageCode = ref.watch(settingsProvider).value?.languageCode;
    return MaterialApp(
      title: 'Upshot',
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      locale: languageCode == null ? null : Locale(languageCode),
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF3E7C3A)),
      ),
      darkTheme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF3E7C3A),
          brightness: Brightness.dark,
        ),
      ),
      home: const _Home(),
    );
  }
}

/// The app's only navigation: home screen when no session is
/// active, scoring screen while one runs.
class _Home extends ConsumerWidget {
  const _Home();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(sessionProvider);
    return session == null ? const HomeScreen() : const ScoringScreen();
  }
}
