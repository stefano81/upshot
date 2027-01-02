import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../domain/density.dart';
import '../domain/scoring_session.dart';
import '../domain/session.dart';
import '../domain/stats.dart';
import '../domain/target_face.dart';
import '../l10n/app_localizations.dart';
import 'impact_density_view.dart';
import 'session_controller.dart';
import 'settings_controller.dart';
import 'system_insets.dart';
import 'units.dart';

/// Cross-session statistics: overview tiles, average-per-arrow trends
/// by distance, and equipment comparison.
///
/// Chart rules (dataviz): single series everywhere — identity is
/// carried by text labels, marks use the theme's single accent hue,
/// values sit at mark tips, one axis, no legends needed.
class StatsScreen extends ConsumerWidget {
  const StatsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(allSessionsProvider);
    return Scaffold(
      appBar: AppBar(title: Text(AppLocalizations.of(context)!.statsTitle)),
      body: async.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, _) => Center(child: Text('$error')),
        data: (sessions) => _StatsBody(sessions: sessions),
      ),
    );
  }
}

class _StatsBody extends ConsumerStatefulWidget {
  const _StatsBody({required this.sessions});

  final List<ScoringSession> sessions;

  @override
  ConsumerState<_StatsBody> createState() => _StatsBodyState();
}

class _StatsBodyState extends ConsumerState<_StatsBody> {
  /// The impact-pattern grouping (#78 phase 2): face & distance by
  /// default — the same-sight-mark reading; by face merges every
  /// distance one face was shot at.
  FaceAggregateGrouping _grouping = FaceAggregateGrouping.faceAndDistance;

  @override
  Widget build(BuildContext context) {
    final sessions = widget.sessions;
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context)!;
    // Blank-bale sessions (#193) carry positions, not scores — they
    // never enter the scoring aggregates (averages, trends,
    // equipment comparison); their arrows are tuning data.
    final scored = sessions
        .where(
          (session) => !session.face.blankBale && session.stats.arrowCount > 0,
        )
        .toList();
    // Over every session, not just scored ones: practice photos
    // are recognition runs too (#20 — the rate measures the
    // recognizer, not the archer).
    final recognition = engineAccuracy(sessions);
    if (scored.isEmpty && recognition.isEmpty) {
      return Center(
        child: Text(
          l10n.statsNoSessions,
          style: theme.textTheme.bodySmall?.apply(
            color: theme.colorScheme.outline,
          ),
        ),
      );
    }

    final trends = distanceTrends(scored);
    final equipment = equipmentComparison(scored);
    final arrowCount = scored.fold(
      0,
      (sum, session) => sum + session.stats.arrowCount,
    );
    final total = scored.fold(0, (sum, session) => sum + session.stats.total);

    return ListView(
      padding: withSystemBottomInset(context, const EdgeInsets.all(16)),
      children: [
        if (scored.isNotEmpty) ...[
          Row(
            children: [
              _StatTile(label: l10n.statSessions, value: '${scored.length}'),
              const SizedBox(width: 8),
              _StatTile(label: l10n.statArrows, value: '$arrowCount'),
              const SizedBox(width: 8),
              _StatTile(
                label: l10n.statAvgArrow,
                value: (total / arrowCount).toStringAsFixed(1),
              ),
            ],
          ),
          const SizedBox(height: 24),
          Text(l10n.avgByDistance, style: theme.textTheme.titleMedium),
          const SizedBox(height: 8),
          for (final trend in trends)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: _TrendRow(trend: trend),
            ),
          ..._impactPatternsSection(
            context,
            scored,
            _grouping,
            (grouping) => setState(() => _grouping = grouping),
          ),
          if (equipment.isNotEmpty) ...[
            const SizedBox(height: 12),
            Text(l10n.equipmentTitle, style: theme.textTheme.titleMedium),
            const SizedBox(height: 8),
            for (final usage in equipment)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: _BarRow(
                  label: usage.name,
                  value: usage.average,
                  // The setup each row was shot with, so differences
                  // between rows (and between configurations of one
                  // profile) are visible at a glance (#10).
                  caption: _equipmentCaption(
                    l10n,
                    usage,
                    ref.watch(settingsProvider).value?.unitSystem ??
                        UnitSystem.imperial,
                  ),
                  footer: l10n.avgPerArrow(usage.average.toStringAsFixed(1)),
                ),
              ),
          ],
        ],
        if (recognition.isNotEmpty) ...[
          const SizedBox(height: 12),
          Text(l10n.recognitionAccuracy, style: theme.textTheme.titleMedium),
          const SizedBox(height: 8),
          for (final row in recognition)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: _BarRow(
                label: l10n.engineFaceLabel(
                  _engineNames[row.engine] ?? row.engine,
                  _faceSizeLabel(row.diameterCm),
                ),
                value: row.keptRate,
                maxValue: 1,
                caption: l10n.percentKept((row.keptRate * 100).round()),
                footer: l10n.keptCorrected(row.recognized, row.corrected),
              ),
            ),
          // Engines with no recorded arrows stay visible as empty
          // rows — the comparison this section exists for.
          for (final name in _unusedEngineNames(recognition))
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: _BarRow(
                label: name,
                value: 0,
                maxValue: 1,
                caption: '',
                footer: l10n.noArrowsYet,
              ),
            ),
        ],
      ],
    );
  }
}

