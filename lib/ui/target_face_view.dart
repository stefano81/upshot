import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../domain/holes.dart';
import '../domain/scoring.dart';
import '../domain/session.dart';
import '../domain/target_face.dart';
import '../l10n/app_localizations.dart';
import 'impact_marker.dart';
import 'magnifier_lens.dart';
import 'wa_colors.dart';

/// One spot's evolving group in the replay overlay: the cumulative
/// centroid with its median-radius "grouping circle" and the
/// current end's centroid dot. Face-normalized, spot-local — drawn
/// relative to [spot]'s own center (#56: on multi-spot faces the
/// cross-spot group is face layout, not shooting).
class GroupSpotOverlay {
  const GroupSpotOverlay({
    required this.spot,
    required this.centroidX,
    required this.centroidY,
    required this.radius,
    this.endCentroidX,
    this.endCentroidY,
  });

  final int spot;
  final double centroidX;
  final double centroidY;

  /// Median radius, face-normalized.
  final double radius;

  final double? endCentroidX;
  final double? endCentroidY;
}

/// The evolving group overlay for the replay view: one entry per
/// spot that has a group. A single-spot face carries one entry —
/// the familiar whole-face group.
class GroupOverlay {
  const GroupOverlay({
    required this.spots,
    required this.color,
    required this.endColor,
  });

  final List<GroupSpotOverlay> spots;

  /// The single-spot face's one group; null on multi-spot faces.
  GroupSpotOverlay? get single => spots.length == 1 ? spots.first : null;

  final Color color;
  final Color endColor;
}

/// Tappable target face: paints the rings, shows known holes dimmed and
/// the current end's arrows bright, and scores taps via the domain
/// scoring function.
///
/// This is both the manual tap-to-score input and, later, the
/// recognition-correction canvas — the marker rendering is shared.
class TargetFaceView extends StatefulWidget {
  const TargetFaceView({
    super.key,
    required this.face,
    required this.currentArrows,
    required this.knownHoles,
    required this.onArrow,
    this.groupOverlay,
    this.lensSize = LensSize.large,
    this.showValueReadout = true,
    this.markerDiameterMm = defaultImpactMarkerDiameterMm,
  });

  /// The face to paint and score against (an input-time variant with
  /// the line-breaker rule toggled is fine — painting ignores it).
  final TargetFace face;

  /// Arrows of the end in progress (bright markers).
  final List<ScoredArrow> currentArrows;

  /// Already-counted holes on the face in use (dimmed markers).
  final List<ArrowHole> knownHoles;

  /// Called with the tap's score and face-normalized, spot-local
  /// position. Off-face taps are reported as misses with unclamped
  /// coordinates (a positioned miss is still useful for groups).
  /// Painted-face taps are [ArrowSource.manual] by definition — no
  /// recognition is involved.
  final void Function(
    int value,
    bool isX,
    int spot,
    double x,
    double y,
    ArrowSource source,
  )
  onArrow;

  /// Optional evolving-group overlay (replay view). Null hides it.
  final GroupOverlay? groupOverlay;

  /// The long-press lens's size — the user's setting, defaulting
  /// to large.
  final LensSize lensSize;

  /// Whether the lens shows its value readout (#203) — the user's
  /// setting, on by default.
  final bool showValueReadout;

  /// Equivalent arrow-shaft diameter of the impact marker, in
  /// millimetres. Equipment can override it with its own measured
  /// arrow diameter.
  final double markerDiameterMm;

  /// The shared placement path — the tap and the lens's release
  /// both land here, so the lens is a precise tap, nothing more.
  void _handleTap(Offset position, SpotLayout layout) {
    final (spot, x, y) = _spotLocal(position, layout);
    final score = scoreArrow(face, x, y);
    onArrow(score.value, score.isX, spot, x, y, ArrowSource.manual);
  }

  /// The spot a view-space position falls in (nearest center),
  /// with its spot-local, face-normalized coordinates — the
  /// mapping the tap scores through and the lens readout previews
  /// (#203), so the two can never disagree.
  (int, double, double) _spotLocal(Offset position, SpotLayout layout) {
    // Nearest spot wins; the position is stored relative to it.
    var spot = 0;
    var best = double.infinity;
    for (var i = 0; i < layout.centers.length; i++) {
      final distance = (position - layout.centers[i]).distance;
      if (distance < best) {
        best = distance;
        spot = i;
      }
    }
    final center = layout.centers[spot];
    return (
      spot,
      (position.dx - center.dx) / layout.radius,
      (position.dy - center.dy) / layout.radius,
    );
  }

  @override
  State<TargetFaceView> createState() => _TargetFaceViewState();
}

class _TargetFaceViewState extends State<TargetFaceView> {
  /// The magnifier lens (#61): the crosshair's position while a
  /// long-press drags, or null while it doesn't. The lens floats
  /// above the finger; the crosshair is the effective point and
  /// starts where the press landed. A notifier, not setState: a
  /// drag rebuilds the lens alone, never the face beneath it.
  final ValueNotifier<Offset?> _lensFocal = ValueNotifier(null);

