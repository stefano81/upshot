import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../domain/scoring_session.dart';
import '../domain/stats.dart';
import '../l10n/app_localizations.dart';
import 'session_replay_view.dart';
import 'settings_controller.dart';
import 'units.dart';

/// Per-session grouping stats, in on-face centimeters: the whole
/// session and each end. Reachable from the summary view, from
/// history (complete sessions reopen in the summary) and from the
/// live session's menu.
class SessionStatsScreen extends ConsumerWidget {
  const SessionStatsScreen({super.key, required this.session});

  final ScoringSession session;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context)!;
    final face = session.face;
    final stats = session.stats;
    final group = sessionGroupStats(session);
    final overall = group.overall;

    return Scaffold(
      appBar: AppBar(title: Text(session.title)),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text(
              [
                l10n.pointsShort(stats.total),
                // X only where the face has a ring (122/80 cm — #17).
                if (face.hasXRing) l10n.xCountShort(stats.xCount),
                l10n.avgShort(stats.average.toStringAsFixed(1)),
                l10n.arrowsShort(stats.arrowCount),
              ].join(' · '),
              style: theme.textTheme.titleMedium,
            ),
            // The setup the session was shot with, beyond the
            // profile name (#10).
            if (session.equipment != null) ...[
              if (equipmentSummary(
                    session.equipment!.specs,
                    ref.watch(settingsProvider).value?.unitSystem ??
                        UnitSystem.imperial,
                  )
                  case final setup?)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(
                    l10n.withEquipmentSetup(session.equipment!.name, setup),
                    style: theme.textTheme.bodySmall?.apply(
                      color: theme.colorScheme.outline,
                    ),
                  ),
                ),
            ],
            const SizedBox(height: 16),
            Text(l10n.groupingWholeSession, style: theme.textTheme.titleSmall),
            const SizedBox(height: 4),
            if (overall == null)
              Text(
                l10n.needPositions,
                style: theme.textTheme.bodySmall?.apply(
                  color: theme.colorScheme.outline,
                ),
              )
            else ...[
              _StatRow(
                label: l10n.medianRadius,
                value: '${_cm(overall.medianRadius * face.radiusCm)} cm',
              ),
              _StatRow(
                label: l10n.meanRadius,
                value: '${_cm(overall.meanRadius * face.radiusCm)} cm',
              ),
              _StatRow(
                label: l10n.extremeSpread,
                value: '${_cm(overall.extremeSpread * face.radiusCm)} cm',
              ),
              _StatRow(
                label: l10n.groupCenter,
                value: _describeOffset(
                  l10n,
                  overall.centroidX * face.radiusCm,
                  overall.centroidY * face.radiusCm,
                ),
              ),
            ],
            if (overall != null) ...[
              const SizedBox(height: 8),
              FilledButton.tonal(
                key: const ValueKey('open-replay'),
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (context) => SessionReplayScreen(session: session),
                  ),
                ),
                child: Text(l10n.replaySession),
              ),
            ],
            const SizedBox(height: 16),
            Text(l10n.perEnd, style: theme.textTheme.titleSmall),
            const SizedBox(height: 4),
            for (final (index, endStats) in group.perEnd.indexed)
              _EndStatRow(
                endIndex: index,
                score: session.completedEnds[index].total,
                stats: endStats,
                radiusCm: face.radiusCm,
              ),
          ],
        ),
      ),
    );
  }
}

String _cm(double value) => value.toStringAsFixed(1);

/// Face-normalized y grows downward (the tap keeps the screen
/// convention), so a positive offset is *low* on the face.
String _describeOffset(AppLocalizations l10n, double dxCm, double dyCm) {
  String axis(double value, String positive, String negative) =>
      value.abs() < 0.1 ? '' : (value > 0 ? positive : negative);
  final parts = [
    axis(dxCm, l10n.offsetRight(_cm(dxCm)), l10n.offsetLeft(_cm(dxCm.abs()))),
    axis(dyCm, l10n.offsetLow(_cm(dyCm)), l10n.offsetHigh(_cm(dyCm.abs()))),
  ].where((part) => part.isNotEmpty).toList();
  return parts.isEmpty ? l10n.onCenter : parts.join(' · ');
}

class _StatRow extends StatelessWidget {
  const _StatRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: theme.textTheme.bodyMedium?.apply(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          Text(value, style: theme.textTheme.bodyMedium),
        ],
      ),
    );
  }
}

/// One end's entry: number and score on the first line, the
/// grouping facts on the second — a quiet dash when the end lacks
/// positions (manual-only ends stay visible).
class _EndStatRow extends StatelessWidget {
  const _EndStatRow({
    required this.endIndex,
    required this.score,
    required this.stats,
    required this.radiusCm,
  });

  final int endIndex;
  final int score;
  final GroupStats? stats;
  final double radiusCm;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final endStats = stats;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                AppLocalizations.of(context)!.endLabel(endIndex + 1),
                style: theme.textTheme.bodySmall,
              ),
              const Spacer(),
              Text(
                AppLocalizations.of(context)!.pointsShort(score),
                style: theme.textTheme.bodySmall?.apply(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
          Text(
            endStats == null
                ? '—'
                : AppLocalizations.of(context)!.endMedianSpread(
                    _cm(endStats.medianRadius * radiusCm),
                    _cm(endStats.extremeSpread * radiusCm),
                  ),
            style: theme.textTheme.bodySmall?.apply(
              color: theme.colorScheme.outline,
            ),
          ),
        ],
      ),
    );
  }
}
