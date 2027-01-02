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
/// Stack. The shared [placeLens] keeps the lens clear of the finger
/// — above the focal point when it fits, below near the top edge —
/// and clamps it to the surface, so the contact point no longer
/// covers the crosshair.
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

import 'impact_marker.dart';

/// The lens's slot in a surface's Stack. It listens to [focal] and
/// rebuilds only itself while the press drags — the surface beneath
/// (the photo's decode, the overlay's paths, the semantics nodes)
/// stays untouched, and a `RepaintBoundary` around that surface
/// keeps its raster cached between frames.
///
/// [child] is the surface's content, handed to the magnifier; it is
/// built by the surface, so it refreshes when the surface does (a
/// new calibration, a confirmed arrow), never on a focal change.
///
/// Placement is relative to the contact point: above it when there
/// is room, below it near the top edge, and to the roomier side when
/// neither vertical slot fits. The lens stays inside [contentSize]
/// where the surface can hold it. The magnified content still centers
/// on [focal], so moving the lens never moves the crosshair or the
/// point placed on release.
class LensOverlay extends StatefulWidget {
  const LensOverlay({
    super.key,
    required this.focal,
    required this.contentSize,
    required this.size,
    required this.child,
    this.excludeSemantics = false,
    this.contentMarkerRadius,
    this.readoutBuilder,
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

  /// Radius in content pixels of the arrow hole a release will
  /// create, or null when the surface has no physical marker scale
  /// (the photo lens). The crosshair draws it at [MagnifierLens.scale]
  /// so the preview matches the placed marker.
  final double? contentMarkerRadius;

  /// Builds the lens's readout annotation (#203) for the
  /// crosshair's position — the score a release there will enter,
  /// in the caller's vocabulary. Null (or a null build) hides it:
  /// no scoring path, or nothing to say. Evaluated on the lens's
  /// own focal rebuild, so it tracks the crosshair without
  /// touching the magnified content.
  final Widget? Function(Offset focal)? readoutBuilder;

  @override
  State<LensOverlay> createState() => _LensOverlayState();
}

class _LensOverlayState extends State<LensOverlay> {
  /// The side used on the previous focal update. Keeping it across
  /// the drag is what gives placement its hysteresis.
  LensSide? _side;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<Offset?>(
      valueListenable: widget.focal,
      // Built once per surface build and reused across the drag:
      // the magnifier re-renders it, but the widget — and the
      // element subtree under it — is the same one.
      child: widget.child,
      builder: (context, focal, child) {
        if (focal == null) {
          _side = null;
          return const SizedBox.shrink();
        }
        final placement = placeLens(
          focal: focal,
          bounds: widget.contentSize,
          diameter: widget.size.diameter,
          // The lift carries the diameter/2 + clearance; the
          // placement only needs the clearance itself.
          clearance: widget.size.lift - widget.size.diameter / 2,
          previousSide: _side,
        );
        _side = placement.side;
        final lens = MagnifierLens(
          focalPoint: focal,
          contentSize: widget.contentSize,
          diameter: widget.size.diameter,
          contentMarkerRadius: widget.contentMarkerRadius,
          child: child!,
        );
        final readout = widget.readoutBuilder == null
            ? null
            : widget.readoutBuilder!(focal);
        return Positioned(
          left: placement.rect.left,
          top: placement.rect.top,
          child: Stack(
            children: [
              widget.excludeSemantics ? ExcludeSemantics(child: lens) : lens,
              // The readout is an annotation of the lens (#203):
              // it neither magnifies with the content nor rides the
              // photo surface's semantics exclusion — a release
              // preview is information, not decoration. Display
              // only: a finger over it keeps dragging the lens.
              if (readout != null)
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 8,
                  child: IgnorePointer(child: Center(child: readout)),
                ),
            ],
          ),
        );
      },
    );
  }
}

/// Which side of the focal point the lens sits on.
enum LensSide { above, below, left, right }

/// The chosen lens rectangle and the side it was placed on.
class LensPlacement {
  const LensPlacement({required this.rect, required this.side});

  final Rect rect;
  final LensSide side;
}

/// Preferred clearance between the lens and the contact point,
/// logical pixels.
const double lensFingerClearance = 40;

/// Minimum clearance that still counts as "not under the finger".
/// Placement prefers the full [lensFingerClearance], but a clamped
/// lens with this much gap is still usable; below it the lens flips
/// to the other side.
const double minLensFingerClearance = 24;

