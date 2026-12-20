/// The long-press magnifier lens (#61): a circular zoom floating
/// above the finger while a press-and-hold drags, a crosshair at
/// its center naming the effective point. Release places at the
/// crosshair — the caller runs its normal tap semantics there, so
/// the lens is a precise tap, never a new scoring path.
///
/// The content to magnify is the caller's own subtree ([child]),
/// re-rendered at [contentSize] and transformed so [focalPoint]
/// lands at the lens center — vector content (the painted face)
/// stays crisp at any [scale]; photo pixels soften past their
/// native resolution, which is expected and fine.
///
/// Positioning is the caller's: a `Positioned` in the surface's
/// Stack, the lens centered `lift` above the focal point so the
/// finger never covers the crosshair. Not clamped in v1 — pointing
/// at the very top of a surface lets the lens overflow the view;
/// that region is background in practice.
library;

import 'package:material_ui/material_ui.dart';

/// The magnifier overlay. Pure presentation: no gestures, no
/// semantics — it exists only while the caller's long-press holds
/// the pointer.
class MagnifierLens extends StatelessWidget {
  const MagnifierLens({
    super.key,
    required this.focalPoint,
    required this.contentSize,
    required this.child,
    this.scale = 3.0,
    this.diameter = defaultDiameter,
  });

  /// The effective point, in [child]'s coordinate space — what the
  /// crosshair names and what the caller places at on release.
  final Offset focalPoint;

  /// The surface's size — [child] is laid out at exactly this, so
  /// the transform aligns lens content with the surface beneath.
  final Size contentSize;

  /// The surface's content, re-rendered: the same widget subtree
  /// the caller paints full-size (a CustomPaint is cheap; the
  /// photo's Image is a decode-cache hit).
  final Widget child;

  /// Magnification. 3× ≈ one scoring zone filling a third of the
  /// lens on a phone-sized face — enough to split neighboring
  /// arrow holes.
  final double scale;

  /// Lens diameter, logical pixels. The static is what callers
  /// position with; the instance field allows a one-off resize.
  final double diameter;

  static const double defaultDiameter = 112;

  /// How far the lens floats above the focal point — the caller
  /// positions with this; exposed so tests can compute the same.
  static const double lift = 96;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final center = diameter / 2;
    return IgnorePointer(
      child: Container(
        width: diameter,
        height: diameter,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          // The backdrop behind content that doesn't reach the
          // lens edge (focal near the surface's border).
          color: theme.colorScheme.surfaceContainerLowest,
          border: Border.all(color: theme.colorScheme.outlineVariant, width: 2),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.4),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: ClipOval(
          child: Stack(
            fit: StackFit.expand,
            children: [
              // Content p ↦ center + scale·(p − focal): the focal
              // point lands exactly at the crosshair.
              Transform(
                transform: Matrix4.translationValues(
                  center - scale * focalPoint.dx,
                  center - scale * focalPoint.dy,
                  0,
                ).multiplied(Matrix4.diagonal3Values(scale, scale, 1)),
                child: SizedBox(
                  width: contentSize.width,
                  height: contentSize.height,
                  child: child,
                ),
              ),
              const _Crosshair(),
            ],
          ),
        ),
      ),
    );
  }
}

/// The crosshair at the lens center — a thin light cross with a
/// dark under-stroke so it reads on any face color, gold or black.
class _Crosshair extends StatelessWidget {
  const _Crosshair();

  @override
  Widget build(BuildContext context) =>
      CustomPaint(size: Size.infinite, painter: _CrosshairPainter());
}

class _CrosshairPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    const arm = 10.0;
    void stroke(double strokeWidth, Color color) {
      final paint = Paint()
        ..strokeWidth = strokeWidth
        ..strokeCap = StrokeCap.round
        ..color = color;
      canvas.drawLine(
        center - const Offset(arm, 0),
        center + const Offset(arm, 0),
        paint,
      );
      canvas.drawLine(
        center - const Offset(0, arm),
        center + const Offset(0, arm),
        paint,
      );
    }

    stroke(4, Colors.black54); // the under-stroke
    stroke(1.5, Colors.white);
  }

  @override
  bool shouldRepaint(_CrosshairPainter oldDelegate) => false;
}