  /// The lens's readout (#203): the notation a release at the
  /// crosshair will enter — computed through the same placement
  /// path as the tap, so preview and placement can never disagree.
  /// A blank bale has no scoring vocabulary (#193): nothing to say.
  Widget? _lensReadout(SpotLayout layout, Offset focal) {
    if (widget.face.blankBale) return null;
    final (_, x, y) = widget._spotLocal(focal, layout);
    final score = scoreArrow(widget.face, x, y);
    return LensReadout(
      label: score.notation,
      background: score.value == 0
          ? null
          : faceRingColor(widget.face, score.value),
      foreground: score.value == 0
          ? null
          : faceOnRingColor(widget.face, score.value),
    );
  }

  @override
  void dispose() {
    _lensFocal.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final layout = SpotLayout.of(constraints.biggest, widget.face);
        final contentSize = constraints.biggest;
        Widget facePaint() => CustomPaint(
          size: Size.infinite,
          painter: _FacePainter(
            face: widget.face,
            layout: layout,
            currentArrows: widget.currentArrows,
            knownHoles: widget.knownHoles,
            groupOverlay: widget.groupOverlay,
            markerDiameterMm: widget.markerDiameterMm,
          ),
        );
        return Semantics(
          label: AppLocalizations.of(context)!.targetFaceSemantics,
          child: LensGestureDetector(
            key: const ValueKey('target-view'),
            // #61: press-and-hold opens the lens above the finger;
            // the drag moves the crosshair; release scores at it —
            // the exact tap path, so nothing about scoring changes.
            onTap: (position) => widget._handleTap(position, layout),
            onFocalChange: (focal) => _lensFocal.value = focal,
            onPlace: (focal) {
              _lensFocal.value = null;
              widget._handleTap(focal, layout);
            },
            child: Stack(
              fit: StackFit.expand,
              children: [
                // The face is static while the lens drags: its own
                // layer keeps the raster cached, so a drag costs the
                // lens, not the whole face.
                RepaintBoundary(child: facePaint()),
                LensOverlay(
                  focal: _lensFocal,
                  contentSize: contentSize,
                  size: widget.lensSize,
                  // The ghost hole uses the same physical geometry
                  // as the placed marker, so the preview matches the
                  // shot the release will create.
                  contentMarkerRadius: impactMarkerRadius(
                    layout.radius,
                    widget.face,
                    diameterMm: widget.markerDiameterMm,
                  ),
                  // #203: the notation a release at the crosshair
                  // will enter, unless the user turned the readout
                  // off.
                  readoutBuilder: widget.showValueReadout
                      ? (focal) => _lensReadout(layout, focal)
                      : null,
                  // The same painter, re-rendered: vector content,
                  // crisp at any magnification. The crosshair stays
                  // glued to the focal point even when the clamps
                  // shift the circle — it is relative to the lens.
                  child: facePaint(),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// Widget-space layout of the spots: circle centers and radius.
/// Public for the stats face views (#78) — the density view paints
/// its own face and needs the same geometry.
class SpotLayout {
  const SpotLayout(this.centers, this.radius);

  final List<Offset> centers;
  final double radius;

  /// Single spot: centered. Vertical multi-spot: a stack as printed
  /// on real sheets, each circle fitting `height / (2 * spotCount)`.
  /// Triangular: an equilateral triangle with one spot at the apex
  /// above two at the base, edge gaps matching the stack's.
  static SpotLayout of(Size size, TargetFace face) {
    if (face.spotCount <= 1) {
      final radius = math.min(size.width / 2, size.height / 2) * 0.95;
      return SpotLayout([Offset(size.width / 2, size.height / 2)], radius);
    }
    if (face.spotArrangement == SpotArrangement.triangular) {
      return _triangular(size);
    }
    final spotCount = face.spotCount;
    final radius =
        math.min(size.width / 2, size.height / (2 * spotCount)) * 0.95;
    return SpotLayout([
      for (var i = 0; i < spotCount; i++)
        Offset(size.width / 2, size.height * (2 * i + 1) / (2 * spotCount)),
    ], radius);
  }

  /// Equilateral arrangement: spot centers on a triangle of side `s`
  /// with `2 * radius = 0.95 * s` — the stack's edge gap — and the
  /// bounding box centered in [size]. Spot order is reading order:
  /// apex, base left, base right.
  static SpotLayout _triangular(Size size) {
    const gap = 0.95;
    final side = math.min(
      size.width / (1 + gap),
      size.height / (math.sqrt(3) / 2 + gap),
    );
    final radius = gap * side / 2;
    final triangleHeight = math.sqrt(3) / 2 * side;
    final top = (size.height - (triangleHeight + 2 * radius)) / 2;
    final centerX = size.width / 2;
    final apexY = top + radius;
    final baseY = apexY + triangleHeight;
    return SpotLayout([
      Offset(centerX, apexY),
      Offset(centerX - side / 2, baseY),
      Offset(centerX + side / 2, baseY),
    ], radius);
  }
}

class _FacePainter extends CustomPainter {
  const _FacePainter({
    required this.face,
    required this.layout,
    required this.currentArrows,
    required this.knownHoles,
    this.groupOverlay,
    required this.markerDiameterMm,
  });

  final TargetFace face;
  final SpotLayout layout;
  final List<ScoredArrow> currentArrows;
  final List<ArrowHole> knownHoles;
  final GroupOverlay? groupOverlay;
  final double markerDiameterMm;

  @override
  void paint(Canvas canvas, Size size) {
    for (final center in layout.centers) {
      _paintFace(canvas, center);
    }
    for (final hole in knownHoles) {
      _paintMarker(canvas, hole.spot, hole.x, hole.y, dimmed: true);
    }
    for (final arrow in currentArrows) {
      if (arrow.hasPosition) {
        _paintMarker(canvas, arrow.spot, arrow.x!, arrow.y!, dimmed: false);
      }
    }
    final overlay = groupOverlay;
    if (overlay != null) {
      _paintGroupOverlay(canvas, overlay);
    }
  }

  /// Per-spot group circles (#56): each spot's cumulative centroid
  /// cross + median-radius circle and the current end's centroid
  /// dot, drawn relative to that spot's own center (spot-local
  /// coordinates — never the first spot's, which used to smear
  /// multi-spot groups across the face).
  void _paintGroupOverlay(Canvas canvas, GroupOverlay overlay) {
    final circle = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..color = overlay.color;
    final cross = Paint()
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round
      ..color = overlay.color;
    const arm = 5.0;
    for (final group in overlay.spots) {
      if (group.spot < 0 || group.spot >= layout.centers.length) continue;
      final origin = layout.centers[group.spot];
      final centroid =
          origin +
          Offset(
            group.centroidX * layout.radius,
            group.centroidY * layout.radius,
          );
      canvas.drawCircle(centroid, group.radius * layout.radius, circle);
      canvas.drawLine(
        centroid - const Offset(arm, 0),
        centroid + const Offset(arm, 0),
        cross,
      );
      canvas.drawLine(
        centroid - const Offset(0, arm),
        centroid + const Offset(0, arm),
        cross,
      );

      final endX = group.endCentroidX;
      final endY = group.endCentroidY;
      if (endX != null && endY != null) {
        final end = origin + Offset(endX * layout.radius, endY * layout.radius);
        canvas.drawCircle(end, 4, Paint()..color = overlay.endColor);
      }
    }
  }

  void _paintFace(Canvas canvas, Offset center) {
    final r = layout.radius;
    // A blank bale (#193): the straw circle and its aiming point,
    // nothing else — no rings, no X. The fixed colors follow the
    // painted WA faces' lead (a bale is straw-colored on any
    // theme); markers stay visible on the light fill.
    if (face.blankBale) {
      canvas.drawCircle(center, r, Paint()..color = const Color(0xFFD8C9AC));
      canvas.drawCircle(
        center,
        r,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1
          ..color = Colors.black38,
      );
      // The aiming point: a center dot with crosshair arms — the
      // tuning reference every impact is read against. Small on
      // purpose: it must not be mistaken for a ring.
      final aim = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..strokeCap = StrokeCap.round
        ..color = Colors.black87;
      const arm = 10.0;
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
      canvas.drawCircle(center, 3, aim..style = PaintingStyle.fill);
      return;
    }
    // Zones outside-in: filled circles, largest first.
    for (var zone = face.zoneCount - 1; zone >= 0; zone--) {
      final value = face.zoneValue(zone);
      final outer = r * face.zoneOuterRadiusFraction(zone);
      final isField = face.zoneOuterRadiiCm != null;
      final isDarkZone = isField ? value <= 4 : (value >= 3 && value <= 4);
      final border = isDarkZone ? Colors.white : Colors.black26;
      canvas.drawCircle(
        center,
        outer,
        Paint()..color = faceRingColor(face, value),
      );
      canvas.drawCircle(
        center,
        outer,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1
          ..color = border,
      );
    }
    if (face.hasXRing) {
      canvas.drawCircle(
        center,
        r * face.xRingRadiusCm / face.radiusCm,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1
          ..color = Colors.black45,
      );
    }
  }

  void _paintMarker(
    Canvas canvas,
    int spot,
    double x,
    double y, {
    required bool dimmed,
  }) {
    if (spot < 0 || spot >= layout.centers.length) return;
    final center =
        layout.centers[spot] + Offset(x * layout.radius, y * layout.radius);
    final radius = impactMarkerRadius(
      layout.radius,
      face,
      diameterMm: markerDiameterMm,
    );
    paintImpactMarker(canvas, center, radius, dimmed: dimmed);
  }

  @override
  bool shouldRepaint(_FacePainter oldDelegate) =>
      oldDelegate.face != face ||
      oldDelegate.layout.radius != layout.radius ||
      oldDelegate.currentArrows != currentArrows ||
      oldDelegate.knownHoles != knownHoles ||
      oldDelegate.groupOverlay != groupOverlay ||
      oldDelegate.markerDiameterMm != markerDiameterMm;
}
