/// The density view of a session's impacts: hexagonal binning (hexbin) grid
/// over the target face's concentric lines (lines only, no fill color).
/// Hex cells grade from white to app theme gold in dark mode, and from
/// app theme gold to black in light mode, with transparency increasing
/// for cells far away.
library;

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import '../domain/density.dart';
import '../domain/session.dart';
import '../domain/target_face.dart';
import '../l10n/app_localizations.dart';
import 'app_theme.dart';
import 'target_face_view.dart';

/// Density mode selection for multi-target faces.
enum DensityMode {
  overall,
  perSpot,
}

class ImpactDensityView extends StatefulWidget {
  const ImpactDensityView({
    super.key,
    required this.face,
    required this.spots,
    this.densityClip,
    this.initialMode = DensityMode.overall,
  });

  final TargetFace face;

  /// The session's positioned arrows, one list per spot in face
  /// order — spot-local, face-normalized, all of them.
  final List<List<ScoredArrow>> spots;

  /// A shared normalization point for comparable fields: null
  /// normalizes each spot at its own percentile; a value makes
  /// two views comparable.
  final double? densityClip;

  /// Initial mode when spotCount > 1.
  final DensityMode initialMode;

  @override
  State<ImpactDensityView> createState() => _ImpactDensityViewState();
}

class _ImpactDensityViewState extends State<ImpactDensityView> {
  late DensityMode _mode;

  @override
  void initState() {
    super.initState();
    _mode = widget.initialMode;
  }

  /// Get the active target face and spots for the current mode.
  (TargetFace, List<List<ScoredArrow>>) get _displayData {
    if (widget.face.spotCount > 1 && _mode == DensityMode.overall) {
      final pooled = [
        for (final spotArrows in widget.spots) ...spotArrows,
      ];
      return (widget.face.copyWith(spotCount: 1), [pooled]);
    }
    return (widget.face, widget.spots);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context)!;
    final brightness = Theme.brightnessOf(context);
    final (displayFace, displaySpots) = _displayData;
    final multiSpot = widget.face.spotCount > 1;

    // Pre-calculate density fields per spot
    final fields = [
      for (final spotArrows in displaySpots)
        spotDensity(spotArrows, clip: widget.densityClip),
    ];

    final painterWidget = CustomPaint(
      key: const ValueKey('impact-density-view'),
      size: Size.infinite,
      painter: _HexDensityPainter(
        face: displayFace,
        fields: fields,
        spots: displaySpots,
        brightness: brightness,
        outline: theme.colorScheme.outlineVariant,
        label: theme.textTheme.labelSmall?.apply(
          color: theme.colorScheme.onSurfaceVariant,
        ) ?? const TextStyle(fontSize: 11),
      ),
    );

    if (!multiSpot) {
      return Semantics(
        label: l10n.densitySemantics,
        child: painterWidget,
      );
    }

    return Semantics(
      label: l10n.densitySemantics,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: SegmentedButton<DensityMode>(
              key: const ValueKey('density-mode-toggle'),
              segments: [
                ButtonSegment<DensityMode>(
                  value: DensityMode.overall,
                  label: Text(l10n.densityModeOverall),
                ),
                ButtonSegment<DensityMode>(
                  value: DensityMode.perSpot,
                  label: Text(l10n.densityModePerSpot),
                ),
              ],
              selected: {_mode},
              onSelectionChanged: (selection) {
                setState(() {
                  _mode = selection.first;
                });
              },
            ),
          ),
          Expanded(child: painterWidget),
        ],
      ),
    );
  }
}

class _HexDensityPainter extends CustomPainter {
  const _HexDensityPainter({
    required this.face,
    required this.fields,
    required this.spots,
    required this.brightness,
    required this.outline,
    required this.label,
  });

  final TargetFace face;
  final List<DensityField?> fields;
  final List<List<ScoredArrow>> spots;
  final Brightness brightness;
  final Color outline;
  final TextStyle label;

  @override
  void paint(Canvas canvas, Size size) {
    final layout = SpotLayout.of(size, face);
    for (var spot = 0; spot < layout.centers.length; spot++) {
      final center = layout.centers[spot];
      _paintTargetFaceLines(canvas, center, layout.radius);

      final field = spot < fields.length ? fields[spot] : null;
      if (field != null) {
        _paintHexDensity(canvas, center, layout.radius, field);
      } else if (spot < spots.length) {
        // Small-n fallback: points
        for (final arrow in spots[spot]) {
          if (!arrow.hasPosition) continue;
          final at =
              center +
              Offset(arrow.x! * layout.radius, arrow.y! * layout.radius);
          canvas.drawCircle(at, 3.5, Paint()..color = outline);
        }
      }
      _paintCount(canvas, center, layout.radius, spot);
    }
  }

