/// The in-app capture surface (#117): live preview, a shutter, a
/// cancel — the surface #100's reticle lands on, and the door that
/// keeps the score-photograph loop inside the app. Captures JPEG
/// bytes in memory and pops with them; the system camera intent
/// remains the fallback for a controller that cannot start (decided
/// on #117: robustness — the capture loop must survive either path
/// failing).

library;

import 'dart:async' show unawaited;
import 'dart:typed_data';

import 'package:camera/camera.dart';
import 'package:material_symbols_icons/material_symbols_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';

/// What the capture screen decided.
sealed class CaptureScreenResult {
  const CaptureScreenResult();
}

/// A captured photo: JPEG bytes. Orientation is the pipeline's to
/// bake (processPhoto), not the screen's — the bytes carry whatever
/// the camera handed over.
class CapturedPhoto extends CaptureScreenResult {
  const CapturedPhoto(this.bytes);

  final Uint8List bytes;
}

/// The in-app camera could not start (or no camera exists) — hand
/// back to the system camera, which gets its own chance.
class FallbackToSystemCamera extends CaptureScreenResult {
  const FallbackToSystemCamera();
}

class CaptureScreen extends StatefulWidget {
  const CaptureScreen({super.key});

  @override
  State<CaptureScreen> createState() => _CaptureScreenState();
}

class _CaptureScreenState extends State<CaptureScreen>
    with WidgetsBindingObserver {
  CameraController? _controller;
  bool _permissionDenied = false;
  bool _capturing = false;
  bool _popped = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(_init());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    // The controller's dispose is async but Flutter's must not be —
    // the camera teardown runs to completion on its own (the QR
    // screen's discipline; the camera is an exclusive resource).
    final controller = _controller;
    if (controller != null) unawaited(controller.dispose());
    super.dispose();
  }

  /// The camera lifecycle: release the camera the moment the app
  /// leaves the foreground and re-initialize on return (the plugin's
  /// documented pattern — camera sessions do not survive being
  /// backgrounded on every device, and the QR scanner's camera must
  /// never find ours held). A denied permission is sticky: the
  /// re-init would only re-deny.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final controller = _controller;
    if (controller == null || !controller.value.isInitialized) return;
    switch (state) {
      case AppLifecycleState.inactive:
      case AppLifecycleState.paused:
      case AppLifecycleState.hidden:
        _controller = null;
        unawaited(controller.dispose());
      case AppLifecycleState.resumed:
        unawaited(_init());
      case AppLifecycleState.detached:
        break;
    }
  }

  Future<void> _init() async {
    try {
      final cameras = await availableCameras();
      CameraDescription? description;
      for (final camera in cameras) {
        if (camera.lensDirection == CameraLensDirection.back) {
          description = camera;
          break;
        }
      }
      description = description ?? (cameras.isEmpty ? null : cameras.first);
      if (description == null) {
        _fallback();
        return;
      }
      final controller = CameraController(
        description,
        // processPhoto is the authoritative resizer (#71's story) —
        // the preset only bounds what the sensor hands over.
        ResolutionPreset.high,
        enableAudio: false,
        imageFormatGroup: ImageFormatGroup.jpeg,
      );
      try {
        await controller.initialize();
      } on CameraException catch (error) {
        unawaited(controller.dispose());
        // The plugin's error codes are implementation-defined and
        // undocumented — classify defensively: permission-shaped
        // codes get the guidance UI, everything else hands back to
        // the system camera.
        final code = error.code.toLowerCase();
        if (code.contains('permission') || code.contains('access')) {
          if (mounted) setState(() => _permissionDenied = true);
        } else {
          _fallback();
        }
        return;
      }
      if (!mounted) {
        unawaited(controller.dispose());
        return;
      }
      setState(() => _controller = controller);
    } on CameraException {
      _fallback();
    }
  }

  /// The robustness hand-back (#117): pop with the fallback signal —
  /// the caller launches the system camera and says so.
  void _fallback() {
    if (!mounted || _popped) return;
    _popped = true;
    Navigator.of(context).pop(const FallbackToSystemCamera());
  }

  Future<void> _capture() async {
    final controller = _controller;
    if (controller == null || !controller.value.isInitialized || _capturing) {
      return;
    }
    setState(() => _capturing = true);
    try {
      final file = await controller.takePicture();
      final bytes = await file.readAsBytes();
      if (!mounted) return;
      // One pop per screen (the QR screen's discipline): the route
      // may already be leaving when the shot lands.
      final route = ModalRoute.of(context);
      if (_popped || route == null || !route.isCurrent) return;
      _popped = true;
      Navigator.of(context).pop(CapturedPhoto(bytes));
    } on CameraException {
      // A failed shot is not a failed session — stay on the screen,
      // ready to retry.
      if (mounted) setState(() => _capturing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final controller = _controller;

    final Widget body;
    if (_permissionDenied) {
      body = _permissionPanel(l10n);
    } else if (controller == null) {
      body = const Center(
        key: ValueKey('capture-loading'),
        child: CircularProgressIndicator(color: Colors.white),
      );
    } else {
      body = Stack(
        fit: StackFit.expand,
        children: [
          Center(child: CameraPreview(controller)),
          // #100: the framing guide — corner brackets marking the
          // centered box the selection's frame-center prior
          // rewards, so the target the user frames IS the centered
          // one. A guide, never a gate: off-reticle photos score
          // identically — the prior and the type check aim the
          // chain regardless.
          const IgnorePointer(
            child: ExcludeSemantics(
              child: Align(
                alignment: Alignment.center,
                child: CaptureReticle(),
              ),
            ),
          ),
          SafeArea(
            child: Align(
              alignment: Alignment.topLeft,
              child: IconButton(
                key: const ValueKey('capture-cancel'),
                tooltip: l10n.cancel,
                icon: const Icon(Symbols.close_rounded),
                color: Colors.white,
                onPressed: () => Navigator.of(context).pop(),
              ),
            ),
          ),
          SafeArea(
            child: Align(
              alignment: Alignment.bottomCenter,
              child: Padding(
                padding: const EdgeInsets.only(bottom: 24),
                child: Semantics(
                  // Its own node — without the container the
                  // annotations merge into the surface ancestor
                  // (#112's lesson).
                  container: true,
                  button: true,
                  label: l10n.takePhoto,
                  child: Material(
                    color: Colors.white,
                    shape: const CircleBorder(),
                    clipBehavior: Clip.antiAlias,
                    child: InkWell(
                      key: const ValueKey('capture-shutter'),
                      onTap: _capturing ? null : _capture,
                      child: SizedBox(
                        width: 72,
                        height: 72,
                        child: Center(
                          child: _capturing
                              ? const SizedBox(
                                  width: 28,
                                  height: 28,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 3,
                                  ),
                                )
                              : const Icon(
                                  Symbols.photo_camera_rounded,
                                  color: Colors.black,
                                  size: 36,
                                ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      );
    }
    return Scaffold(backgroundColor: Colors.black, body: body);
  }

  /// Permission denied: guidance, not a dead end — the gallery door
  /// stays one sheet away (cancel returns there).
  Widget _permissionPanel(AppLocalizations l10n) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Symbols.no_photography_rounded,
              size: 48,
              color: Colors.white,
            ),
            const SizedBox(height: 16),
            Text(
              key: const ValueKey('capture-permission-denied'),
              l10n.cameraPermissionMessage,
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.white),
            ),
            const SizedBox(height: 16),
            FilledButton(
              key: const ValueKey('capture-permission-cancel'),
              onPressed: () => Navigator.of(context).pop(),
              child: Text(l10n.cancel),
            ),
          ],
        ),
      ),
    );
  }
}

/// #100's framing guide: four corner brackets marking the centered
/// box — "frame the face in the box" — so the selection's
/// frame-center prior is true by construction. Decorative by
/// design: no gate, no wiring, no recognition-layer knowledge; the
/// photo scores identically however it was framed.
class CaptureReticle extends StatelessWidget {
  const CaptureReticle({super.key});

  /// The box's side, as a fraction of the shorter available
  /// dimension: a face filling this much of the frame calibrates
  /// well (the rim stays resolvable), and the box's center marks
  /// exactly what the prior rewards.
  static const double sideFraction = 2 / 3;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final side = constraints.biggest.shortestSide * sideFraction;
        return SizedBox.fromSize(
          size: Size.square(side),
          child: CustomPaint(
            key: const ValueKey('capture-reticle'),
            painter: _ReticlePainter(),
          ),
        );
      },
    );
  }
}

