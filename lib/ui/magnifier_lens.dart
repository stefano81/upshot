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
///
/// [LensGestureDetector] is the lens's gesture half: the tap and
/// the fast press-and-hold that opens it. [LensSize] is its size
/// vocabulary — the words the settings speak, the pixels it maps
/// them to.
library;

import 'dart:math' as math;

import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/gestures.dart'
    show LongPressGestureRecognizer, TapGestureRecognizer;
import 'package:material_ui/material_ui.dart';

/// The lens's slot in a surface's Stack. It listens to [focal] and
/// rebuilds only itself while the press drags — the surface beneath
/// (the photo's decode, the overlay's paths, the semantics nodes)
/// stays untouched, and a `RepaintBoundary` around that surface
/// keeps its raster cached between frames.
///
/// [child] is the surface's content, handed to the magnifier; it is
/// built by the surface, so it refreshes when the surface does (a
/// new calibration, a confirmed arrow), never on a focal change.
class LensOverlay extends StatelessWidget {
  const LensOverlay({
    super.key,
    required this.focal,
    required this.contentSize,
    required this.size,
    required this.child,
    this.excludeSemantics = false,
  });

  /// The crosshair's position while the press holds, null when the
  /// lens is closed. A notifier, not the surface's setState: a drag
  /// must not rebuild the surface.
  final ValueListenable<Offset?> focal;

  /// The surface's size — the lens content lays out at exactly this.
  final Size contentSize;

  /// The lens's size vocabulary — diameter and lift.
  final LensSize size;

  /// The magnified content.
  final Widget child;

  /// Whether the lens stays out of the semantics tree — the photo
  /// surface's transient decoration does; the painted face's lens
  /// keeps the tree it always had.
  final bool excludeSemantics;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<Offset?>(
      valueListenable: focal,
      // Built once per surface build and reused across the drag:
      // the magnifier re-renders it, but the widget — and the
      // element subtree under it — is the same one.
      child: child,
      builder: (context, focal, child) {
        if (focal == null) return const SizedBox.shrink();
        final lens = MagnifierLens(
          focalPoint: focal,
          contentSize: contentSize,
          diameter: size.diameter,
          child: child!,
        );
        return Positioned(
          left: (focal.dx - size.diameter / 2).clamp(
            0,
            math.max(0, contentSize.width - size.diameter),
          ),
          top: (focal.dy - size.lift - size.diameter / 2).clamp(
            0,
            math.max(0, contentSize.height - size.diameter),
          ),
          child: excludeSemantics ? ExcludeSemantics(child: lens) : lens,
        );
      },
    );
  }
}