/// The impact-pattern section (#78 phase 2): one aggregate card per
/// grouping — the cross-session density face with its per-spot
/// numbers, the persistent-bias reading.
List<Widget> _impactPatternsSection(
  BuildContext context,
  List<ScoringSession> sessions,
  FaceAggregateGrouping grouping,
  void Function(FaceAggregateGrouping) onGroupingChanged,
) {
  final theme = Theme.of(context);
  final l10n = AppLocalizations.of(context)!;
  final aggregates = faceAggregates(sessions, grouping: grouping);
  if (aggregates.isEmpty) return const [];
  return [
    const SizedBox(height: 12),
    Text(l10n.impactPatterns, style: theme.textTheme.titleMedium),
    const SizedBox(height: 8),
    SegmentedButton<FaceAggregateGrouping>(
      key: const ValueKey('impact-grouping'),
      segments: [
        ButtonSegment(
          value: FaceAggregateGrouping.faceAndDistance,
          label: Text(l10n.impactGroupByFaceDistance),
        ),
        ButtonSegment(
          value: FaceAggregateGrouping.face,
          label: Text(l10n.impactGroupByFace),
        ),
      ],
      selected: {grouping},
      onSelectionChanged: (selection) => onGroupingChanged(selection.first),
    ),
    const SizedBox(height: 8),
    for (final aggregate in aggregates)
      Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: _ImpactPatternCard(aggregate: aggregate),
      ),
  ];
}

/// One aggregate: the density faces over the grouped sessions'
/// arrows with the per-spot numbers beneath — the bias shown and
/// quantified. With enough arrows to split (#78 phase 3), the card
/// shows the drift: first and second halves side by side at one
/// shared normalization, so a tighter half never reads as hotter.
class _ImpactPatternCard extends StatelessWidget {
  const _ImpactPatternCard({required this.aggregate});

