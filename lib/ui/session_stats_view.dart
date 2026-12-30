import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../domain/scoring_session.dart';
import '../domain/stats.dart';
import '../l10n/app_localizations.dart';
import 'impact_density_view.dart';
import 'impact_marker.dart';
import 'session_reflection_screen.dart';
import 'session_replay_view.dart';
import 'session_title.dart';
import 'settings_controller.dart';
import 'target_face_view.dart';
import 'units.dart';

/// The face section's views (#78): the familiar markers, the
/// per-spot grouping circles, or the kernel density field.
enum _FaceView { points, grouping, density }

/// Per-session grouping stats, in on-face centimeters: the whole
/// session and each end. Reachable from the summary view, from
/// history (complete sessions reopen in the summary) and from the
/// live session's menu.
class SessionStatsScreen extends ConsumerStatefulWidget {
  const SessionStatsScreen({super.key, required this.session});

  final ScoringSession session;

  @override
  ConsumerState<SessionStatsScreen> createState() => _SessionStatsScreenState();
}

class _SessionStatsScreenState extends ConsumerState<SessionStatsScreen> {
  /// The face section's selected view (#78); points by default —
  /// the familiar reading first, the density one deliberate tap
  /// away.
  _FaceView _view = _FaceView.points;

  @override
  Widget build(BuildContext context) {
    final session = widget.session;
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context)!;
    final face = session.face;
    final stats = session.stats;
    final group = sessionGroupStats(session);
    final settings = ref.watch(settingsProvider).value;
    final markerDiameterMm = impactMarkerDiameterFor(
      session.equipment?.specs?.arrow,
      fallback:
          settings?.impactMarkerDiameterMm ?? defaultImpactMarkerDiameterMm,
    );
    final multiSegment =
        session.round != null && session.round!.segments.length > 1;
    final multiSpot = face.spotCount > 1;
    // On multi-spot faces the whole-session group is per spot (#56):
    // the cross-spot spread is face layout, not shooting.
    final overall = group.overall;
    final anyOverallGroup = multiSpot
        ? group.overallBySpot.any((spotGroup) => spotGroup != null)
        : overall != null;

    // The face section's data (#78): every positioned scoring arrow,
    // per spot. Position-less sessions keep the explainer below.
    final positioned = [
      for (final arrow in session.arrows)
        if (arrow.hasPosition) arrow,
    ];
    final perSpot = [
      for (var spot = 0; spot < face.spotCount; spot++)
        [
          for (final arrow in positioned)
            if (arrow.spot == spot) arrow,
        ],
    ];