  /// Target face background represented by lines only, not by color.
  void _paintTargetFaceLines(Canvas canvas, Offset center, double radius) {
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2
        ..color = outline,
    );
    for (var zone = face.zoneCount - 1; zone >= 0; zone--) {
      final outer = radius * (zone + 1) / face.zoneCount;
      canvas.drawCircle(
        center,
        outer,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1
          ..color = outline,
      );
    }
    if (face.hasXRing) {
      canvas.drawCircle(
        center,
        radius * face.xRingZoneFraction / face.zoneCount,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1
          ..color = outline.withOpacity(0.7),
      );
    }
  }

  /// Paints the hexagonal binning grid (hexbin) gradient.
  void _paintHexDensity(
    Canvas canvas,
    Offset center,
    double radius,
    DensityField field,
  ) {
    final hexR = radius * 0.075; // Hex cell radius
    final hWidth = math.sqrt(3) * hexR;
    final dx = hWidth;
    final dy = 1.5 * hexR;

    final numCols = (2.0 / dx * radius).ceil() + 3;
    final numRows = (2.0 / dy * radius).ceil() + 3;

    final isDark = brightness == Brightness.dark;
    final fillPaint = Paint()..style = PaintingStyle.fill;
    final strokePaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.8
      ..color = isDark ? brandGold.withOpacity(0.3) : Colors.black26;

    for (var row = -numRows; row <= numRows; row++) {
      for (var col = -numCols; col <= numCols; col++) {
        final xOffset = (row % 2 != 0) ? hWidth / 2 : 0.0;
        final hx = center.dx + col * dx + xOffset;
        final hy = center.dy + row * dy;

        final dxCenter = hx - center.dx;
        final dyCenter = hy - center.dy;
        if (dxCenter * dxCenter + dyCenter * dyCenter >
            (radius + hexR) * (radius + hexR)) {
          continue;
        }

        final nx = dxCenter / radius;
        final ny = dyCenter / radius;
        if (nx < -1.1 || nx > 1.1 || ny < -1.1 || ny > 1.1) continue;

        final density = field.at(nx, ny).clamp(0.0, 1.0);
        if (density < 0.02) continue; // Cells far away are completely transparent

        final t = math.pow(density, 0.75).toDouble();
        // Light mode: gold to black (low to high density)
        // Dark mode: white to gold (low to high density)
        final cellColor = isDark
            ? Color.lerp(Colors.white, brandGold, t)!
            : Color.lerp(brandGold, brandBlack, t)!;
        final alpha = (255 * (0.2 + 0.75 * t)).round().clamp(0, 255);

        fillPaint.color = cellColor.withAlpha(alpha);

        final path = _hexPath(hx, hy, hexR);
        canvas.drawPath(path, fillPaint);
        canvas.drawPath(path, strokePaint);
      }
    }
  }

  Path _hexPath(double cx, double cy, double R) {
    final path = Path();
    for (var i = 0; i < 6; i++) {
      final angle = i * math.pi / 3 - math.pi / 6;
      final x = cx + R * math.cos(angle);
      final y = cy + R * math.sin(angle);
      if (i == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
    }
    path.close();
    return path;
  }

  void _paintCount(Canvas canvas, Offset center, double radius, int spot) {
    if (spot >= spots.length) return;
    var n = 0;
    for (final arrow in spots[spot]) {
      if (arrow.hasPosition) n++;
    }
    if (n == 0) return;
    final painter = TextPainter(
      text: TextSpan(text: '$n', style: label),
      textDirection: TextDirection.ltr,
    )..layout();
    painter.paint(
      canvas,
      center +
          Offset(
            -radius * 0.82 - painter.width / 2,
            -radius * 0.82 - painter.height / 2,
          ),
    );
  }

  @override
  bool shouldRepaint(_HexDensityPainter oldDelegate) =>
      oldDelegate.face != face ||
      oldDelegate.fields != fields ||
      oldDelegate.brightness != brightness ||
      oldDelegate.outline != outline;
}