  final FaceAggregate aggregate;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context)!;
    final face = aggregate.face;
    final dateFormat = DateFormat.yMMMd(
      AppLocalizations.of(context)!.localeName,
    );
    final distance = aggregate.distanceM;
    final equipment = aggregate.equipment == null
        ? l10n.untaggedEquipment
        : aggregate.equipment!.name;
    final label = distance == null
        ? '${_faceLabel(l10n, face)} · $equipment'
        : '${_faceLabel(l10n, face)} · ${distance.toInt()} m · $equipment';
    final first = aggregate.firstDate;
    final last = aggregate.sessions.last.startedAt;
    final span = first == null
        ? ''
        : ' · ${dateFormat.format(first)} – ${dateFormat.format(last)}';
    final halves = aggregate.arrowHalves;

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              // The label carries face · distance · equipment and
              // wraps on narrow surfaces; the counts stay put.
              Expanded(child: Text(label, style: theme.textTheme.titleMedium)),
              const SizedBox(width: 8),
              Text(
                '${l10n.sessionCount(aggregate.sessions.length)} · '
                '${l10n.arrowsShort(aggregate.positionedCount)}',
                style: theme.textTheme.bodySmall?.apply(
                  color: theme.colorScheme.outline,
                ),
              ),
            ],
          ),
          if (span.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Text(
                span.substring(3),
                style: theme.textTheme.bodySmall?.apply(
                  color: theme.colorScheme.outline,
                ),
              ),
            ),
          const SizedBox(height: 8),
          if (halves == null) ...[
            // Nothing to split (a single positioned arrow, or none
            // beyond one): the plain aggregate face.
            SizedBox(
              height: 320,
              child: ImpactDensityView(
                face: face,
                spots: aggregate.arrowsBySpot,
              ),
            ),
            for (var spot = 0; spot < face.spotCount; spot++)
              _spotRow(context, aggregate.arrowsBySpot, spot),
          ] else
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: _halfColumn(
                    context,
                    l10n.impactFirstHalf,
                    halves.early,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _halfColumn(
                    context,
                    l10n.impactSecondHalf,
                    halves.late,
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }

  /// One drift half: caption, the density face at the shared scale,
  /// the half's per-spot numbers.
  Widget _halfColumn(
    BuildContext context,
    String caption,
    List<List<ScoredArrow>> spots,
  ) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          caption,
          style: theme.textTheme.labelMedium?.apply(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 4),
        SizedBox(
          height: 340,
          child: ImpactDensityView(
            face: aggregate.face,
            spots: spots,
            densityClip: _pooledClip,
          ),
        ),
        for (var spot = 0; spot < aggregate.face.spotCount; spot++)
          _spotRow(context, spots, spot),
      ],
    );
  }

  /// The shared normalization of the drift halves: the max of every
  /// field's own clip — one scale so the halves compare honestly.
  double? get _pooledClip {
    final halves = aggregate.arrowHalves;
    if (halves == null) return null;
    var pooled = 0.0;
    for (final half in [halves.early, halves.late]) {
      for (final spot in half) {
        final field = spotDensity(spot);
        if (field != null && field.clip > pooled) pooled = field.clip;
      }
    }
    return pooled > 0 ? pooled : null;
  }

  /// The spot's numbers for one arrow set: median radius and center
  /// offset, in on-face centimeters — the bias quantified.
  Widget _spotRow(
    BuildContext context,
    List<List<ScoredArrow>> spots,
    int spot,
  ) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context)!;
    final stats = groupStats(spots[spot]);
    if (stats == null) return const SizedBox.shrink();
    final cm = aggregate.face.radiusCm;

    final prefix = aggregate.face.spotCount > 1
        ? '${l10n.spotLabel(spot + 1)} · '
        : '';
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Text(
        '$prefix${l10n.medianRadius} '
        '${(stats.medianRadius * cm).toStringAsFixed(1)} cm · '
        '${l10n.groupCenter} '
        '${_describeOffset(l10n, stats.centroidX * cm, stats.centroidY * cm)}',
        style: theme.textTheme.bodySmall?.apply(
          color: theme.colorScheme.onSurfaceVariant,
        ),
      ),
    );
  }
}

/// The group center in words: on-center, or the offsets that are
/// past a millimeter — the same reading the session stats give.
String _describeOffset(AppLocalizations l10n, double dxCm, double dyCm) {
  String axis(double value, String positive, String negative) =>
      value.abs() < 0.1 ? '' : (value > 0 ? positive : negative);
  final parts = [
    axis(
      dxCm,
      l10n.offsetRight(dxCm.toStringAsFixed(1)),
      l10n.offsetLeft(dxCm.abs().toStringAsFixed(1)),
    ),
    axis(
      dyCm,
      l10n.offsetLow(dyCm.toStringAsFixed(1)),
      l10n.offsetHigh(dyCm.abs().toStringAsFixed(1)),
    ),
  ].where((part) => part.isNotEmpty).toList();
  return parts.isEmpty ? l10n.onCenter : parts.join(' · ');
}

/// The card's face label: diameter plus spot count on multi-spot
/// faces ('40 cm · 3-spot').
String _faceLabel(AppLocalizations l10n, TargetFace face) {
  final diameter = face.diameterCm % 1 == 0
      ? face.diameterCm.toInt()
      : face.diameterCm;
  return face.spotCount > 1
      ? '$diameter cm · ${l10n.spotCountLabel(face.spotCount)}'
      : '$diameter cm';
}

/// Display names for the recognition engines, matching the settings
/// panel's segmented button; the keys are `RecognitionEngineId.name`
/// values as recorded per arrow.
const _engineNames = {
  'hybrid': 'Hybrid',
  'peak': 'Peak',
  'dartCv': 'Dart',
  'openCv': 'OpenCV',
  'learned': 'AI',
};

/// Display names of engines with no arrows in [rows].
List<String> _unusedEngineNames(List<EngineAccuracy> rows) => [
  for (final entry in _engineNames.entries)
    if (!rows.any((row) => row.engine == entry.key)) entry.value,
];

/// Face diameter as a compact label ('40 cm').
String _faceSizeLabel(double diameterCm) =>
    diameterCm % 1 == 0 ? '${diameterCm.toInt()} cm' : '$diameterCm cm';

/// The bar caption: session count plus the setup those sessions
/// were shot with.
String _equipmentCaption(
  AppLocalizations l10n,
  EquipmentUsage usage,
  UnitSystem units,
) {
  final sessions = l10n.sessionCount(usage.sessionCount);
  final summary = equipmentSummary(usage.specs, units);
  return summary == null ? sessions : '$sessions · $summary';
}

