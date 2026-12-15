import 'dart:math' as math;
import 'dart:typed_data';

import 'package:image/image.dart' as img;
import 'package:material_ui/material_ui.dart';

import '../domain/holes.dart';
import '../domain/scoring.dart';
import '../domain/session.dart';
import '../domain/target_face.dart';
import '../photos/homography.dart';

/// Tap-to-score on the end photo, with perspective correction
/// (docs/DESIGN.md, Phase 1).
///
/// Calibration is user-guided: tap the outer ring's top, right,
/// bottom and left extremes — four point pairs determine the
/// homography from *photo-pixel* space to face space (the same
/// transform an automatic detector will solve in Phase 2, so this
/// doubles as its correction UI). Keeping the calibration in photo
/// pixels — not widget coordinates — makes it independent of the
/// current layout (rotate the phone and it stays valid) and hands
/// the recognizer exactly the transform it needs to rectify the
/// photo. Once calibrated, the face's rings are drawn warped over
/// the photo as feedback, and taps map through the transform into
/// the normal scoring pipeline.
///
/// Limitation (v1): on multi-spot faces the calibration covers the
/// spot you calibrate on (arrows are recorded with spot 0).
class PhotoScoringView extends StatefulWidget {
  const PhotoScoringView({
    super.key,
    required this.photoBytes,
    required this.face,
    required this.currentArrows,
    required this.knownHoles,
    required this.onArrow,
  });

  final Uint8List photoBytes;
  final TargetFace face;

  /// Arrows of the end in progress (bright markers).
  final List<ScoredArrow> currentArrows;

  /// Already-counted holes on the face in use (dimmed markers).
  final List<ArrowHole> knownHoles;

  /// Same contract as [TargetFaceView.onArrow], plus the provenance:
  /// taps on the photo are [ArrowSource.manual] for now — once
  /// recognition proposes candidates, confirming one will be
  /// `recognized` and any user-positioned arrow in that flow
  /// `corrected`.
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
  State<PhotoScoringView> createState() => _PhotoScoringViewState();
}

class _PhotoScoringViewState extends State<PhotoScoringView> {
  /// Calibration order: top, right, bottom, left of the outer ring;
  /// face-space y is screen-down, so the top edge is (0, -1).
  static const List<(double, double)> _facePoints = [
    (0.0, -1.0),
    (1.0, 0.0),
    (0.0, 1.0),
    (-1.0, 0.0),
  ];
  static const List<String> _labels = ['top', 'right', 'bottom', 'left'];

  /// Photo dimensions, from a header parse — the pixels themselves
  /// are only decoded when recognition runs.
  img.DecodeInfo? _photoInfo;

  /// Calibration taps, in photo-pixel space.
  final List<Offset> _calibrationPoints = [];

  /// Photo-pixel space → face space.
  Homography? _homography;
  String? _calibrationError;

  /// The BoxFit.contain mapping for the current layout, assigned
  /// during build — the painter draws through it, taps convert back.
  _PhotoDisplayTransform? _display;

  @override
  void initState() {
    super.initState();
    _photoInfo = _decodeInfo(widget.photoBytes);
  }