/// Extra clearance above the minimum required before a lens that
/// flipped below is allowed to flip back. Without it a drag along
/// the threshold would oscillate between the two positions.
const double _switchBackMargin = 16;

/// Places a lens of [diameter] around [focal] inside [bounds],
/// preferring [clearance] between the contact point and the lens and
/// requiring at least [minLensFingerClearance].
///
/// Vertical placement is preferred: above, then below. When neither
/// fits, the roomier horizontal side wins. All candidates are
/// clamped to the surface; if none can fit, the one with the most
/// clearance from the focal point is used.
///
/// [previousSide] provides hysteresis: a below placement only flips
/// back above once the above slot has [minLensFingerClearance] plus
/// [_switchBackMargin] of clearance.
LensPlacement placeLens({
  required Offset focal,
  required Size bounds,
  required double diameter,
  required double clearance,
  LensSide? previousSide,
}) {
  final maxLeft = math.max(0.0, bounds.width - diameter);
  final maxTop = math.max(0.0, bounds.height - diameter);
  double clampX(double x) => x.clamp(0.0, maxLeft).toDouble();
  double clampY(double y) => y.clamp(0.0, maxTop).toDouble();

  final aboveTop = focal.dy - clearance - diameter;
  final belowTop = focal.dy + clearance;
  final leftLeft = focal.dx - clearance - diameter;
  final rightLeft = focal.dx + clearance;

  final above = Rect.fromLTWH(
    clampX(focal.dx - diameter / 2),
    clampY(aboveTop),
    diameter,
    diameter,
  );
  final below = Rect.fromLTWH(
    clampX(focal.dx - diameter / 2),
    clampY(belowTop),
    diameter,
    diameter,
  );
  final left = Rect.fromLTWH(
    clampX(leftLeft),
    clampY(focal.dy - diameter / 2),
    diameter,
    diameter,
  );
  final right = Rect.fromLTWH(
    clampX(rightLeft),
    clampY(focal.dy - diameter / 2),
    diameter,
    diameter,
  );

  // The clamped rects are what actually render, so measure
  // clearance against them: a lens can lose part of its preferred
  // gap at an edge and still stay clear of the finger.
  final aboveClearance = focal.dy - above.bottom;
  final belowClearance = below.top - focal.dy;
  final leftClearance = focal.dx - left.right;
  final rightClearance = right.left - focal.dx;

  final fitsSurface = diameter <= bounds.width && diameter <= bounds.height;
  final aboveFits = fitsSurface && aboveClearance >= minLensFingerClearance;
  final belowFits = fitsSurface && belowClearance >= minLensFingerClearance;
  final leftFits = fitsSurface && leftClearance >= minLensFingerClearance;
  final rightFits = fitsSurface && rightClearance >= minLensFingerClearance;

  LensSide? preferred;
  if (aboveFits) {
    preferred = LensSide.above;
  } else if (belowFits) {
    preferred = LensSide.below;
  } else if (leftFits && rightFits) {
    // The roomier side keeps the lens farther from the finger.
    preferred = rightClearance >= leftClearance
        ? LensSide.right
        : LensSide.left;
  } else if (rightFits) {
    preferred = LensSide.right;
  } else if (leftFits) {
    preferred = LensSide.left;
  }

  var chosen = preferred;
  if (chosen == LensSide.above &&
      previousSide == LensSide.below &&
      belowFits &&
      aboveClearance < minLensFingerClearance + _switchBackMargin) {
    // Stay below until the above slot has real slack, not just one
    // pixel: a drag along the threshold must not oscillate.
    chosen = LensSide.below;
  } else if (chosen != null &&
      previousSide != null &&
      _isSide(chosen) &&
      _isSide(previousSide) &&
      ((previousSide == LensSide.left && leftFits) ||
          (previousSide == LensSide.right && rightFits))) {
    // Both horizontal candidates fit; keep the one already shown.
    chosen = previousSide;
  }

  if (chosen != null) {
    return LensPlacement(
      rect: _rectFor(chosen, above, below, left, right),
      side: chosen,
    );
  }

  // No candidate fits with clearance. Pick the clamped rectangle
  // that keeps the contact point farthest away.
  final candidates = <(LensSide, Rect)>[
    (LensSide.above, above),
    (LensSide.below, below),
    (LensSide.right, right),
    (LensSide.left, left),
  ];
  var best = candidates.first;
  var bestClearance = _pointRectDistance(focal, best.$2);
  for (final candidate in candidates.skip(1)) {
    final distance = _pointRectDistance(focal, candidate.$2);
    if (distance > bestClearance) {
      best = candidate;
      bestClearance = distance;
    }
  }
  // A drag through a region with no clear slot must not jump back
  // to the default side: keep the previous one when it is within a
  // few pixels of the best available clearance.
  if (previousSide != null) {
    final previous = candidates.firstWhere(
      (candidate) => candidate.$1 == previousSide,
    );
    if (_pointRectDistance(focal, previous.$2) >= bestClearance - 4) {
      best = previous;
    }
  }
  return LensPlacement(rect: best.$2, side: best.$1);
}

