import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../domain/scoring_session.dart';
import '../domain/stats.dart';
import 'session_controller.dart';
import 'settings_controller.dart';
import 'units.dart';

/// All stored sessions, for cross-session statistics. Auto-dispose:
/// the list reloads on every visit, so deletions and new sessions
/// are reflected instead of surviving from the first load until an
/// app restart.
final allSessionsProvider = FutureProvider.autoDispose<List<ScoringSession>>((
  ref,
) async {
  return ref.watch(repositoryProvider).loadAllSessions();
});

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
      appBar: AppBar(title: const Text('Stats')),
      body: async.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, _) => Center(child: Text('$error')),
        data: (sessions) => _StatsBody(sessions: sessions),
      ),
    );
  }
}

class _StatsBody extends ConsumerWidget {
  const _StatsBody({required this.sessions});

  final List<ScoringSession> sessions;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final scored = sessions
        .where((session) => session.stats.arrowCount > 0)
        .toList();
    // Over every session, not just scored ones: practice photos
    // are recognition runs too (#20 — the rate measures the
    // recognizer, not the archer).
    final recognition = engineAccuracy(sessions);
    if (scored.isEmpty && recognition.isEmpty) {
      return Center(
        child: Text(
          'No scored sessions yet',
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
      padding: const EdgeInsets.all(16),
      children: [
        if (scored.isNotEmpty) ...[
          Row(
            children: [
              _StatTile(label: 'Sessions', value: '${scored.length}'),
              const SizedBox(width: 8),
              _StatTile(label: 'Arrows', value: '$arrowCount'),
              const SizedBox(width: 8),
              _StatTile(
                label: 'Avg / arrow',
                value: (total / arrowCount).toStringAsFixed(1),
              ),
            ],
          ),
          const SizedBox(height: 24),
          Text(
            'Average per arrow by distance',
            style: theme.textTheme.titleMedium,
          ),
          const SizedBox(height: 8),
          for (final trend in trends)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: _TrendRow(trend: trend),
            ),
          if (equipment.isNotEmpty) ...[
            const SizedBox(height: 12),
            Text('Equipment', style: theme.textTheme.titleMedium),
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
                    usage,
                    ref.watch(settingsProvider).value?.unitSystem ??
                        UnitSystem.imperial,
                  ),
                  footer: 'avg ${usage.average.toStringAsFixed(1)} per arrow',
                ),
              ),
          ],
        ],
        if (recognition.isNotEmpty) ...[
          const SizedBox(height: 12),
          Text('Recognition accuracy', style: theme.textTheme.titleMedium),
          const SizedBox(height: 8),
          for (final row in recognition)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: _BarRow(
                label:
                    '${_engineNames[row.engine] ?? row.engine} · '
                    '${_faceSizeLabel(row.diameterCm)}',
                value: row.keptRate,
                maxValue: 1,
                caption: '${(row.keptRate * 100).round()}% kept',
                footer: '${row.recognized} kept · ${row.corrected} corrected',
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
                footer: 'no arrows yet',
              ),
            ),
        ],
      ],
    );
  }
}

/// Display names for the recognition engines, matching the settings
/// panel's segmented button; the keys are `RecognitionEngineId.name`
/// values as recorded per arrow.
const _engineNames = {'peak': 'Peak', 'dartCv': 'Dart', 'openCv': 'OpenCV'};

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
String _equipmentCaption(EquipmentUsage usage, UnitSystem units) {
  final sessions =
      '${usage.sessionCount} session${usage.sessionCount == 1 ? '' : 's'}';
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
                '${trend.points.length} sessions · '
                'avg ${trend.overallAverage.toStringAsFixed(1)}',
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
        Row(
          children: [
            Expanded(child: Text(label, style: theme.textTheme.bodyLarge)),
            Text(
              caption,
              style: theme.textTheme.bodySmall?.apply(
                color: theme.colorScheme.outline,
              ),
            ),
          ],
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
