/// The density view of a session's impacts (#78, phase 1): the face
/// neutralized to recessive ring outlines on the theme surface, with
/// each spot's Gaussian-kernel density as the only filled color —
/// one sequential hue, transparent at zero to the brand gold at the
/// hot pole. Density is magnitude, never identity: no rainbow, and
/// the per-spot arrow count rides beside the color so no spot's
/// story is color-alone.
///
/// The face is neutralized on purpose: overlaid on the real colored
/// rings, any density hue would fight them — dark marks vanish on
/// the blue/black rings, light ones on white. Recessive outlines
/// make the rings the grid, and the density owns the surface. The
/// familiar colored face stays one toggle away (the points view).
///
/// Spots with fewer than [minDensityArrows] positioned arrows render
/// their points instead — a kernel estimate of three arrows is
/// noise wearing a chart costume.
library;

import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import '../domain/density.dart';
import '../domain/session.dart';
import '../domain/target_face.dart';
import '../l10n/app_localizations.dart';
import 'app_theme.dart';
import 'target_face_view.dart';

class ImpactDensityView extends StatefulWidget {
  const ImpactDensityView({
    super.key,
    required this.face,
    required this.spots,
    this.densityClip,
  });

  final TargetFace face;

  /// The session's positioned arrows, one list per spot in face
  /// order — spot-local, face-normalized, all of them.
  final List<List<ScoredArrow>> spots;

  /// A shared normalization point for comparable fields (#78 phase
  /// 3): null normalizes each spot at its own percentile; a value
  /// (typically the max of the halves' own clips) makes two views
  /// honestly comparable — a tighter group must not read as hotter.
  final double? densityClip;

  @override
  State<ImpactDensityView> createState() => _ImpactDensityViewState();
}

class _ImpactDensityViewState extends State<ImpactDensityView> {
  /// The decoded density images, one per spot (null where the spot
  /// fell below the small-n threshold). Built once per data or
  /// brightness change; the painter scales them to the spot circles.
  List<ui.Image?> _images = const [];

  /// The ramp's hot pole follows the theme: the deepened gold reads
  /// against light surfaces, the brushed gold against dark ones.
  Brightness _brightness = Brightness.light;
  int _generation = 0;

  @override
  void initState() {
    super.initState();
    _buildImages();
  }

  @override
  void didUpdateWidget(ImpactDensityView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.spots != widget.spots ||
        oldWidget.face != widget.face ||
        oldWidget.densityClip != widget.densityClip) {
      _buildImages();
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final brightness = Theme.brightnessOf(context);
    if (brightness != _brightness) {
      _brightness = brightness;
      _buildImages();
    }
  }

  /// Field → RGBA bytes → image, per spot. The field math is
  /// synchronous and cheap; only the decode is asynchronous, and the
  /// view paints the neutralized face until it lands. The generation
  /// guard keeps a superseded decode from clobbering a newer build.
  void _buildImages() {
    final generation = ++_generation;
    final images = List<ui.Image?>.filled(widget.spots.length, null);
    var pending = 0;
    for (var spot = 0; spot < widget.spots.length; spot++) {
      final field = spotDensity(widget.spots[spot], clip: widget.densityClip);
      if (field == null) continue;
      pending++;
      final bytes = _rampBytes(field);
      ui.decodeImageFromPixels(
        bytes,
        field.resolution,
        field.resolution,
        ui.PixelFormat.rgba8888,
        (image) {
          images[spot] = image;
          pending--;
          if (pending == 0 && mounted && generation == _generation) {
            setState(() => _images = images);
          }
        },
      );
    }
    if (pending == 0) _images = images;
  }

  /// The sequential ramp as pixels: one gold at an alpha that rises
  /// with the normalized density (a gentle gamma keeps the mid-range
  /// visible), fully transparent at zero. Lightness and alpha carry
  /// the magnitude together — never a hue change.
  Uint8List _rampBytes(DensityField field) {
    const gamma = 0.75;
    final hot = _brightness == Brightness.dark ? brandGold : brandGoldDark;
    // Flutter 3.50 deprecated the int channel getters; the double
    // .r/.g/.b are the source of truth. Loop-invariant, so hoisted
    // out of the per-pixel loop.
    final hotR = (hot.r * 255.0).round().clamp(0, 255);
    final hotG = (hot.g * 255.0).round().clamp(0, 255);
    final hotB = (hot.b * 255.0).round().clamp(0, 255);
    final bytes = Uint8List(field.raw.length * 4);
    for (var i = 0; i < field.raw.length; i++) {
      bytes[4 * i] = hotR;
      bytes[4 * i + 1] = hotG;
      bytes[4 * i + 2] = hotB;
      bytes[4 * i + 3] =
          (255 *
                  math.pow(
                    field.valueAt(i % field.resolution, i ~/ field.resolution),
                    gamma,
                  ))
              .round();
    }
    return bytes;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Semantics(
      label: AppLocalizations.of(context)!.densitySemantics,
      child: CustomPaint(
        key: const ValueKey('impact-density-view'),
        size: Size.infinite,
        painter: _DensityPainter(
          face: widget.face,
          images: _images,
          spots: widget.spots,
          surface: theme.colorScheme.surface,
          outline: theme.colorScheme.outlineVariant,
          label:
              theme.textTheme.labelSmall?.apply(
                color: theme.colorScheme.onSurfaceVariant,
              ) ??
              const TextStyle(fontSize: 11),
        ),
      ),
    );
  }
}

class _DensityPainter extends CustomPainter {
  const _DensityPainter({
    required this.face,
    required this.images,
    required this.spots,
    required this.surface,
    required this.outline,
    required this.label,
  });

  final TargetFace face;
  final List<ui.Image?> images;
  final List<List<ScoredArrow>> spots;
  final Color surface;
  final Color outline;
  final TextStyle label;

  @override
  void paint(Canvas canvas, Size size) {
    final layout = SpotLayout.of(size, face);
    for (var spot = 0; spot < layout.centers.length; spot++) {
      final center = layout.centers[spot];
      _paintNeutralFace(canvas, center, layout.radius);
      final image = spot < images.length ? images[spot] : null;
      if (image != null) {
        // The field covers [-1, 1]² around the spot; clip to the rim
        // so the square's corners never bleed onto the sheet.
        canvas.save();
        canvas.clipPath(
          Path()
            ..addOval(Rect.fromCircle(center: center, radius: layout.radius)),
        );
        canvas.drawImageRect(
          image,
          Rect.fromLTWH(0, 0, image.width.toDouble(), image.height.toDouble()),
          Rect.fromCircle(center: center, radius: layout.radius),
          Paint(),
        );
        canvas.restore();
      } else if (spot < spots.length) {
        // Small-n honesty: the spot's points, not a kernel costume.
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

  /// The recessive face: rings as 1px outlines on the surface — the
  /// grid, not the data.
  void _paintNeutralFace(Canvas canvas, Offset center, double radius) {
    canvas.drawCircle(center, radius, Paint()..color = surface);
    for (var zone = face.zoneCount - 1; zone >= 0; zone--) {
      canvas.drawCircle(
        center,
        radius * (zone + 1) / face.zoneCount,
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
          ..color = outline,
      );
    }
  }

  /// The spot's positioned-arrow count, tucked into the top-left
  /// inside the rim — the number beside the color, so the density is
  /// never color-alone.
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
  bool shouldRepaint(_DensityPainter oldDelegate) =>
      oldDelegate.face != face ||
      oldDelegate.images != images ||
      oldDelegate.surface != surface ||
      oldDelegate.outline != outline;
}
