/// The density view of a session's impacts: hexagonal binning (hexbin) grid
/// over the target face's concentric lines (lines only, no fill color).
/// Hex cells grade from white to app theme gold in dark mode, and from
/// app theme gold to black in light mode, with transparency increasing
/// for cells far away.
library;

import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../domain/density.dart';
import '../domain/session.dart';
import '../domain/target_face.dart';
import '../l10n/app_localizations.dart';
import 'impact_marker.dart';
import 'target_face_view.dart';

/// The dark ramp's one color: bright gold, OKLCH L 0.80 / C 0.16 /
/// H 82° — the brand's exact hue at full sRGB chroma, 10.2:1 on the
/// obsidian face.
const Color _brightGold = Color(0xFFF0B21B);

/// The light ramp's hot pole: deep gold, OKLCH L 0.55 / C 0.11 /
/// H 79°, 4.7:1 on the cream face. The deepened brand gold measured
/// C 0.07 there — under the floor where a hue reads as gray.
const Color _deepGold = Color(0xFF956800);

/// The light ramp's pale pole, where the RGB walk starts at low
/// density (OKLCH L 0.86 / C 0.11 / H 85°).
const Color _paleGold = Color(0xFFF2CC7A);

/// A color channel's linear-light value — the space the ramp's walk
/// lerps in (a straight sRGB lerp detours through mud).
double _linear(double channel) => channel <= 0.04045
    ? channel / 12.92
    : math.pow((channel + 0.055) / 1.055, 2.4).toDouble();

/// Linear light back to the sRGB byte the image decoder expects.
int _srgbByte(double light) {
  final scaled = light <= 0.0031308
      ? 12.92 * light
      : 1.055 * math.pow(light, 1 / 2.4).toDouble() - 0.055;
  return (255 * scaled).round().clamp(0, 255);
}

/// Density mode selection for multi-target faces.
enum DensityMode { overall, perSpot }

class ImpactDensityView extends StatefulWidget {
  const ImpactDensityView({
    super.key,
    required this.face,
    required this.spots,
    this.densityClip,
    this.initialMode = DensityMode.overall,
    this.markerDiameterMm = defaultImpactMarkerDiameterMm,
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

  /// Equivalent arrow-shaft diameter for the small-n point fallback
  /// (the density field itself is independent of marker size).
  final double markerDiameterMm;

  @override
  State<ImpactDensityView> createState() => _ImpactDensityViewState();
}

class _ImpactDensityViewState extends State<ImpactDensityView> {
  late DensityMode _mode;
  List<List<ScoredArrow>>? _cachedSpots;
  double? _cachedClip;
  DensityMode? _cachedMode;
  TargetFace? _cachedFace;
  List<DensityField?> _cachedFields = const [];

  @override
  void initState() {
    super.initState();
    _mode = widget.initialMode;
  }

  @override
  void didUpdateWidget(ImpactDensityView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.spots != widget.spots ||
        oldWidget.face != widget.face ||
        oldWidget.densityClip != widget.densityClip) {
      _cachedSpots = null;
    }
  }

  /// Get the active target face and spots for the current mode.
  (TargetFace, List<List<ScoredArrow>>) get _displayData {
    if (widget.face.spotCount > 1 && _mode == DensityMode.overall) {
      final pooled = [for (final spotArrows in widget.spots) ...spotArrows];
      return (widget.face.copyWith(spotCount: 1), [pooled]);
    }
    return (widget.face, widget.spots);
  }

  List<DensityField?> _getOrComputeFields(
    List<List<ScoredArrow>> displaySpots,
  ) {
    if (_cachedSpots == widget.spots &&
        _cachedClip == widget.densityClip &&
        _cachedMode == _mode &&
        _cachedFace == widget.face) {
      return _cachedFields;
    }
    _cachedSpots = widget.spots;
    _cachedClip = widget.densityClip;
    _cachedMode = _mode;
    _cachedFace = widget.face;
    _cachedFields = [
      for (final spotArrows in displaySpots)
        spotDensity(spotArrows, clip: widget.densityClip),
    ];
    return _cachedFields;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context)!;
    final brightness = Theme.brightnessOf(context);
    final (displayFace, displaySpots) = _displayData;
    final multiSpot = widget.face.spotCount > 1;

    // Memoized density fields per spot
    final fields = _getOrComputeFields(displaySpots);

    final painterWidget = CustomPaint(
      key: const ValueKey('impact-density-view'),
      size: Size.infinite,
      painter: _HexDensityPainter(
        face: displayFace,
        fields: fields,
        spots: displaySpots,
        brightness: brightness,
        outline: theme.colorScheme.outlineVariant,
        label:
            theme.textTheme.labelSmall?.apply(
              color: theme.colorScheme.onSurfaceVariant,
            ) ??
            const TextStyle(fontSize: 11),
        markerDiameterMm: widget.markerDiameterMm,
      ),
    );

    if (!multiSpot) {
      return Semantics(label: l10n.densitySemantics, child: painterWidget);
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
    required this.markerDiameterMm,
  });

