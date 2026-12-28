import 'dart:math' as math;

import 'package:material_symbols_icons/material_symbols_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../domain/holes.dart';
import '../domain/scoring_session.dart';
import '../domain/session.dart';
import '../domain/stats.dart';
import '../l10n/app_localizations.dart';
import 'impact_marker.dart';
import 'session_title.dart';
import 'target_face_view.dart';

/// Over-time replay of a session's scoring arrows (phase (b) of
/// the per-session stats): play or scrub through the timeline
/// arrow by arrow, watch impacts accumulate on the face with the
/// evolving group circle and centroids, and read the end-by-end
/// median-grouping trend as the timeline advances — fatigue,
/// drift and tightening all show up here.
class SessionReplayScreen extends StatefulWidget {
  const SessionReplayScreen({
    super.key,
    required this.session,
    this.markerDiameterMm = defaultImpactMarkerDiameterMm,
  });

  final ScoringSession session;

  /// Equivalent arrow-shaft diameter for the replay's impact markers.
  final double markerDiameterMm;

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

  /// The replay's end boundaries: rounds derive them from the
  /// count arithmetic, free practice from its declared ends
  /// (#106) — either way one (start, length) per end in shooting
  /// order, the end in progress included when it has arrows.
  List<({int start, int length})> get _ends {
    final ends = <({int start, int length})>[];
    var start = 0;
    for (final end in _session.completedEnds) {
      ends.add((start: start, length: end.arrows.length));
      start += end.arrows.length;
    }
    final partial = _session.currentEndArrows;
    if (partial.isNotEmpty) {
      ends.add((start: start, length: partial.length));
    }
    return ends;
  }

  /// How many arrows the timeline currently shows.
  int get _shownArrows => (_controller.value * _arrowCount).round();

  /// The end the last shown arrow belongs to.
  int get _endIndex {
    if (_shownArrows == 0) return 0;
    final ends = _ends;
    for (var i = ends.length - 1; i >= 0; i--) {
      if (ends[i].start < _shownArrows) return i;
    }
    return 0;
  }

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
    final ends = _ends;
    final arrows = endIndex < ends.length
        ? (ends[endIndex].start + ends[endIndex].length)
              .clamp(0, _arrowCount)
              .toInt()
        : _arrowCount;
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
    final ends = _ends;
    final endStart = ends.isEmpty ? 0 : ends[_endIndex].start;
    final face = _session.face;
    final spotCount = face.spotCount;
    final multiSpot = spotCount > 1;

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

    // Per-spot groups (#56): on a multi-spot face the cross-spot
    // group is face layout, not shooting. Single-spot faces get
    // exactly the one group they always had.
    List<GroupStats?> groupsBySpot(List<ScoredArrow> of) => [
      for (var spot = 0; spot < spotCount; spot++)
        groupStats([
          for (final arrow in of)
            if (arrow.spot == spot) arrow,
        ]),
    ];
    final cumulativeBySpot = groupsBySpot(arrows.take(shown).toList());
    final endBySpot = groupsBySpot(currentEnd);

    GroupOverlay? overlay;
    final spotOverlays = [
      for (var spot = 0; spot < spotCount; spot++)
        if (cumulativeBySpot[spot] != null)
          GroupSpotOverlay(
            spot: spot,
            centroidX: cumulativeBySpot[spot]!.centroidX,
            centroidY: cumulativeBySpot[spot]!.centroidY,
            radius: cumulativeBySpot[spot]!.medianRadius,
            endCentroidX: endBySpot[spot]?.centroidX,
            endCentroidY: endBySpot[spot]?.centroidY,
          ),
    ];
    if (spotOverlays.isNotEmpty) {
      overlay = GroupOverlay(
        spots: spotOverlays,
        color: theme.colorScheme.primary,
        endColor: theme.colorScheme.tertiary,
      );
    }

    // Ceiling: a partial final end still gets a trend slot.
    final endCount = math.max(1, ends.length);
    List<double?> medianOfEnd(int end) => groupsBySpot(
      arrows.sublist(
        ends[end].start,
        math.min(ends[end].start + ends[end].length, _arrowCount),
      ),
    ).map((group) => group?.medianRadius).toList();

    // One trend series per spot: distinct M3 roles, spots in face
    // order. Single-spot faces keep the one primary line.
    final spotColors = [
      theme.colorScheme.primary,
      theme.colorScheme.tertiary,
      theme.colorScheme.secondary,
    ];
    final series = [
      for (var spot = 0; spot < spotCount; spot++)
        _TrendSeries(
          label: l10n.spotShort(spot + 1),
          color: spotColors[spot % spotColors.length],
          values: [
            for (var end = 0; end < endCount; end++) medianOfEnd(end)[spot],
          ],
        ),
    ];

