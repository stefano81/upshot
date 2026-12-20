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
    final multiSpot = face.spotCount > 1;
    // On multi-spot faces the whole-session group is per spot (#56):
    // the cross-spot spread is face layout, not shooting.
    final overall = group.overall;
    final anyOverallGroup = multiSpot
        ? group.overallBySpot.any((spotGroup) => spotGroup != null)
        : overall != null;

    return Scaffold(
      appBar: AppBar(title: Text(session.title)),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text(
              [
                l10n.pointsShort(stats.total),
                // X only where the session's ruleset has the ring —
                // the face's own, or the shooter's override.
                if (session.hasXRing) l10n.xCountShort(stats.xCount),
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
            if (!anyOverallGroup)
              Text(
                l10n.needPositions,
                style: theme.textTheme.bodySmall?.apply(
                  color: theme.colorScheme.outline,
                ),
              )
            else if (!multiSpot) ...[
              _OverallStatRows(stats: overall!, radiusCm: face.radiusCm),
            ] else ...[
              // One block per spot, in face order.
              for (var spot = 0; spot < group.overallBySpot.length; spot++)
                if (group.overallBySpot[spot] != null) ...[
                  Text(
                    l10n.spotLabel(spot + 1),
                    style: theme.textTheme.bodyMedium?.apply(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  _OverallStatRows(
                    stats: group.overallBySpot[spot]!,
                    radiusCm: face.radiusCm,
                  ),
                  const SizedBox(height: 8),
                ],
            ],
            if (anyOverallGroup) ...[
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
            for (final (index, endGroups) in group.perEnd.indexed)
              _EndStatRow(
                endIndex: index,
                score: session.completedEnds[index].total,
                groups: endGroups,
                radiusCm: face.radiusCm,
                multiSpot: multiSpot,
              ),
          ],
        ),
      ),
    );
  }
}

/// The four grouping facts for one group, in centimeters.
class _OverallStatRows extends StatelessWidget {
  const _OverallStatRows({required this.stats, required this.radiusCm});

  final GroupStats stats;
  final double radiusCm;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return Column(
      children: [
        _StatRow(
          label: l10n.medianRadius,
          value: '${_cm(stats.medianRadius * radiusCm)} cm',
        ),
        _StatRow(
          label: l10n.meanRadius,
          value: '${_cm(stats.meanRadius * radiusCm)} cm',
        ),
        _StatRow(
          label: l10n.extremeSpread,
          value: '${_cm(stats.extremeSpread * radiusCm)} cm',
        ),
        _StatRow(
          label: l10n.groupCenter,
          value: _describeOffset(
            l10n,
            stats.centroidX * radiusCm,
            stats.centroidY * radiusCm,
          ),
        ),
      ],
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
/// positions (manual-only ends stay visible). On multi-spot faces
/// (#56) the second line fans out to one line per spot that has a
/// group, each labeled with its spot.
class _EndStatRow extends StatelessWidget {
  const _EndStatRow({
    required this.endIndex,
    required this.score,
    required this.groups,
    required this.radiusCm,
    required this.multiSpot,
  });

  final int endIndex;
  final int score;
  final EndGroupStats groups;
  final double radiusCm;
  final bool multiSpot;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context)!;
    final outline = theme.textTheme.bodySmall?.apply(
      color: theme.colorScheme.outline,
    );
    String lineFor(GroupStats stats) => l10n.endMedianSpread(
      _cm(stats.medianRadius * radiusCm),
      _cm(stats.extremeSpread * radiusCm),
    );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                l10n.endLabel(endIndex + 1),
                style: theme.textTheme.bodySmall,
              ),
              const Spacer(),
              Text(
                l10n.pointsShort(score),
                style: theme.textTheme.bodySmall?.apply(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
          if (!multiSpot)
            Text(
              groups.single == null ? '—' : lineFor(groups.single!),
              style: outline,
            )
          else ...[
            // One line per spot with a group; a manual-only end
            // keeps the quiet dash.
            if (!groups.bySpot.any((spotGroup) => spotGroup != null))
              Text('—', style: outline)
            else
              for (var spot = 0; spot < groups.bySpot.length; spot++)
                if (groups.bySpot[spot] != null)
                  Text(
                    '${l10n.spotLabel(spot + 1)} · ${lineFor(groups.bySpot[spot]!)}',
                    style: outline,
                  ),
          ],
        ],
      ),
    );
  }
}
