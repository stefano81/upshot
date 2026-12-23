/// The in-app capture screen (#117) — the surface #100's reticle
/// lands on. The platform-interface fake pattern (photo_capture_test
/// fakes the picker the same way): a fake camera drives the screen's
/// states — ready, permission-denied, the system-camera hand-back,
/// capture, cancellation — with the real pipeline behind the shots.

library;

import 'dart:async';
import 'dart:typed_data';

import 'package:camera_platform_interface/camera_platform_interface.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker_platform_interface/image_picker_platform_interface.dart';
import 'package:material_ui/material_ui.dart';
import 'package:upshot/photos/photo_store.dart';
import 'package:upshot/photos/run_record.dart';
import 'package:upshot/ui/photo_scoring_view.dart'
    show recognitionRunnerProvider;
import 'package:upshot/ui/session_controller.dart';

import 'fake_repository.dart';
import 'photo_capture_test.dart' show captureIcon, grayPhoto;
import 'scoring_flow_test.dart' show pumpApp, startRound;

/// The fake camera: one back camera that initializes (unless
/// [initializeError] is set) and photographs [photo] (unless
/// [captureError] is set). Streams that must never complete early
/// stay open — the controller's `.first` listeners would otherwise
/// throw into an unawaited future.
class _FakeCameraPlatform extends CameraPlatform {
  _FakeCameraPlatform({this.photo, this.initializeError, this.captureError});

  final Uint8List? photo;
  final CameraException? initializeError;
  final CameraException? captureError;

  int disposed = 0;
  // Never closed on purpose: the controller's `.first` listener must
  // stay pending, not error into an unawaited future.
  // ignore: close_sinks
  StreamController<CameraErrorEvent>? _errors;

  @override
  Future<List<CameraDescription>> availableCameras() async => [
    const CameraDescription(
      name: 'back',
      lensDirection: CameraLensDirection.back,
      sensorOrientation: 90,
    ),
  ];

  @override
  Future<int> createCameraWithSettings(
    CameraDescription description,
    MediaSettings mediaSettings,
  ) async => 7;

  @override
  Future<void> initializeCamera(
    int cameraId, {
    ImageFormatGroup imageFormatGroup = ImageFormatGroup.unknown,
  }) async {
    final error = initializeError;
    if (error != null) throw error;
  }

  @override
  Stream<CameraInitializedEvent> onCameraInitialized(int cameraId) async* {
    yield CameraInitializedEvent(
      cameraId,
      640,
      480,
      ExposureMode.auto,
      false,
      FocusMode.auto,
      false,
    );
  }

  @override
  Stream<CameraErrorEvent> onCameraError(int cameraId) =>
      (_errors ??= StreamController<CameraErrorEvent>.broadcast()).stream;

  @override
  Stream<DeviceOrientationChangedEvent> onDeviceOrientationChanged() =>
      Stream<DeviceOrientationChangedEvent>.empty();

  @override
  Widget buildPreview(int cameraId) =>
      const SizedBox(key: ValueKey('fake-camera-preview'));

  @override
  Future<XFile> takePicture(int cameraId) async {
    final error = captureError;
    if (error != null) throw error;
    return XFile.fromData(photo!);
  }

  @override
  Future<void> dispose(int cameraId) async {
    disposed++;
  }
}

/// A picker that records its sources — the fallback test's witness
/// that the system-camera door actually opened.
class _RecordingPicker extends ImagePickerPlatform {
  final sources = <ImageSource>[];

  @override
  Future<XFile?> getImage({
    required ImageSource source,
    double? maxWidth,
    double? maxHeight,
    int? imageQuality,
    CameraDevice preferredCameraDevice = CameraDevice.rear,
  }) async {
    sources.add(source);
    return XFile.fromData(grayPhoto());
  }
}