    final currentEndScore = currentEnd.fold(
      0,
      (sum, arrow) => sum + arrow.value,
    );

    // The readout's grouping number: one median on single-spot
    // faces; per-spot medians ("S1 2.1 · S2 1.8 cm") on multi-spot.
    final String? medianText;
    if (!multiSpot) {
      final endStats = endBySpot.first;
      medianText = endStats == null
          ? null
          : l10n.replayMedian(
              (endStats.medianRadius * face.radiusCm).toStringAsFixed(1),
            );
    } else {
      final parts = [
        for (var spot = 0; spot < spotCount; spot++)
          if (endBySpot[spot] != null)
            '${l10n.spotShort(spot + 1)} ${(endBySpot[spot]!.medianRadius * face.radiusCm).toStringAsFixed(1)}',
      ];
      medianText = parts.isEmpty ? null : '${parts.join(' · ')} cm';
    }

    return Scaffold(
      appBar: AppBar(
        title: FittedBox(
          fit: BoxFit.scaleDown,
          alignment: AlignmentDirectional.centerStart,
          child: Text(
            sessionAppBarTitleFor(l10n, _session),
            maxLines: 1,
            softWrap: false,
          ),
        ),
      ),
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
                  markerDiameterMm: widget.markerDiameterMm,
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
                  ?medianText,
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
                  series: series,
                  currentEnd: _endIndex,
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

/// One trend line: per-end median radii (face-normalized, null for
/// ends without positions on this series' spot) in its color.
class _TrendSeries {
  const _TrendSeries({required this.values, required this.color, this.label});

  final List<double?> values;
  final Color color;

  /// Legend label (the spot's short name); null hides it from the
  /// legend — single-spot faces have nothing to distinguish.
  final String? label;
}

/// End-by-end median grouping (cm), one axis (dataviz): 2px lines
/// through consecutive ends that have positions, 8px dots, the
/// current end emphasized with a surface ring; tapping seeks. One
/// series per spot (#56) — distinct colors and a small legend on
/// multi-spot faces, the single primary line on single-spot ones.
/// Ends without positions stay as gaps — their dot is simply
/// missing, the line breaks.
class _TrendChart extends StatelessWidget {
  const _TrendChart({
    required this.series,
    required this.currentEnd,
    required this.surface,
    required this.onSeekEnd,
  });

  final List<_TrendSeries> series;
  final int currentEnd;
  final Color surface;
  final void Function(int endIndex) onSeekEnd;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final legend = [
      for (final entry in series)
        if (entry.label != null && series.length > 1) entry,
    ];
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (legend.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 2),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                for (var i = 0; i < legend.length; i++) ...[
                  if (i > 0) const SizedBox(width: 12),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 8,
                        height: 8,
                        decoration: BoxDecoration(
                          color: legend[i].color,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 4),
                      Text(
                        legend[i].label!,
                        style: theme.textTheme.labelSmall?.apply(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        SizedBox(
          key: const ValueKey('replay-trend'),
          height: 56,
          width: double.infinity,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapUp: (details) {
              final count = series.first.values.length;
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
                series: series,
                currentEnd: currentEnd,
                surface: surface,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _TrendPainter extends CustomPainter {
  const _TrendPainter({
    required this.series,
    required this.currentEnd,
    required this.surface,
  });

  final List<_TrendSeries> series;
  final int currentEnd;
  final Color surface;

  static const _padding = 8.0;

  @override
  void paint(Canvas canvas, Size size) {
    final present = [
      for (final entry in series)
        for (final value in entry.values) ?value,
    ];
    if (present.isEmpty) return;
    final maxValue = present.reduce(math.max);
    final usable = Size(size.width - 2 * _padding, size.height - 2 * _padding);

    for (final entry in series) {
      final values = entry.values;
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
        ..color = entry.color;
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
          canvas.drawCircle(point, 4, Paint()..color = entry.color);
        } else {
          canvas.drawCircle(point, 3, Paint()..color = entry.color);
        }
      }
    }
  }

  @override
  bool shouldRepaint(_TrendPainter oldDelegate) =>
      oldDelegate.series != series ||
      oldDelegate.currentEnd != currentEnd ||
      oldDelegate.surface != surface;
}
