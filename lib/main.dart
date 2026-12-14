import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'ui/new_session_screen.dart';
import 'ui/scoring_screen.dart';
import 'ui/session_controller.dart';

void main() {
  runApp(const ProviderScope(child: ArcheryScorerApp()));
}

class ArcheryScorerApp extends StatelessWidget {
  const ArcheryScorerApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Archery Scorer',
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

/// The app's only navigation: start screen when no session is active,
/// scoring screen while one runs.
class _Home extends ConsumerWidget {
  const _Home();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(sessionProvider);
    return session == null ? const NewSessionScreen() : const ScoringScreen();
  }
}