/// The brackets: a dual stroke — a dark halo beneath a bright core
/// — so the guide reads on any background, face color or club-hall
/// wall (#104's lesson from the ring overlays).
class _ReticlePainter extends CustomPainter {
  static const _cornerFraction = 0.2;

  @override
  void paint(Canvas canvas, Size size) {
    final halo = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 5
      ..strokeCap = StrokeCap.round
      ..color = const Color(0x99000000);
    final core = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round
      ..color = const Color(0xFFFFFFFF);

    final corner = size.shortestSide * _cornerFraction;
    // One bracket: two strokes from the corner point along the
    /// box's edges.
    void bracket(Offset at, Offset alongWidth, Offset alongHeight) {
      for (final paint in [halo, core]) {
        canvas.drawLine(at, at + alongWidth * corner, paint);
        canvas.drawLine(at, at + alongHeight * corner, paint);
      }
    }

    bracket(Offset.zero, const Offset(1, 0), const Offset(0, 1));
    bracket(Offset(size.width, 0), const Offset(-1, 0), const Offset(0, 1));
    bracket(Offset(0, size.height), const Offset(1, 0), const Offset(0, -1));
    bracket(
      Offset(size.width, size.height),
      const Offset(-1, 0),
      const Offset(0, -1),
    );
  }

  @override
  bool shouldRepaint(_ReticlePainter oldDelegate) => false;
}
