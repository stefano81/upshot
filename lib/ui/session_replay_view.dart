import 'dart:math' as math;

import 'package:material_symbols_icons/material_symbols_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../domain/holes.dart';
import '../domain/scoring_session.dart';
import '../domain/stats.dart';
import '../l10n/app_localizations.dart';
import 'target_face_view.dart';

/// Over-time replay of a session's scoring arrows (phase (b) of
/// the per-session stats): play or scrub through the timeline
/// arrow by arrow, watch impacts accumulate on the face with the
/// evolving group circle and centroids, and read the end-by-end
/// median-grouping trend as the timeline advances — fatigue,
/// drift and tightening all show up here.
class SessionReplayScreen extends StatefulWidget {
  const SessionReplayScreen({super.key, required this.session});

  final ScoringSession session;

  @override
  State<SessionReplayScreen> createState() => _SessionReplayScreenState();
}

class _SessionReplayScreenState extends State<SessionReplayScreen>
    with SingleTickerProviderStateMixin {
  /// Playback pace: one arrow every 600 ms.
  static const _millisPerArrow = 600;

  late final AnimationController _controller;

  ScoringSession get _session => widget.session;

  int get _arrowCount => _session.arrows.length;

  int get _arrowsPerEnd => _session.arrowsPerEnd;

  /// How many arrows the timeline currently shows.
  int get _shownArrows => (_controller.value * _arrowCount).round();

  /// The end the last shown arrow belongs to.
  int get _endIndex =>
      _shownArrows == 0 ? 0 : (_shownArrows - 1) ~/ _arrowsPerEnd;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: Duration(
        milliseconds: _millisPerArrow * math.max(1, _arrowCount),
      ),
    )..addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _togglePlay() {
    if (_controller.isAnimating) {
      _controller.stop();
    } else if (_controller.value >= 1.0) {
      // Finished: play again from the start.
      _controller.forward(from: 0);
    } else {
      _controller.forward();
    }
  }

  /// Jumps the timeline to show a whole end (chart taps).
  void _seekToEnd(int endIndex) {
    final arrows = ((endIndex + 1) * _arrowsPerEnd)
        .clamp(0, _arrowCount)
        .toInt();
    setState(() {
      _controller.stop();
      _controller.value = _arrowCount == 0 ? 0 : arrows / _arrowCount;
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context)!;
    final arrows = _session.arrows;
    final shown = _shownArrows;
    final endStart = _endIndex * _arrowsPerEnd;

    // The same reading as live scoring: earlier ends dim, the end
    // in progress bright.
    final knownHoles = [
      for (final arrow in arrows.take(endStart))
        if (arrow.hasPosition)
          ArrowHole(
            spot: arrow.spot,
            x: arrow.x!,
            y: arrow.y!,
            value: arrow.value,
            isX: arrow.isX,
          ),
    ];
    final currentEnd = arrows.skip(endStart).take(shown - endStart).toList();
    final cumulative = groupStats([
      for (final arrow in arrows.take(shown))
        if (arrow.hasPosition) arrow,
    ]);
    final endStats = groupStats(currentEnd);
    final face = _session.face;

    GroupOverlay? overlay;
    if (cumulative != null) {
      overlay = GroupOverlay(
        centroidX: cumulative.centroidX,
        centroidY: cumulative.centroidY,
        radius: cumulative.medianRadius,
        endCentroidX: endStats?.centroidX,
        endCentroidY: endStats?.centroidY,
        color: theme.colorScheme.primary,
        endColor: theme.colorScheme.tertiary,
      );
    }

    // Ceiling: a partial final end still gets a trend slot.
    final endCount = math.max(
      1,
      (_arrowCount + _arrowsPerEnd - 1) ~/ _arrowsPerEnd,
    );
    final medianCm = <double?>[
      for (var i = 0; i < endCount; i++)
        groupStats(
          arrows.sublist(
            i * _arrowsPerEnd,
            math.min((i + 1) * _arrowsPerEnd, _arrowCount),
          ),
        )?.medianRadius,
    ];
    final currentEndScore = currentEnd.fold(
      0,
      (sum, arrow) => sum + arrow.value,
    );

    return Scaffold(
      appBar: AppBar(title: Text(_session.title)),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: TargetFaceView(
                  face: face,
                  currentArrows: currentEnd,
                  knownHoles: knownHoles,
                  onArrow: (_, _, _, _, _, _) {},
                  groupOverlay: overlay,
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Text(
                [
                  l10n.replayArrows(shown, _arrowCount),
                  l10n.endLabel(_endIndex + 1),
                  if (currentEnd.isNotEmpty) l10n.pointsShort(currentEndScore),
                  if (endStats != null)
                    l10n.replayMedian(
                      (endStats.medianRadius * face.radiusCm).toStringAsFixed(
                        1,
                      ),
                    ),
                ].join(' · '),
                style: theme.textTheme.bodySmall?.apply(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
              child: Semantics(
                label: l10n.trendSemantics,
                child: _TrendChart(
                  values: medianCm,
                  currentEnd: _endIndex,
                  color: theme.colorScheme.primary,
                  surface: theme.colorScheme.surface,
                  onSeekEnd: _seekToEnd,
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 0, 16, 8),
              child: Row(
                children: [
                  IconButton(
                    key: const ValueKey('replay-toggle'),
                    tooltip: _controller.isAnimating ? l10n.pause : l10n.play,
                    icon: Icon(
                      _controller.isAnimating
                          ? Symbols.pause_rounded
                          : Symbols.play_arrow_rounded,
                    ),
                    onPressed: _togglePlay,
                  ),
                  Expanded(
                    child: Semantics(
                      label: l10n.replayPosition,
                      child: Slider(
                        key: const ValueKey('replay-scrubber'),
                        value: _controller.value,
                        onChanged: (value) =>
                            setState(() => _controller.value = value),
                        onChangeStart: (_) => _controller.stop(),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// End-by-end median grouping (cm), one series, one axis (dataviz):
/// 2px line through consecutive ends that have positions, 8px dots,
/// the current end emphasized with a surface ring; tapping seeks.
/// Ends without positions stay as gaps — their dot is simply
/// missing, the line breaks.
class _TrendChart extends StatelessWidget {
  const _TrendChart({
    required this.values,
    required this.currentEnd,
    required this.color,
    required this.surface,
    required this.onSeekEnd,
  });

  /// One entry per end: the median radius in face-normalized units
  /// (the caller converts to cm for labels), null for ends without
  /// positions.
  final List<double?> values;

  final int currentEnd;
  final Color color;
  final Color surface;
  final void Function(int endIndex) onSeekEnd;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      key: const ValueKey('replay-trend'),
      height: 56,
      width: double.infinity,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapUp: (details) {
          final count = values.length;
          if (count < 2) {
            onSeekEnd(0);
            return;
          }
          const padding = 8.0;
          final usable = (context.size?.width ?? 0) - 2 * padding;
          if (usable <= 0) return;
          final fraction = ((details.localPosition.dx - padding) / usable)
              .clamp(0.0, 1.0);
          onSeekEnd((fraction * (count - 1)).round());
        },
        child: CustomPaint(
          painter: _TrendPainter(
            values: values,
            currentEnd: currentEnd,
            color: color,
            surface: surface,
          ),
        ),
      ),
    );
  }
}

class _TrendPainter extends CustomPainter {
  const _TrendPainter({
    required this.values,
    required this.currentEnd,
    required this.color,
    required this.surface,
  });

  final List<double?> values;
  final int currentEnd;
  final Color color;
  final Color surface;

  static const _padding = 8.0;

  @override
  void paint(Canvas canvas, Size size) {
    final present = [for (final value in values) ?value];
    if (present.isEmpty) return;
    final maxValue = present.reduce(math.max);
    final usable = Size(size.width - 2 * _padding, size.height - 2 * _padding);

    Offset? pointAt(int index) {
      final value = values[index];
      if (value == null) return null;
      final t = values.length == 1 ? 0.5 : index / (values.length - 1);
      return Offset(
        _padding + t * usable.width,
        _padding + (1 - value / maxValue) * usable.height,
      );
    }

    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..color = color;
    Offset? previous;
    final path = Path();
    for (var i = 0; i < values.length; i++) {
      final point = pointAt(i);
      if (point == null) {
        previous = null;
        continue;
      }
      if (previous != null) {
        path.lineTo(point.dx, point.dy);
      } else {
        path.moveTo(point.dx, point.dy);
      }
      previous = point;
    }
    canvas.drawPath(path, line);

    for (var i = 0; i < values.length; i++) {
      final point = pointAt(i);
      if (point == null) continue;
      if (i == currentEnd) {
        // Emphasized: 8px marker with a 2px surface ring.
        canvas.drawCircle(point, 6, Paint()..color = surface);
        canvas.drawCircle(point, 4, Paint()..color = color);
      } else {
        canvas.drawCircle(point, 3, Paint()..color = color);
      }
    }
  }

  @override
  bool shouldRepaint(_TrendPainter oldDelegate) =>
      oldDelegate.values != values ||
      oldDelegate.currentEnd != currentEnd ||
      oldDelegate.color != color ||
      oldDelegate.surface != surface;
}