bool _isSide(LensSide side) => side == LensSide.left || side == LensSide.right;

Rect _rectFor(LensSide side, Rect above, Rect below, Rect left, Rect right) {
  switch (side) {
    case LensSide.above:
      return above;
    case LensSide.below:
      return below;
    case LensSide.left:
      return left;
    case LensSide.right:
      return right;
  }
}

double _pointRectDistance(Offset point, Rect rect) {
  final dx = math.max(
    rect.left - point.dx,
    math.max(0.0, point.dx - rect.right),
  );
  final dy = math.max(
    rect.top - point.dy,
    math.max(0.0, point.dy - rect.bottom),
  );
  return math.sqrt(dx * dx + dy * dy);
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
    this.contentMarkerRadius,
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

  /// Radius in content pixels of the arrow hole a release will
  /// create. Null hides the ghost marker; the crosshair still
  /// marks the exact point.
  final double? contentMarkerRadius;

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
              _Crosshair(
                holeRadius: contentMarkerRadius == null
                    ? null
                    : contentMarkerRadius! * scale,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The lens's readout (#203): a pill pinned inside the lens's
/// bottom edge, naming the value a release at the crosshair will
/// enter. Pure presentation — the caller supplies the label and
/// the colors from its own scoring path (the painted face and the
/// photo view each derive both), so the lens stays scoring-blind.
/// The text is a live region: screen readers announce the notation
/// as the crosshair crosses ring boundaries, which is exactly when
/// it changes.
class LensReadout extends StatelessWidget {
  const LensReadout({
    super.key,
    required this.label,
    this.background,
    this.foreground,
  });

  final String label;

  /// Pill colors — the caller's scoring vocabulary (the ring the
  /// crosshair sits in). Nulls fall back to the theme's inverse
  /// pair, which reads over any face color.
  final Color? background;
  final Color? foreground;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Semantics(
      liveRegion: true,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
        decoration: BoxDecoration(
          color: background ?? theme.colorScheme.inverseSurface,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Text(
          label,
          style: theme.textTheme.labelLarge?.copyWith(
            color: foreground ?? theme.colorScheme.onInverseSurface,
            fontWeight: FontWeight.w700,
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

  /// How far the lens center floats above the focal point when
  /// placed above. Grows with the diameter so the finger's
  /// clearance below the circle (lift − diameter / 2) stays at
  /// forty pixels.
  double get lift => diameter / 2 + lensFingerClearance;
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

/// The crosshair at the lens center, naming the exact point a
/// release will hit. When the surface has a physical marker scale,
/// a ghost of the arrow hole is drawn in the middle and the arms'
/// gap grows around it. The arms are muted light grey over a dark
/// under-stroke, so they read on any face color without competing
/// with the hole.
class _Crosshair extends StatelessWidget {
  const _Crosshair({this.holeRadius});

  /// The ghost hole's radius in lens pixels, already magnified.
  final double? holeRadius;

  @override
  Widget build(BuildContext context) => CustomPaint(
    size: Size.infinite,
    painter: _CrosshairPainter(holeRadius: holeRadius),
  );
}

class _CrosshairPainter extends CustomPainter {
  const _CrosshairPainter({this.holeRadius});

  final double? holeRadius;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final hole = holeRadius ?? 0;
    // Keep the arms clear of the ghost: the default gap suits a
    // bare crosshair, and it grows by a margin around the hole.
    final gap = math.max(7.0, hole + 4);
    final reach = gap + 15;
    if (hole > 0) {
      paintImpactMarker(canvas, center, hole, dimmed: false);
    }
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
      stroke(direction, 2, const Color(0xFFD8D8D8));
    }
  }

  @override
  bool shouldRepaint(_CrosshairPainter oldDelegate) =>
      oldDelegate.holeRadius != holeRadius;
}