    return Scaffold(
      appBar: AppBar(
        title: FittedBox(
          fit: BoxFit.scaleDown,
          alignment: AlignmentDirectional.centerStart,
          child: Text(
            sessionAppBarTitleFor(l10n, session),
            maxLines: 1,
            softWrap: false,
          ),
        ),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text(
              // A blank bale has no points line (#193): arrows and
              // the whole-session extreme spread are the readout.
              session.face.blankBale
                  ? [
                      l10n.arrowsShort(stats.arrowCount),
                      if (group.overall != null)
                        l10n.statSpreadCm(
                          (group.overall!.extremeSpread * face.radiusCm)
                              .toStringAsFixed(1),
                        ),
                    ].join(' · ')
                  : [
                      l10n.pointsShort(stats.total),
                      // X only where the session's ruleset has the
                      // ring — the face's own, or the shooter's
                      // override.
                      if (session.hasXRing) l10n.xCountShort(stats.xCount),
                      l10n.avgShort(stats.average.toStringAsFixed(1)),
                      l10n.arrowsShort(stats.arrowCount),
                    ].join(' · '),
              style: theme.textTheme.titleMedium,
            ),
            if (multiSegment) ...[
              const SizedBox(height: 16),
              for (var i = 0; i < session.round!.segments.length; i++)
                _SegmentStatsSection(session: session, index: i),
            ],
            // The setup the session was shot with, beyond the
            // profile name (#10).
            if (session.equipment != null) ...[
              if (equipmentSummary(
                    session.equipment!.specs,
                    settings?.unitSystem ?? UnitSystem.imperial,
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
            SessionReflectionCard(sessionId: session.id),
            const SizedBox(height: 16),
            // The face section (#78): the impacts, three ways to read
            // them. Points is the familiar marker face; grouping the
            // per-spot circles; density the kernel field on a
            // neutralized face. The stat rows below stay beside it —
            // the numbers companion to every view.
            if (!multiSegment && positioned.isNotEmpty) ...[
              SegmentedButton<_FaceView>(
                key: const ValueKey('stats-face-view'),
                segments: [
                  ButtonSegment(
                    value: _FaceView.points,
                    label: Text(l10n.faceViewPoints),
                  ),
                  ButtonSegment(
                    value: _FaceView.grouping,
                    label: Text(l10n.faceViewGrouping),
                  ),
                  ButtonSegment(
                    value: _FaceView.density,
                    label: Text(l10n.faceViewDensity),
                  ),
                ],
                selected: {_view},
                onSelectionChanged: (selection) =>
                    setState(() => _view = selection.first),
              ),
              const SizedBox(height: 8),
              SizedBox(
                height: 320,
                child: switch (_view) {
                  _FaceView.points => TargetFaceView(
                    face: face,
                    currentArrows: positioned,
                    knownHoles: const [],
                    markerDiameterMm: markerDiameterMm,
                    onArrow: (_, _, _, _, _, _) {},
                  ),
                  _FaceView.grouping => TargetFaceView(
                    face: face,
                    currentArrows: positioned,
                    knownHoles: const [],
                    markerDiameterMm: markerDiameterMm,
                    onArrow: (_, _, _, _, _, _) {},
                    groupOverlay: GroupOverlay(
                      spots: [
                        for (
                          var spot = 0;
                          spot < group.overallBySpot.length;
                          spot++
                        )
                          if (group.overallBySpot[spot] != null)
                            GroupSpotOverlay(
                              spot: spot,
                              centroidX: group.overallBySpot[spot]!.centroidX,
                              centroidY: group.overallBySpot[spot]!.centroidY,
                              radius: group.overallBySpot[spot]!.medianRadius,
                            ),
                      ],
                      color: theme.colorScheme.primary,
                      endColor: theme.colorScheme.tertiary,
                    ),
                  ),
                  _FaceView.density => ImpactDensityView(
                    face: face,
                    spots: perSpot,
                    markerDiameterMm: markerDiameterMm,
                  ),
                },
              ),
            ],
            if (!multiSegment) ...[
              const SizedBox(height: 16),
              Text(
                l10n.groupingWholeSession,
                style: theme.textTheme.titleSmall,
              ),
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
                      builder: (context) => SessionReplayScreen(
                        session: session,
                        markerDiameterMm: markerDiameterMm,
                      ),
                    ),
                  ),
                  child: Text(l10n.replaySession),
                ),
              ],
            ],
            const SizedBox(height: 16),
            Text(l10n.perEnd, style: theme.textTheme.titleSmall),
            const SizedBox(height: 4),
            for (final (index, endGroups) in group.perEnd.indexed)
              _EndStatRow(
                endIndex: index,
                score: session.completedEnds[index].total,
                groups: endGroups,
                radiusCm: session.faceForEnd(index).radiusCm,
                multiSpot: session.faceForEnd(index).spotCount > 1,
              ),
          ],
        ),
      ),
    );
  }
}

/// One segment's score line in a multi-segment session summary
/// (#27): its own face, distance, and stats.
class _SegmentStatsSection extends StatelessWidget {
  const _SegmentStatsSection({required this.session, required this.index});

  final ScoringSession session;
  final int index;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final segment = session.round!.segments[index];
    final stats = session.statsForSegment(index);
    return Padding(
      key: ValueKey('segment-stats-$index'),
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '${segment.face.name} · ${segment.distanceM.toInt()} m',
            style: theme.textTheme.titleSmall,
          ),
          const SizedBox(height: 4),
          Text(
            [
              l10n.pointsShort(stats.total),
              if (session.hasXRingForSegment(index))
                l10n.xCountShort(stats.xCount),
              l10n.avgShort(stats.average.toStringAsFixed(1)),
              l10n.arrowsShort(stats.arrowCount),
            ].join(' · '),
            style: theme.textTheme.bodyMedium,
          ),
        ],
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