/// Stat tile: label above a semibold value (dataviz "stat tile").
class _StatTile extends StatelessWidget {
  const _StatTile({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: theme.colorScheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: theme.textTheme.bodySmall),
            const SizedBox(height: 2),
            Text(
              value,
              style: theme.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TrendRow extends StatelessWidget {
  const _TrendRow({required this.trend});

  final DistanceTrend trend;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context)!;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                '${trend.distanceM.toInt()} m',
                style: theme.textTheme.titleMedium,
              ),
              const Spacer(),
              Text(
                '${l10n.sessionCount(trend.points.length)} · '
                '${l10n.avgShort(trend.overallAverage.toStringAsFixed(1))}',
                style: theme.textTheme.bodySmall?.apply(
                  color: theme.colorScheme.outline,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          SizedBox(
            height: 48,
            width: double.infinity,
            child: CustomPaint(
              painter: _SparklinePainter(
                values: [for (final point in trend.points) point.average],
                color: theme.colorScheme.primary,
                surface: theme.colorScheme.surface,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Sparkline over a fixed 0..10 domain (points per arrow): 2px line,
/// 8px end dot with a 2px surface ring, per dataviz mark specs.
class _SparklinePainter extends CustomPainter {
  const _SparklinePainter({
    required this.values,
    required this.color,
    required this.surface,
  });

  final List<double> values;
  final Color color;
  final Color surface;

  static const _padding = 8.0;

  @override
  void paint(Canvas canvas, Size size) {
    if (values.isEmpty) return;
    final usable = Size(size.width - 2 * _padding, size.height - 2 * _padding);

    Offset pointAt(int index) {
      final t = values.length == 1 ? 0.5 : index / (values.length - 1);
      return Offset(
        _padding + t * usable.width,
        _padding + (1 - values[index] / 10) * usable.height,
      );
    }

    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..color = color;
    if (values.length > 1) {
      final path = Path()..moveTo(pointAt(0).dx, pointAt(0).dy);
      for (var i = 1; i < values.length; i++) {
        path.lineTo(pointAt(i).dx, pointAt(i).dy);
      }
      canvas.drawPath(path, line);
    }

    // End dot: 4px radius with a 2px surface ring.
    final end = pointAt(values.length - 1);
    canvas.drawCircle(end, 6, Paint()..color = surface);
    canvas.drawCircle(end, 4, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_SparklinePainter oldDelegate) =>
      oldDelegate.values != values ||
      oldDelegate.color != color ||
      oldDelegate.surface != surface;
}

/// Horizontal comparison bar: single hue, 16px thick, 4px rounded
/// data-end, square at the baseline, one value at the tip. The bar
/// domain is [maxValue] — points per arrow for equipment (10), a
/// kept rate for recognition (1).
class _BarRow extends StatelessWidget {
  const _BarRow({
    required this.label,
    required this.value,
    required this.caption,
    required this.footer,
    this.maxValue = 10,
  });

  final String label;
  final double value;
  final String caption;

  /// The line under the bar ('avg 9.0 per arrow', '3 kept · 1
  /// corrected').
  final String footer;
  final double maxValue;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Label and caption share a line when they fit, but the
        // caption wraps to its own run instead of squeezing the
        // label into a mid-word break. The Wrap is full-bleed so
        // `spaceBetween` keeps the caption right-aligned; left to
        // shrink-wrap, it would glue the caption to the label.
        SizedBox(
          width: double.infinity,
          child: Wrap(
            spacing: 8,
            runSpacing: 2,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(label, style: theme.textTheme.bodyLarge),
              if (caption.isNotEmpty)
                Text(
                  caption,
                  style: theme.textTheme.bodySmall?.apply(
                    color: theme.colorScheme.outline,
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 4),
        LayoutBuilder(
          builder: (context, constraints) {
            final fraction = (value / maxValue).clamp(0.0, 1.0);
            return SizedBox(
              height: 16,
              child: Stack(
                children: [
                  Container(
                    width: constraints.maxWidth,
                    decoration: BoxDecoration(
                      color: theme.colorScheme.surfaceContainerHighest,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                  Container(
                    width: constraints.maxWidth * fraction,
                    decoration: BoxDecoration(
                      color: theme.colorScheme.primary,
                      borderRadius: const BorderRadius.horizontal(
                        right: Radius.circular(4),
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        ),
        const SizedBox(height: 2),
        Text(
          footer,
          style: theme.textTheme.bodySmall?.apply(
            color: theme.colorScheme.outline,
          ),
        ),
      ],
    );
  }
}