  final TargetFace face;
  final List<DensityField?> fields;
  final List<List<ScoredArrow>> spots;
  final Brightness brightness;
  final Color outline;
  final TextStyle label;
  final double markerDiameterMm;

  @override
  void paint(Canvas canvas, Size size) {
    final layout = SpotLayout.of(size, face);
    for (var spot = 0; spot < layout.centers.length; spot++) {
      final center = layout.centers[spot];
      _paintTargetFaceLines(canvas, center, layout.radius);

      canvas.save();
      canvas.clipPath(
        Path()..addOval(Rect.fromCircle(center: center, radius: layout.radius)),
      );

      final field = spot < fields.length ? fields[spot] : null;
      if (field != null) {
        _paintHexDensity(canvas, center, layout.radius, field);
      } else if (spot < spots.length) {
        // Small-n fallback: points
        final markerRadius = impactMarkerRadius(
          layout.radius,
          face,
          diameterMm: markerDiameterMm,
        );
        for (final arrow in spots[spot]) {
          if (!arrow.hasPosition) continue;
          final at =
              center +
              Offset(arrow.x! * layout.radius, arrow.y! * layout.radius);
          canvas.drawCircle(at, markerRadius, Paint()..color = outline);
        }
      }
      canvas.restore();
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
    // A blank bale has no rings to neutralize — the outline above
    // is the bale, and the aiming point carries over as lines so
    // the density field stays readable against the same reference
    // the archer aimed at (#193).
    if (face.blankBale) {
      final aim = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = outline.withValues(alpha: 0.7);
      const arm = 6.0;
      canvas.drawLine(
        center - const Offset(arm, 0),
        center + const Offset(arm, 0),
        aim,
      );
      canvas.drawLine(
        center - const Offset(0, arm),
        center + const Offset(0, arm),
        aim,
      );
      return;
    }
    for (var zone = face.zoneCount - 1; zone >= 0; zone--) {
      final outer = radius * face.zoneOuterRadiusFraction(zone);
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
        radius * face.xRingRadiusCm / face.radiusCm,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1
          ..color = outline.withValues(alpha: 0.7),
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

    const gamma = 0.75;
    final isDark = brightness == Brightness.dark;
    final hot = isDark ? _brightGold : _deepGold;
    final cold = isDark ? hot : _paleGold;
    final coldR = _linear(cold.r);
    final coldG = _linear(cold.g);
    final coldB = _linear(cold.b);
    final hotR = _linear(hot.r);
    final hotG = _linear(hot.g);
    final hotB = _linear(hot.b);

    final fillPaint = Paint()..style = PaintingStyle.fill;
    final strokePaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.8
      ..color = isDark ? _brightGold.withValues(alpha: 0.3) : Colors.black26;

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
        if (density < 0.02) {
          continue; // Cells far away are completely transparent
        }

        final t = math.pow(density, gamma).toDouble();
        final r = _srgbByte(coldR + (hotR - coldR) * t);
        final g = _srgbByte(coldG + (hotG - coldG) * t);
        final b = _srgbByte(coldB + (hotB - coldB) * t);
        final alpha = (255 * t).round().clamp(0, 255);

        fillPaint.color = Color.fromARGB(
          255,
          r,
          g,
          b,
        ).withValues(alpha: alpha / 255);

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
      oldDelegate.outline != outline ||
      oldDelegate.markerDiameterMm != markerDiameterMm;
}