/// Opens the capture sheet and takes the camera door.
Future<void> openCaptureScreen(WidgetTester tester) async {
  await tester.tap(find.byKey(const ValueKey('capture-photo')));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(const ValueKey('take-photo')));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('captures through the pipeline end to end', (tester) async {
    final repository = FakeSessionRepository();
    final photoStore = _RecordingPhotoStore();
    final camera = _FakeCameraPlatform(photo: grayPhoto());
    CameraPlatform.instance = camera;

    await pumpApp(
      tester,
      repository: repository,
      extraOverrides: [
        photoStoreProvider.overrideWithValue(photoStore),
        durablePhotoStoreProvider.overrideWithValue(photoStore),
        recognitionRunnerProvider.overrideWithValue(_runInline),
      ],
    );
    await startRound(tester);

    await openCaptureScreen(tester);
    expect(find.byKey(const ValueKey('fake-camera-preview')), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('capture-shutter')));
    await tester.pumpAndSettle();

    // The shot ran the whole pipeline: processed and stored, row
    // attached to the end, photo scoring open on it.
    expect(photoStore.stored, hasLength(1));
    final session = repository.sessions.values.single;
    expect(repository.endPhotos[session.currentEndId], isNotNull);
    expect(find.byKey(const ValueKey('photo-scoring-view')), findsOneWidget);
    expect(captureIcon(tester).fill, 1.0);
    // The camera was released with the screen.
    expect(camera.disposed, greaterThanOrEqualTo(1));
  });

  testWidgets('cancelling the capture changes nothing', (tester) async {
    final repository = FakeSessionRepository();
    final photoStore = _RecordingPhotoStore();
    CameraPlatform.instance = _FakeCameraPlatform(photo: grayPhoto());

    await pumpApp(
      tester,
      repository: repository,
      extraOverrides: [
        photoStoreProvider.overrideWithValue(photoStore),
        durablePhotoStoreProvider.overrideWithValue(photoStore),
      ],
    );
    await startRound(tester);

    await openCaptureScreen(tester);
    await tester.tap(find.byKey(const ValueKey('capture-cancel')));
    await tester.pumpAndSettle();

    expect(photoStore.stored, isEmpty);
    expect(repository.endPhotos, isEmpty);
    expect(captureIcon(tester).fill, 0.0);
  });

  testWidgets('the reticle marks the centered frame (#100)', (tester) async {
    final repository = FakeSessionRepository();
    final photoStore = _RecordingPhotoStore();
    CameraPlatform.instance = _FakeCameraPlatform(photo: grayPhoto());

    await pumpApp(
      tester,
      repository: repository,
      extraOverrides: [
        photoStoreProvider.overrideWithValue(photoStore),
        durablePhotoStoreProvider.overrideWithValue(photoStore),
      ],
    );
    await startRound(tester);

    await openCaptureScreen(tester);
    final rect = tester.getRect(find.byKey(const ValueKey('capture-reticle')));

    // Two thirds of the shorter dimension of the 800x600 test
    // surface, dead center — the region the selection's
    // frame-center prior rewards, marked so the framed target IS
    // the centered one. A guide: the shutter stays reachable
    // through it, and off-reticle photos score identically.
    expect(rect.width, closeTo(400, 0.1));
    expect(rect.height, closeTo(400, 0.1));
    expect(rect.center.dx, closeTo(400, 0.1));
    expect(rect.center.dy, closeTo(300, 0.1));
  });

  testWidgets('permission denial shows guidance, not a dead end', (
    tester,
  ) async {
    final repository = FakeSessionRepository();
    final photoStore = _RecordingPhotoStore();
    final camera = _FakeCameraPlatform(
      photo: grayPhoto(),
      initializeError: CameraException('permissionDenied', 'denied'),
    );
    CameraPlatform.instance = camera;

    await pumpApp(
      tester,
      repository: repository,
      extraOverrides: [
        photoStoreProvider.overrideWithValue(photoStore),
        durablePhotoStoreProvider.overrideWithValue(photoStore),
      ],
    );
    await startRound(tester);

    await openCaptureScreen(tester);
    expect(
      find.byKey(const ValueKey('capture-permission-denied')),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey('fake-camera-preview')), findsNothing);

    // Cancel returns to the sheet — the gallery door stays open.
    await tester.tap(find.byKey(const ValueKey('capture-permission-cancel')));
    await tester.pumpAndSettle();
    expect(photoStore.stored, isEmpty);
    // The failed controller was still released.
    expect(camera.disposed, greaterThanOrEqualTo(1));
  });

  testWidgets('a camera that cannot start hands back to the system camera', (
    tester,
  ) async {
    final repository = FakeSessionRepository();
    final photoStore = _RecordingPhotoStore();
    final camera = _FakeCameraPlatform(
      photo: grayPhoto(),
      initializeError: CameraException('cameraError', 'busy'),
    );
    CameraPlatform.instance = camera;
    final picker = _RecordingPicker();
    ImagePickerPlatform.instance = picker;

    await pumpApp(
      tester,
      repository: repository,
      extraOverrides: [
        photoStoreProvider.overrideWithValue(photoStore),
        durablePhotoStoreProvider.overrideWithValue(photoStore),
        recognitionRunnerProvider.overrideWithValue(_runInline),
      ],
    );
    await startRound(tester);

    // The screen hands back on its own — no dead spinner.
    await openCaptureScreen(tester);
    await tester.pumpAndSettle();

    // The hand-back said itself, and the system camera got the shot:
    // its photo ran the same pipeline.
    expect(find.textContaining('In-app camera unavailable'), findsOneWidget);
    expect(picker.sources, [ImageSource.camera]);
    expect(photoStore.stored, hasLength(1));
    expect(find.byKey(const ValueKey('photo-scoring-view')), findsOneWidget);
  });

  testWidgets('a failed shot stays on the screen, ready to retry', (
    tester,
  ) async {
    final repository = FakeSessionRepository();
    final photoStore = _RecordingPhotoStore();
    CameraPlatform.instance = _FakeCameraPlatform(
      photo: grayPhoto(),
      captureError: CameraException('takePictureFailed', 'busy'),
    );

    await pumpApp(
      tester,
      repository: repository,
      extraOverrides: [
        photoStoreProvider.overrideWithValue(photoStore),
        durablePhotoStoreProvider.overrideWithValue(photoStore),
      ],
    );
    await startRound(tester);

    await openCaptureScreen(tester);
    await tester.tap(find.byKey(const ValueKey('capture-shutter')));
    await tester.pumpAndSettle();

    // Still on the capture screen — a failed shot is not a failed
    // session — and nothing stored.
    expect(find.byKey(const ValueKey('capture-shutter')), findsOneWidget);
    expect(photoStore.stored, isEmpty);
  });
}

/// Widget tests run under fake-async, which cannot host the real
/// isolates the app runs recognition in.
Future<T> _runInline<T>(FutureOr<T> Function() work) => Future.sync(work);

/// In-memory PhotoStore: no file I/O under the fake-async clock.
class _RecordingPhotoStore implements PhotoStore {
  final stored = <String, Uint8List>{};

  @override
  Future<String> put(Uint8List bytes) async {
    final hash = 'hash${stored.length}';
    stored[hash] = bytes;
    return hash;
  }

  @override
  Future<Uint8List?> get(String contentHash) async => stored[contentHash];

  @override
  Future<void> delete(String contentHash) async {
    stored.remove(contentHash);
  }

  @override
  Future<void> clear() async {
    stored.clear();
  }

  @override
  Future<bool> exists(String contentHash) async =>
      stored.containsKey(contentHash);

  @override
  Future<void> appendRunRecord(String contentHash, RunRecord record) async {}

  @override
  Future<List<RunRecord>> runRecords(String contentHash) async => const [];

  @override
  Future<List<String>> photoHashesWithRunRecords() async => const [];

  @override
  Future<void> replaceRunRecords(
    String contentHash,
    List<RunRecord> records,
  ) async {}
}
