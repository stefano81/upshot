import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../domain/holes.dart';
import '../domain/scoring.dart';
import '../domain/session.dart';
import '../domain/target_face.dart';

/// Tappable target face: paints the rings, shows known holes dimmed and
/// the current end's arrows bright, and scores taps via the domain
/// scoring function.
///
/// This is both the manual tap-to-score input and, later, the
/// recognition-correction canvas — the marker rendering is shared.
class TargetFaceView extends StatelessWidget {
  const TargetFaceView({
    super.key,
    required this.face,
    required this.currentArrows,
    required this.knownHoles,
    required this.onArrow,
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

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final layout = _SpotLayout.of(constraints.biggest, face.spotCount);
        return GestureDetector(
          key: const ValueKey('target-view'),
          behavior: HitTestBehavior.opaque,
          onTapUp: (details) => _handleTap(details.localPosition, layout),
          child: CustomPaint(
            size: Size.infinite,
            painter: _FacePainter(
              face: face,
              layout: layout,
              currentArrows: currentArrows,
              knownHoles: knownHoles,
            ),
          ),
        );
      },
    );
  }

  void _handleTap(Offset position, _SpotLayout layout) {
    // Nearest spot wins; the tap position is stored relative to it.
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
    final x = (position.dx - center.dx) / layout.radius;
    final y = (position.dy - center.dy) / layout.radius;
    final score = scoreArrow(face, x, y);
    onArrow(score.value, score.isX, spot, x, y, ArrowSource.manual);
  }
}

/// Widget-space layout of the spots: circle centers and radius.
class _SpotLayout {
  const _SpotLayout(this.centers, this.radius);

  final List<Offset> centers;
  final double radius;

  /// Single spot: centered. Multi-spot: vertical stack (as printed on
  /// real sheets), each circle fitting `height / (2 * spotCount)`.
  static _SpotLayout of(Size size, int spotCount) {
    final radius =
        math.min(size.width / 2, size.height / (2 * spotCount)) * 0.95;
    return _SpotLayout([
      for (var i = 0; i < spotCount; i++)
        Offset(size.width / 2, size.height * (2 * i + 1) / (2 * spotCount)),
    ], radius);
  }
}

class _FacePainter extends CustomPainter {
  const _FacePainter({
    required this.face,
    required this.layout,
    required this.currentArrows,
    required this.knownHoles,
  });

  final TargetFace face;
  final _SpotLayout layout;
  final List<ScoredArrow> currentArrows;
  final List<ArrowHole> knownHoles;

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
  }

  void _paintFace(Canvas canvas, Offset center) {
    final r = layout.radius;
    // Zones outside-in: filled circles, largest first.
    for (var zone = face.zoneCount - 1; zone >= 0; zone--) {
      final value = face.maxValue - zone;
      final outer = r * (zone + 1) / face.zoneCount;
      final isDarkZone = value >= 3 && value <= 4;
      final border = isDarkZone ? Colors.white : Colors.black26;
      canvas.drawCircle(center, outer, Paint()..color = _zoneColor(value));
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
        r * 0.5 / face.zoneCount,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1
          ..color = Colors.black45,
      );
    }
  }

  /// Approximate WA metric face colors by zone value.
  Color _zoneColor(int value) {
    if (value >= 9) return const Color(0xFFFFD54F); // gold
    if (value >= 7) return const Color(0xFFF44336); // red
    if (value >= 5) return const Color(0xFF42A5F5); // blue
    if (value >= 3) return const Color(0xFF212121); // black
    return const Color(0xFFFAFAFA); // white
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
    final radius = math.max(layout.radius * 0.045, 3.5);
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..color = dimmed ? const Color(0x55212121) : const Color(0xEEFAFAFA),
    );
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5
        ..color = dimmed ? const Color(0x55212121) : const Color(0xEE212121),
    );
  }

  @override
  bool shouldRepaint(_FacePainter oldDelegate) =>
      oldDelegate.face != face ||
      oldDelegate.layout.radius != layout.radius ||
      oldDelegate.currentArrows != currentArrows ||
      oldDelegate.knownHoles != knownHoles;
}
