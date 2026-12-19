import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'l10n/delegates.dart';
import 'ui/app_theme.dart';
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
    // Null overrides (or settings still loading) follow the system
    // locale and theme mode.
    return MaterialApp(
      title: 'Upshot',
      localizationsDelegates: appLocalizationDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      locale: ref.watch(settingsProvider).value?.localeOverride,
      themeMode: ref.watch(settingsProvider).value?.themeMode,
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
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
    // The upload queue's resume point (#44): every app start runs
    // one pass — cheap when idle (consent → enumeration → return),
    // and the checkpointed sidecar state means a kill mid-queue
    // picks up where it left off without duplicates.
    ref.read(uploadQueueProvider).kick();
    final session = ref.watch(sessionProvider);
    return session == null ? const HomeScreen() : const ScoringScreen();
  }
}
