import 'dart:math' as math;
import 'dart:typed_data';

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
/// homography from view space to face space (the same transform an
/// automatic detector will solve in Phase 2, so this doubles as its
/// correction UI). Once calibrated, the face's rings are drawn warped
/// over the photo as feedback, and taps map through the transform
/// into the normal scoring pipeline.
///
/// Limitations (v1): the calibration lives in view space, so it is
/// tied to the current layout — rotate and you recalibrate; and on
/// multi-spot faces the calibration covers the spot you calibrate on
/// (arrows are recorded with spot 0).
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

  /// Same contract as [TargetFaceView.onArrow].
  final void Function(int value, bool isX, int spot, double x, double y)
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

  final List<Offset> _calibrationPoints = [];
  Homography? _homography;
  String? _calibrationError;

  bool get _calibrating => _homography == null;

  void _handleTap(Offset position) {
    if (_calibrating) {
      setState(() {
        _calibrationPoints.add(position);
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
    final (u, v) = _homography!.apply(position.dx, position.dy);
    final score = scoreArrow(widget.face, u, v);
    widget.onArrow(score.value, score.isX, 0, u, v);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return GestureDetector(
      key: const ValueKey('photo-scoring-view'),
      behavior: HitTestBehavior.opaque,
      onTapUp: (details) => _handleTap(details.localPosition),
      child: Stack(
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

class _PhotoOverlayPainter extends CustomPainter {
  const _PhotoOverlayPainter({
    required this.calibrationPoints,
    required this.homography,
    required this.face,
    required this.currentArrows,
    required this.knownHoles,
  });

  final List<Offset> calibrationPoints;
  final Homography? homography;
  final TargetFace face;
  final List<ScoredArrow> currentArrows;
  final List<ArrowHole> knownHoles;

  @override
  void paint(Canvas canvas, Size size) {
    final homography = this.homography;
    if (homography == null) {
      _paintCalibrationCrosses(canvas);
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
      _paintWarpedCircle(canvas, toPhoto, zone / face.zoneCount, ringPaint);
    }
    if (face.hasXRing) {
      _paintWarpedCircle(canvas, toPhoto, 0.5 / face.zoneCount, ringPaint);
    }

    for (final hole in knownHoles) {
      _paintMarker(canvas, toPhoto, hole.x, hole.y, dimmed: true);
    }
    for (final arrow in currentArrows) {
      if (arrow.hasPosition) {
        _paintMarker(canvas, toPhoto, arrow.x!, arrow.y!, dimmed: false);
      }
    }
  }

  void _paintWarpedCircle(
    Canvas canvas,
    Homography toPhoto,
    double radius,
    Paint paint,
  ) {
    const segments = 72;
    final start = toPhoto.apply(0, -radius);
    final path = Path()..moveTo(start.$1, start.$2);
    for (var i = 1; i <= segments; i++) {
      final angle = 2 * math.pi * i / segments;
      final mapped = toPhoto.apply(
        radius * math.sin(angle),
        -radius * math.cos(angle),
      );
      path.lineTo(mapped.$1, mapped.$2);
    }
    canvas.drawPath(path, paint);
  }

  void _paintCalibrationCrosses(Canvas canvas) {
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..color = const Color(0xEEFFFFFF);
    for (final point in calibrationPoints) {
      canvas.drawLine(
        point - const Offset(8, 0),
        point + const Offset(8, 0),
        paint,
      );
      canvas.drawLine(
        point - const Offset(0, 8),
        point + const Offset(0, 8),
        paint,
      );
    }
  }

  void _paintMarker(
    Canvas canvas,
    Homography toPhoto,
    double x,
    double y, {
    required bool dimmed,
  }) {
    final (px, py) = toPhoto.apply(x, y);
    final center = Offset(px, py);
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
      oldDelegate.homography != homography ||
      oldDelegate.currentArrows != currentArrows ||
      oldDelegate.knownHoles != knownHoles;
}
