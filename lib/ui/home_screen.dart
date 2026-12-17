import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_symbols_icons/material_symbols_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../db/repository.dart';
import '../domain/equipment.dart';
import 'equipment_screen.dart';
import 'new_session_screen.dart';
import 'session_controller.dart';
import 'session_stats_view.dart';
import 'settings_screen.dart';
import 'stats_screen.dart';

/// The landing screen when no session is active (#13): primary
/// actions as cards — new session first, equipment and stats
/// beside it — with the session history below for one-tap resume,
/// review and delete. The setup details (equipment picker, rounds,
/// free practice) live one screen deeper, on NewSessionScreen.
class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final profiles =
        ref.watch(equipmentProfilesProvider).value ??
        const <EquipmentProfile>[];
    final summaries =
        ref.watch(sessionSummariesProvider).value ?? <SessionSummary>[];

    return Scaffold(
      appBar: AppBar(
        title: const Text('Upshot'),
        actions: [
          IconButton(
            key: const ValueKey('open-settings'),
            tooltip: 'Settings',
            icon: const Icon(Symbols.settings_rounded),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (context) => const SettingsScreen(),
              ),
            ),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _ActionCard(
            tapKey: const ValueKey('home-new-session'),
            icon: Symbols.add_rounded,
            title: 'New session',
            subtitle: 'Rounds and free practice',
            primary: true,
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (context) => const NewSessionScreen(),
              ),
            ),
          ),
          const SizedBox(height: 12),
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: _ActionCard(
                    tapKey: const ValueKey('home-manage-equipment'),
                    icon: Symbols.inventory_2_rounded,
                    title: 'Equipment',
                    subtitle: profiles.isEmpty
                        ? 'Nothing set up yet'
                        : '${profiles.length} profile${profiles.length == 1 ? '' : 's'}',
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (context) => const EquipmentScreen(),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _ActionCard(
                    tapKey: const ValueKey('home-stats'),
                    icon: Symbols.insights_rounded,
                    title: 'Stats',
                    subtitle: summaries.isEmpty
                        ? 'No scored sessions'
                        : '${summaries.length} session${summaries.length == 1 ? '' : 's'}',
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (context) => const StatsScreen(),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          Text('History', style: theme.textTheme.titleMedium),
          ..._historyTiles(context, ref),
        ],
      ),
    );
  }

  List<Widget> _historyTiles(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final summaries =
        ref.watch(sessionSummariesProvider).value ?? <SessionSummary>[];
    if (summaries.isEmpty) {
      return [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Text(
            'No sessions yet',
            style: theme.textTheme.bodySmall?.apply(
              color: theme.colorScheme.outline,
            ),
          ),
        ),
      ];
    }
    return [
      for (final summary in summaries)
        Dismissible(
          key: ValueKey('history-dismiss-${summary.id}'),
          direction: DismissDirection.endToStart,
          background: Container(
            alignment: Alignment.centerRight,
            padding: const EdgeInsets.only(right: 16),
            color: theme.colorScheme.errorContainer,
            child: Semantics(
              label: 'Delete session',
              child: Icon(
                Symbols.delete_rounded,
                color: theme.colorScheme.onErrorContainer,
              ),
            ),
          ),
          confirmDismiss: (_) => _confirmDelete(context, summary),
          onDismissed: (_) =>
              ref.read(sessionProvider.notifier).deleteSession(summary.id),
          child: ListTile(
            key: ValueKey('history-${summary.id}'),
            contentPadding: EdgeInsets.zero,
            title: Text(summary.title),
            subtitle: Text(
              '${_formatDate(summary.date)} · '
              '${summary.total} pts'
              '${summary.hasXRing ? ' · X ${summary.xCount}' : ''}',
            ),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                _historyStatus(context, summary),
                PopupMenuButton<String>(
                  key: ValueKey('history-menu-${summary.id}'),
                  onSelected: (value) =>
                      _onHistoryMenuSelected(context, ref, value, summary),
                  itemBuilder: (context) => const [
                    PopupMenuItem(
                      value: 'stats',
                      child: Text('Grouping stats'),
                    ),
                    PopupMenuItem(value: 'delete', child: Text('Delete')),
                  ],
                ),
              ],
            ),
            onTap: () =>
                ref.read(sessionProvider.notifier).openSession(summary.id),
          ),
        ),
    ];
  }

  /// The row menu: the same delete the swipe offers (visible now,
  /// not only discoverable by swiping), and grouping stats without
  /// having to resume an unfinished session first.
  Future<void> _onHistoryMenuSelected(
    BuildContext context,
    WidgetRef ref,
    String value,
    SessionSummary summary,
  ) async {
    if (value == 'delete') {
      if (await _confirmDelete(context, summary)) {
        await ref.read(sessionProvider.notifier).deleteSession(summary.id);
      }
    } else if (value == 'stats') {
      final session = await ref
          .read(repositoryProvider)
          .loadSession(summary.id);
      if (session != null && context.mounted) {
        await Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (context) => SessionStatsScreen(session: session),
          ),
        );
      }
    }
  }

  /// History status, three-way: complete rounds get the check,
  /// unfinished declared rounds show their scored-vs-declared
  /// progress (a round that never left practice says so), and free
  /// practice — which declares no arrow count — is never flagged as
  /// incomplete.
  Widget _historyStatus(BuildContext context, SessionSummary summary) {
    final theme = Theme.of(context);
    if (summary.isComplete) {
      return const Icon(Symbols.check_circle_rounded);
    }
    if (summary.roundArrowCount == null) {
      return Text(
        'resume',
        style: theme.textTheme.labelMedium?.apply(
          color: theme.colorScheme.primary,
        ),
      );
    }
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Text(
          summary.scoringStarted ? 'Incomplete' : 'Practice only',
          style: theme.textTheme.labelSmall?.apply(
            color: theme.colorScheme.outline,
          ),
        ),
        Text(
          '${summary.arrowCount}/${summary.roundArrowCount} arrows',
          style: theme.textTheme.labelMedium?.apply(
            color: theme.colorScheme.error,
          ),
        ),
      ],
    );
  }

  /// Deleting is irreversible — there is no sync trash to restore
  /// from — so a swipe asks before it commits.
  Future<bool> _confirmDelete(
    BuildContext context,
    SessionSummary summary,
  ) async {
    return await showDialog<bool>(
          context: context,
          builder: (dialogContext) => AlertDialog(
            title: const Text('Delete session?'),
            content: Text(
              '"${summary.title}" will be removed for good, photos '
              'included.',
            ),
            actions: [
              TextButton(
                key: const ValueKey('delete-cancel'),
                onPressed: () => Navigator.of(dialogContext).pop(false),
                child: const Text('Cancel'),
              ),
              FilledButton(
                key: const ValueKey('delete-confirm'),
                onPressed: () => Navigator.of(dialogContext).pop(true),
                child: const Text('Delete'),
              ),
            ],
          ),
        ) ??
        false;
  }

  static const List<String> _months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];

  static String _formatDate(DateTime date) =>
      '${date.day} ${_months[date.month - 1]} '
      '${date.hour.toString().padLeft(2, '0')}:'
      '${date.minute.toString().padLeft(2, '0')}';
}

/// One home-screen action: icon, title, subtitle, tap. The primary
/// card renders larger.
class _ActionCard extends StatelessWidget {
  const _ActionCard({
    required this.tapKey,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.primary = false,
  });

  final Key tapKey;
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final bool primary;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      margin: EdgeInsets.zero,
      child: InkWell(
        key: tapKey,
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Padding(
          padding: EdgeInsets.all(primary ? 20 : 16),
          child: Row(
            children: [
              Icon(
                icon,
                size: primary ? 32 : 24,
                color: theme.colorScheme.primary,
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: primary
                          ? theme.textTheme.titleLarge
                          : theme.textTheme.titleMedium,
                    ),
                    Text(
                      subtitle,
                      style: theme.textTheme.bodySmall?.apply(
                        color: theme.colorScheme.outline,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