/// The magnifier overlay. Pure presentation: no gestures, no
/// semantics — it exists only while the caller's long-press holds
/// the pointer.
class MagnifierLens extends StatelessWidget {
  const MagnifierLens({
    super.key,
    required this.focalPoint,
    required this.contentSize,
    required this.child,
    required this.diameter,
    this.scale = 3.0,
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

  /// Magnification. 3× on a phone-sized face ≈ one scoring zone
  /// and its neighbors filling the lens — enough to split
  /// neighboring arrow holes.
  final double scale;

  /// Lens diameter, logical pixels — a [LensSize] diameter. The
  /// caller positions with it (and the matching lift).
  final double diameter;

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
                // An OverflowBox, not a SizedBox: the Stack's
                // expand fit passes the lens diameter down as a
                // TIGHT constraint, which a SizedBox cannot
                // override — a constraint-following child (the
                // photo's contain-fitted Image) would then lay
                // out at the diameter while the overlays paint in
                // contentSize coordinates, and the two would part
                // ways (#113). The OverflowBox re-issues
                // contentSize itself, so every child — adapting
                // or not — lays out exactly as on the surface,
                // and the transform aligns lens with surface.
                child: OverflowBox(
                  alignment: Alignment.topLeft,
                  minWidth: contentSize.width,
                  maxWidth: contentSize.width,
                  minHeight: contentSize.height,
                  maxHeight: contentSize.height,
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

/// The lens's size, in the words the settings speak — the pixel
/// mapping is the lens's own business. Small is the original v1
/// circle; Large — a whole scoring spot plus margin on a
/// phone-sized face — is the default after device feedback said
/// the v1 circle read as a peephole. XLarge starts pulling the
/// neighboring spots into the circle; useful on single-spot
/// faces, busy on vertical 3-spots.
enum LensSize {
  small(144),
  medium(176),
  large(208),
  xlarge(240);

  const LensSize(this.diameter);

  /// Lens diameter, logical pixels.
  final double diameter;

  /// How far the lens floats above the focal point. Grows with
  /// the diameter so the finger's clearance below the circle
  /// (lift − diameter / 2) stays at forty pixels.
  double get lift => diameter / 2 + 40;
}

/// The lens's gesture half (#61): a quick tap, and a fast
/// press-and-hold whose drag is the crosshair and whose release
/// places at it. [GestureDetector] would be the natural fit, but
/// its long-press deadline is the framework's fixed 500ms — on
/// device that read as lag before the lens appeared, so this
/// detector recognizes the hold at [pressDuration] instead, via
/// the recognizer [GestureDetector] itself uses underneath.
///
/// The callbacks are the lens's language: [onFocalChange] is the
/// crosshair's position while the press holds (null when it was
/// canceled — open, move, and close with this alone), and
/// [onPlace] is the release, the caller's own tap semantics at
/// the crosshair. The lens never scores; it aims.
///
/// Semantics parity with [GestureDetector]: [RawGestureDetector]
/// alone would drop the screen-reader mapping, so an assistive
/// tap fires [onTap] at the surface's center and an assistive
/// long-press fires [onPlace] there — what the framework's own
/// delegate does for a [GestureDetector].
class LensGestureDetector extends StatefulWidget {
  const LensGestureDetector({
    super.key,
    required this.onTap,
    required this.onFocalChange,
    required this.onPlace,
    this.child,
  });

  /// A quick tap — the surface's plain tap semantics at the
  /// position.
  final void Function(Offset position) onTap;

  /// The crosshair's position while the press holds, or null when
  /// the press was canceled.
  final void Function(Offset? focal) onFocalChange;

  /// The press released — the surface's tap semantics at the
  /// crosshair's position. The lens is still open; closing it is
  /// the caller's [onFocalChange] duty, matching its cancel path.
  final void Function(Offset position) onPlace;

  final Widget? child;

  /// How long the press must hold before the lens opens. The
  /// framework's 500ms default read as lag on device; 300ms is
  /// still far beyond a tap's lifetime, so quick taps stay taps.
  static const Duration pressDuration = Duration(milliseconds: 300);

  @override
  State<LensGestureDetector> createState() => _LensGestureDetectorState();
}

class _LensGestureDetectorState extends State<LensGestureDetector> {
  /// The crosshair while the press holds — the release's position,
  /// with the recognizer's end position as the fallback.
  Offset? _focal;

  void _update(Offset? focal) {
    _focal = focal;
    widget.onFocalChange(focal);
  }

  /// The surface's center, where assistive actions land — the
  /// framework's own semantics delegate does the same.
  Offset _center() {
    final size = context.size;
    return size == null ? Offset.zero : size.center(Offset.zero);
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      onTap: () => widget.onTap(_center()),
      onLongPress: () => widget.onPlace(_center()),
      child: RawGestureDetector(
        behavior: HitTestBehavior.opaque,
        gestures: {
          TapGestureRecognizer:
              GestureRecognizerFactoryWithHandlers<TapGestureRecognizer>(
                TapGestureRecognizer.new,
                (recognizer) =>
                    recognizer.onTapUp = (details) =>
                        widget.onTap(details.localPosition),
              ),
          LongPressGestureRecognizer:
              GestureRecognizerFactoryWithHandlers<LongPressGestureRecognizer>(
                () => LongPressGestureRecognizer(
                  duration: LensGestureDetector.pressDuration,
                ),
                (recognizer) {
                  recognizer.onLongPressStart = (details) =>
                      _update(details.localPosition);
                  recognizer.onLongPressMoveUpdate = (details) =>
                      _update(details.localPosition);
                  recognizer.onLongPressEnd = (details) {
                    final focal = _focal ?? details.localPosition;
                    _update(null);
                    widget.onPlace(focal);
                  };
                  recognizer.onLongPressCancel = () => _update(null);
                },
              ),
        },
        child: widget.child,
      ),
    );
  }
}

/// The + at the lens center, naming the effective point — where
/// the release will land. Four bold arms around a central gap, so
/// the mark points at the hit without covering it: the hole being
/// aimed at stays visible. A white stroke over a dark under-stroke
/// reads on any face color, gold or black.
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
    // One arm: from `gap` out to `reach` of center, along
    // [direction]. The gap keeps the marked point itself visible.
    const gap = 7.0;
    const reach = 22.0;
    void stroke(Offset direction, double strokeWidth, Color color) {
      final paint = Paint()
        ..strokeWidth = strokeWidth
        ..strokeCap = StrokeCap.round
        ..color = color;
      canvas.drawLine(
        center + direction * gap,
        center + direction * reach,
        paint,
      );
    }

    const directions = [
      Offset(1, 0),
      Offset(-1, 0),
      Offset(0, 1),
      Offset(0, -1),
    ];
    for (final direction in directions) {
      stroke(direction, 5, Colors.black54); // the under-stroke
      stroke(direction, 2, Colors.white);
    }
  }

  @override
  bool shouldRepaint(_CrosshairPainter oldDelegate) => false;
}