  @override
  void didUpdateWidget(PhotoScoringView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.photoBytes != widget.photoBytes) {
      // A new photo invalidates the calibration. (The scoring screen
      // keys this view by content hash, so this is belt-and-braces.)
      setState(() {
        _photoInfo = _decodeInfo(widget.photoBytes);
        _calibrationPoints.clear();
        _homography = null;
        _calibrationError = null;
      });
    }
  }

  static img.DecodeInfo? _decodeInfo(Uint8List bytes) =>
      img.findDecoderForData(bytes)?.startDecode(bytes);

  bool get _calibrating => _homography == null;

  void _handleTap(Offset position) {
    final display = _display;
    // An undecodable photo has no pixel space to map into; the
    // capture pipeline guarantees decodability, so this is a guard,
    // not a flow.
    if (display == null) return;
    final pixel = display.toPixel(position);
    if (_calibrating) {
      setState(() {
        _calibrationPoints.add(pixel);
        if (_calibrationPoints.length == _facePoints.length) {
          try {
            _homography = Homography.fromPointPairs([
              for (var i = 0; i < _facePoints.length; i++)
                HomographyPointPair(
                  photoX: _calibrationPoints[i].dx,
                  photoY: _calibrationPoints[i].dy,
                  faceX: _facePoints[i].$1,
                  faceY: _facePoints[i].$2,
                ),
            ]);
            _calibrationError = null;
          } on ArgumentError {
            _calibrationError =
                'Those points do not define a face — tap the four ring '
                'extremes again';
            _calibrationPoints.clear();
          }
        }
      });
      return;
    }
    final (u, v) = _homography!.apply(pixel.dx, pixel.dy);
    final score = scoreArrow(widget.face, u, v);
    widget.onArrow(score.value, score.isX, 0, u, v, ArrowSource.manual);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return GestureDetector(
      key: const ValueKey('photo-scoring-view'),
      behavior: HitTestBehavior.opaque,
      onTapUp: (details) => _handleTap(details.localPosition),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final info = _photoInfo;
          _display = (info == null)
              ? null
              : _PhotoDisplayTransform(
                  photoSize: Size(
                    info.width.toDouble(),
                    info.height.toDouble(),
                  ),
                  widgetSize: constraints.biggest,
                );
          return Stack(
            fit: StackFit.expand,
            children: [
              Image.memory(
                widget.photoBytes,
                fit: BoxFit.contain,
                gaplessPlayback: true,
              ),
              CustomPaint(
                painter: _PhotoOverlayPainter(
                  calibrationPoints: List.of(_calibrationPoints),
                  display: _display,
                  homography: _homography,
                  face: widget.face,
                  currentArrows: widget.currentArrows,
                  knownHoles: widget.knownHoles,
                ),
              ),
              if (_calibrating)
                Align(
                  alignment: Alignment.topCenter,
                  child: Padding(
                    padding: const EdgeInsets.all(8),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: theme.colorScheme.surfaceContainerHighest,
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Text(
                        _calibrationPrompt,
                        style: theme.textTheme.bodyMedium,
                      ),
                    ),
                  ),
                )
              else
                Align(
                  alignment: Alignment.topRight,
                  child: Padding(
                    padding: const EdgeInsets.all(8),
                    child: TextButton(
                      key: const ValueKey('recalibrate'),
                      onPressed: () => setState(() {
                        _calibrationPoints.clear();
                        _homography = null;
                        _calibrationError = null;
                      }),
                      child: const Text('recalibrate'),
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }

  String get _calibrationPrompt {
    if (_calibrationError != null) return _calibrationError!;
    final next = _calibrationPoints.length;
    return 'Tap the ${_labels[next]} edge of the outer ring '
        '(${next + 1} of ${_facePoints.length})';
  }
}

/// The `BoxFit.contain` mapping between photo pixels and widget
/// coordinates: the photo scales by the smaller axis ratio and
/// centers. Taps convert through [toPixel] (making the calibration
/// layout-independent); drawing maps back through [toWidget].
class _PhotoDisplayTransform {
  factory _PhotoDisplayTransform({
    required Size photoSize,
    required Size widgetSize,
  }) {
    final scale = math.min(
      widgetSize.width / photoSize.width,
      widgetSize.height / photoSize.height,
    );
    return _PhotoDisplayTransform._(
      scale: scale,
      offset: Offset(
        (widgetSize.width - photoSize.width * scale) / 2,
        (widgetSize.height - photoSize.height * scale) / 2,
      ),
    );
  }

  const _PhotoDisplayTransform._({required this.scale, required this.offset});

  /// Photo pixels per widget (logical) pixel.
  final double scale;

  /// Top-left of the contained photo, in widget coordinates.
  final Offset offset;

  /// Photo pixel → widget coordinate.
  Offset toWidget(Offset pixel) => pixel * scale + offset;

  /// Widget coordinate → photo pixel.
  Offset toPixel(Offset position) => (position - offset) / scale;
}

class _PhotoOverlayPainter extends CustomPainter {
  const _PhotoOverlayPainter({
    required this.calibrationPoints,
    required this.display,
    required this.homography,
    required this.face,
    required this.currentArrows,
    required this.knownHoles,
  });

  /// Calibration taps, in photo-pixel space.
  final List<Offset> calibrationPoints;
  final _PhotoDisplayTransform? display;

  /// Photo-pixel space → face space.
  final Homography? homography;
  final TargetFace face;
  final List<ScoredArrow> currentArrows;
  final List<ArrowHole> knownHoles;

  @override
  void paint(Canvas canvas, Size size) {
    final homography = this.homography;
    final display = this.display;
    if (homography == null || display == null) {
      _paintCalibrationCrosses(canvas, display);
      return;
    }

    // The face's rings, warped through the calibration, as feedback
    // that it is correct.
    final toPhoto = homography.inverse;
    final ringPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = const Color(0x99FFFFFF);
    for (var zone = 1; zone <= face.zoneCount; zone++) {
      _paintWarpedCircle(
        canvas,
        toPhoto,
        display,
        zone / face.zoneCount,
        ringPaint,
      );
    }
    if (face.hasXRing) {
      _paintWarpedCircle(
        canvas,
        toPhoto,
        display,
        0.5 / face.zoneCount,
        ringPaint,
      );
    }

    for (final hole in knownHoles) {
      _paintMarker(canvas, toPhoto, display, hole.x, hole.y, dimmed: true);
    }
    for (final arrow in currentArrows) {
      if (arrow.hasPosition) {
        _paintMarker(
          canvas,
          toPhoto,
          display,
          arrow.x!,
          arrow.y!,
          dimmed: false,
        );
      }
    }
  }

  void _paintWarpedCircle(
    Canvas canvas,
    Homography toPhoto,
    _PhotoDisplayTransform display,
    double radius,
    Paint paint,
  ) {
    const segments = 72;
    (double, double) map(double fx, double fy) {
      final (px, py) = toPhoto.apply(fx, fy);
      final widget = display.toWidget(Offset(px, py));
      return (widget.dx, widget.dy);
    }

    final start = map(0, -radius);
    final path = Path()..moveTo(start.$1, start.$2);
    for (var i = 1; i <= segments; i++) {
      final angle = 2 * math.pi * i / segments;
      final mapped = map(radius * math.sin(angle), -radius * math.cos(angle));
      path.lineTo(mapped.$1, mapped.$2);
    }
    canvas.drawPath(path, paint);
  }

  void _paintCalibrationCrosses(
    Canvas canvas,
    _PhotoDisplayTransform? display,
  ) {
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..color = const Color(0xEEFFFFFF);
    for (final point in calibrationPoints) {
      // Crosses are stored in photo pixels; without a display
      // transform (undecodable photo) there is nothing to draw.
      final widgetPoint = display?.toWidget(point);
      if (widgetPoint == null) continue;
      canvas.drawLine(
        widgetPoint - const Offset(8, 0),
        widgetPoint + const Offset(8, 0),
        paint,
      );
      canvas.drawLine(
        widgetPoint - const Offset(0, 8),
        widgetPoint + const Offset(0, 8),
        paint,
      );
    }
  }

  void _paintMarker(
    Canvas canvas,
    Homography toPhoto,
    _PhotoDisplayTransform display,
    double x,
    double y, {
    required bool dimmed,
  }) {
    final (px, py) = toPhoto.apply(x, y);
    final center = display.toWidget(Offset(px, py));
    canvas.drawCircle(
      center,
      5,
      Paint()
        ..color = dimmed ? const Color(0x55212121) : const Color(0xEEFAFAFA),
    );
    canvas.drawCircle(
      center,
      5,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5
        ..color = dimmed ? const Color(0x55212121) : const Color(0xEE212121),
    );
  }

  @override
  bool shouldRepaint(_PhotoOverlayPainter oldDelegate) =>
      oldDelegate.calibrationPoints.length != calibrationPoints.length ||
      oldDelegate.display != display ||
      oldDelegate.homography != homography ||
      oldDelegate.currentArrows != currentArrows ||
      oldDelegate.knownHoles != knownHoles;
}
