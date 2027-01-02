import 'dart:async' show unawaited;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_symbols_icons/material_symbols_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../db/repository.dart';
import '../domain/equipment.dart';
import '../l10n/app_localizations.dart';
import 'equipment_screen.dart';
import 'new_session_screen.dart';
import 'relative_time.dart';
import 'session_controller.dart';
import 'session_stats_view.dart';
import 'session_title.dart';
import 'settings_controller.dart';
import 'settings_screen.dart';
import 'stats_screen.dart';
import 'system_insets.dart';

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
    final l10n = AppLocalizations.of(context)!;
    final profiles =
        ref.watch(equipmentProfilesProvider).value ??
        const <EquipmentProfile>[];
    final summariesAsync = ref.watch(sessionSummariesProvider);
    final summaries = summariesAsync.value ?? <SessionSummary>[];

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('Upshot', style: TextStyle(fontWeight: FontWeight.bold)),
            // Only once the history has actually loaded, and only
            // when there is a session to speak of — an empty history
            // is the empty-state card's story to tell, and a loading
            // stream must not flash "no sessions" at a shooter who
            // has some.
            if (summariesAsync.hasValue && summaries.isNotEmpty)
              Text(
                key: const ValueKey('home-last-session-subtitle'),
                lastSessionLabel(l10n, summaries.first.date),
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
          ],
        ),
        actions: [
          IconButton(
            key: const ValueKey('open-settings'),
            tooltip: l10n.settingsTooltip,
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
        padding: withSystemBottomInset(context, const EdgeInsets.all(16)),
        children: [
          _ActionCard(
            tapKey: const ValueKey('home-new-session'),
            icon: Symbols.target_rounded,
            title: l10n.newSessionTitle,
            subtitle: l10n.newSessionSubtitle,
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
                    title: l10n.equipmentTitle,
                    subtitle: profiles.isEmpty
                        ? l10n.equipmentEmpty
                        : l10n.profileCount(profiles.length),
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
                    icon: Symbols.bar_chart_4_bars_rounded,
                    title: l10n.statsTitle,
                    subtitle: summaries.isEmpty
                        ? l10n.statsEmpty
                        : l10n.sessionCount(summaries.length),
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
          Text(l10n.historyTitle, style: theme.textTheme.titleMedium),
          ..._historyTiles(context, ref),
        ],
      ),
    );
  }

  List<Widget> _historyTiles(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context)!;
    final summariesAsync = ref.watch(sessionSummariesProvider);
    final summaries = summariesAsync.value ?? <SessionSummary>[];
    if (summaries.isEmpty) {
      return [
        // The first-run hint (#109): one sentence tying the action
        // cards above to the empty history below — no tour, no
        // wizard. Only while the list has actually loaded (never a
        // flash for a shooter whose history is on its way in), only
        // until dismissed (sticky, a persisted flag) or until the
        // first session retires it — the empty state is the hint's
        // natural trigger.
        if (summariesAsync.hasValue &&
            !(ref.watch(settingsProvider).value?.firstRunHintDismissed ??
                false))
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Container(
              key: const ValueKey('first-run-hint'),
              padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
              decoration: BoxDecoration(
                color: theme.colorScheme.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          l10n.firstRunHintTitle,
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.bold,
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          l10n.firstRunHint,
                          style: theme.textTheme.bodyMedium?.apply(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                        const SizedBox(height: 12),
                        FilledButton.icon(
                          key: const ValueKey('first-run-hint-action'),
                          onPressed: () => Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (context) => const NewSessionScreen(),
                            ),
                          ),
                          icon: const Icon(Symbols.arrow_forward_rounded),
                          label: Text(l10n.firstRunHintAction),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton(
                    key: const ValueKey('first-run-hint-dismiss'),
                    tooltip: l10n.close,
                    icon: Icon(
                      Symbols.close_rounded,
                      size: 20,
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                    onPressed: () => unawaited(
                      ref.read(settingsProvider.notifier).dismissFirstRunHint(),
                    ),
                  ),
                ],
              ),
            ),
          ),
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Card(
            elevation: 0,
            margin: EdgeInsets.zero,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: BorderSide(
                color: theme.colorScheme.outlineVariant.withValues(alpha: 0.3),
              ),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    l10n.noSessions,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    l10n.emptyHistorySubtitle,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.outline,
                    ),
                  ),
                ],
              ),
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
              label: l10n.deleteSession,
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
            title: Text(
              sessionTitle(
                l10n,
                roundName: summary.roundName,
                freeDistanceM: summary.freeDistanceM,
                freeFaceName: summary.freeFaceName,
              ),
            ),
            subtitle: Text(
              '${_formatDate(context, summary.date)} · '
              // A blank bale's history row counts arrows, not
              // points (#193).
              '${summary.blankBale ? l10n.arrowsShort(summary.arrowCount) : l10n.pointsShort(summary.total)}'
              '${summary.hasXRing && !summary.blankBale ? ' · X ${summary.xCount}' : ''}',
            ),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                _historyStatus(context, summary),
                PopupMenuButton<String>(
                  key: ValueKey('history-menu-${summary.id}'),
                  onSelected: (value) =>
                      _onHistoryMenuSelected(context, ref, value, summary),
                  itemBuilder: (context) => [
                    PopupMenuItem(
                      value: 'stats',
                      child: Text(l10n.groupingStats),
                    ),
                    PopupMenuItem(value: 'delete', child: Text(l10n.delete)),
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

  /// History status: ended sessions are final and show their
  /// completed-end progress (#164); naturally complete rounds get
  /// the check; unfinished declared rounds show their
  /// scored-vs-declared progress (a round that never left practice
  /// says so); free practice — which declares no arrow count — is
  /// never flagged as incomplete.
  Widget _historyStatus(BuildContext context, SessionSummary summary) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context)!;
    if (summary.ended) {
      return Text(
        summary.totalEnds != null
            ? l10n.historyEndedProgress(
                summary.completedEndCount,
                summary.totalEnds!,
              )
            : l10n.historyEnded,
        style: theme.textTheme.labelMedium?.apply(
          color: theme.colorScheme.onSurfaceVariant,
        ),
      );
    }
    if (summary.isComplete) {
      return const Icon(Symbols.check_circle_rounded);
    }
    if (summary.roundArrowCount == null) {
      return Text(
        l10n.historyResume,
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
          summary.scoringStarted
              ? l10n.historyIncomplete
              : l10n.historyPracticeOnly,
          style: theme.textTheme.labelSmall?.apply(
            color: theme.colorScheme.outline,
          ),
        ),
        Text(
          l10n.historyProgress(summary.arrowCount, summary.roundArrowCount!),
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
    final l10n = AppLocalizations.of(context)!;
    return await showDialog<bool>(
          context: context,
          builder: (dialogContext) => AlertDialog(
            title: Text(l10n.deleteDialogTitle),
            content: Text(
              l10n.deleteDialogBody(
                sessionTitle(
                  l10n,
                  roundName: summary.roundName,
                  freeDistanceM: summary.freeDistanceM,
                  freeFaceName: summary.freeFaceName,
                ),
              ),
            ),
            actions: [
              TextButton(
                key: const ValueKey('delete-cancel'),
                onPressed: () => Navigator.of(dialogContext).pop(false),
                child: Text(l10n.cancel),
              ),
              FilledButton(
                key: const ValueKey('delete-confirm'),
                onPressed: () => Navigator.of(dialogContext).pop(true),
                child: Text(l10n.delete),
              ),
            ],
          ),
        ) ??
        false;
  }

  /// `1 Jan 14:32` in the active locale — the month abbreviation is
  /// the only localized part.
  static String _formatDate(BuildContext context, DateTime date) => DateFormat(
    'd MMM HH:mm',
    Localizations.localeOf(context).toString(),
  ).format(date);
}

/// One home-screen action: icon, title, subtitle, tap. The primary
/// card takes center stage with floating material elevation and distinct styling.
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
      elevation: primary ? 4 : 2,
      color: primary
          ? theme.colorScheme.primaryContainer
          : theme.colorScheme.surfaceContainerLow,
      child: InkWell(
        key: tapKey,
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Padding(
          padding: EdgeInsets.all(primary ? 22 : 18),
          child: Row(
            children: [
              Container(
                padding: EdgeInsets.all(primary ? 12 : 10),
                decoration: BoxDecoration(
                  color: primary
                      ? theme.colorScheme.primary.withValues(alpha: 0.15)
                      : theme.colorScheme.surfaceContainer,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  icon,
                  size: primary ? 30 : 24,
                  color: primary
                      ? theme.colorScheme.primary
                      : theme.colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // The non-primary cards are half-width; a single long
                    // word ("Equipment") must scale down rather
                    // than break mid-word.
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: AlignmentDirectional.centerStart,
                      child: Text(
                        title,
                        maxLines: 1,
                        softWrap: false,
                        style:
                            (primary
                                    ? theme.textTheme.titleLarge
                                    : theme.textTheme.titleMedium)
                                ?.copyWith(
                                  fontWeight: FontWeight.bold,
                                  color: primary
                                      ? theme.colorScheme.onPrimaryContainer
                                      : theme.colorScheme.onSurface,
                                ),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: primary
                            ? theme.colorScheme.onPrimaryContainer.withValues(
                                alpha: 0.8,
                              )
                            : theme.colorScheme.outline,
                      ),
                    ),
                  ],
                ),
              ),
              if (primary) ...[
                const SizedBox(width: 8),
                Icon(
                  Symbols.arrow_forward_rounded,
                  size: 20,
                  color: theme.colorScheme.onPrimaryContainer,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
