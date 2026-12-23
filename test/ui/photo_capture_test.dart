import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:image_picker_platform_interface/image_picker_platform_interface.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus_platform_interface/share_plus_platform_interface.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:upshot/photos/photo_store.dart';
import 'package:upshot/photos/run_record.dart';
import 'package:upshot/ui/photo_scoring_view.dart'
    show recognitionRunnerProvider;
import 'package:upshot/ui/session_controller.dart';

import 'fake_repository.dart';
import 'scoring_flow_test.dart' show pumpApp, startRound;

/// Returns picker "results" for the capture pipeline.
class _MockImagePicker extends ImagePickerPlatform {
  _MockImagePicker(this.file);

  /// Mutable so a retake test can hand over a second photo.
  XFile file;

  /// What the app asked the platform for (#71): the ingestion
  /// bound at the source — and the JPEG request (#23): both
  /// platforms re-encode through their codecs when quality is set,
  /// which is where a HEIC pick converts.
  double? sawMaxWidth;
  double? sawMaxHeight;
  int? sawImageQuality;

  @override
  Future<XFile?> getImage({
    required ImageSource source,
    double? maxWidth,
    double? maxHeight,
    int? imageQuality,
    CameraDevice preferredCameraDevice = CameraDevice.rear,
  }) async {
    sawMaxWidth = maxWidth;
    sawMaxHeight = maxHeight;
    sawImageQuality = imageQuality;
    return file;
  }
}

/// In-memory PhotoStore: no file I/O under the fake-async clock.
class _FakePhotoStore implements PhotoStore {
  final stored = <String, Uint8List>{};
  final runRecordsByHash = <String, List<RunRecord>>{};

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
    runRecordsByHash.remove(contentHash);
  }

  @override
  Future<void> clear() async {
    stored.clear();
    runRecordsByHash.clear();
  }

  @override
  Future<bool> exists(String contentHash) async =>
      stored.containsKey(contentHash);

  @override
  Future<void> appendRunRecord(String contentHash, RunRecord record) async =>
      runRecordsByHash.putIfAbsent(contentHash, () => []).add(record);

  @override
  Future<List<RunRecord>> runRecords(String contentHash) async =>
      List.of(runRecordsByHash[contentHash] ?? const []);

  @override
  Future<void> replaceRunRecords(
    String contentHash,
    List<RunRecord> records,
  ) async => runRecordsByHash[contentHash] = List.of(records);

  @override
  Future<List<String>> photoHashesWithRunRecords() async =>
      runRecordsByHash.keys.toList();
}

/// The capture button's camera icon — Material Symbols expresses
/// the photo-attached state through the variable-font fill axis
/// (1.0 filled, 0.0 outlined) instead of separate icon constants.
Icon captureIcon(WidgetTester tester) => tester.widget<Icon>(
  find.descendant(
    of: find.byKey(const ValueKey('capture-photo')),
    matching: find.byType(Icon),
  ),
);

/// Featureless mid-gray JPEG: processPhoto accepts it, the
/// calibration chain finds nothing, and the layout check reads
/// can't-verify — proceed (#62) — so the record-pipeline tests
/// exercise the flow, not the face. (Black would classify as the
/// black zone and the check would reject the "face".)
Uint8List grayPhoto() {
  final photo = img.Image(width: 640, height: 480, numChannels: 3);
  img.fillRect(
    photo,
    x1: 0,
    y1: 0,
    x2: 639,
    y2: 479,
    color: img.ColorRgb8(128, 128, 128),
  );
  return Uint8List.fromList(img.encodeJpg(photo));
}

/// Widget tests run under fake-async, which cannot host the real
/// isolates the app runs recognition in — recognitionRunnerProvider
/// is the app-level seam for the inline substitute (the view-level
/// tests hand theirs to the constructor).
Future<T> _runInline<T>(FutureOr<T> Function() work) => Future.sync(work);

void main() {
  testWidgets('capturing an end photo runs the full pipeline', (tester) async {
    final repository = FakeSessionRepository();
    final photoStore = _FakePhotoStore();
    // A real (tiny) JPEG so processPhoto accepts it.
    final jpeg = grayPhoto();
    final picker = _MockImagePicker(XFile.fromData(jpeg));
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

    // No photo yet: the camera icon is in its outlined state.
    expect(captureIcon(tester).fill, 0.0);

    await tester.tap(find.byKey(const ValueKey('capture-photo')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('pick-photo')));
    await tester.pump();
    await tester.pumpAndSettle();

    // The pipeline ran: bytes processed and stored, row attached to
    // the current end, and the icon flipped to "attached".
    expect(photoStore.stored, hasLength(1));
    // The picker bound what it handed over (#71): the platform
    // scales before the bytes reach Dart.
    expect(picker.sawMaxWidth, 2048);
    expect(picker.sawMaxHeight, 2048);
    // The JPEG request (#23): the platform converts what the
    // pure-Dart pipeline cannot decode.
    expect(picker.sawImageQuality, 92);
    final processed = photoStore.stored.values.single;
    final decoded = img.decodeJpg(processed)!;
    expect(decoded.width, 640);
    expect(decoded.height, 480);

    final session = repository.sessions.values.single;
    expect(repository.endPhotos[session.currentEndId], isNotNull);
    expect(captureIcon(tester).fill, 1.0);

    // A confirmed capture opens photo scoring by itself: no second
    // trip through the camera sheet.
    final view = find.byKey(const ValueKey('photo-scoring-view'));
    expect(view, findsOneWidget);
    final rect = tester.getRect(view);
    // The 640x480 photo is letterboxed into the view; calibration
    // works in view space regardless.
    for (final offset in const [
      Offset(0, -80),
      Offset(80, 0),
      Offset(0, 80),
      Offset(-80, 0),
    ]) {
      await tester.tapAt(rect.center + offset);
      await tester.pump();
    }
    await tester.tapAt(rect.center);
    await tester.pumpAndSettle();

    // A centered tap on the 18 m triple is a plain 10 — the face
    // has no X ring (#17).
    expect(find.text('10'), findsWidgets);
    expect(
      repository.sessions.values.single.currentEndArrows.single.isX,
      isFalse,
    );
  });

  // #111: a retake replaces the end's photo — visibly. The scores
  // stay with the end (the run records live on each photo's sidecar
  // by hash); the harm is the silent swap, so the swap says itself.
  testWidgets('a retake replaces the attached photo, and says so', (
    tester,
  ) async {
    final repository = FakeSessionRepository();
    final photoStore = _FakePhotoStore();
    final picker = _MockImagePicker(XFile.fromData(grayPhoto()));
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

    // The harm scenario: an arrow already scored on the end.
    await tester.tap(find.byKey(const ValueKey('pad-10')));
    await tester.pump();

    // The first capture attaches.
    await tester.tap(find.byKey(const ValueKey('capture-photo')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('pick-photo')));
    await tester.pump();
    await tester.pumpAndSettle();
    final endId = repository.sessions.values.single.currentEndId;
    final firstHash = repository.endPhotos[endId]!.contentHash;
    expect(photoStore.stored, hasLength(1));

    // The retake: a different photo through the same sheet.
    final otherGray = img.Image(width: 640, height: 480, numChannels: 3);
    img.fillRect(
      otherGray,
      x1: 0,
      y1: 0,
      x2: 639,
      y2: 479,
      color: img.ColorRgb8(120, 120, 120),
    );
    picker.file = XFile.fromData(Uint8List.fromList(img.encodeJpg(otherGray)));
    await tester.tap(find.byKey(const ValueKey('capture-photo')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('pick-photo')));
    await tester.pump();
    await tester.pumpAndSettle();

    // The swap happened: two photos in the store, the end pointing
    // at the second — and the scored arrow stayed with the end.
    expect(photoStore.stored, hasLength(2));
    expect(repository.endPhotos[endId]!.contentHash, isNot(firstHash));
    expect(repository.sessions.values.single.currentEndArrows, hasLength(1));

    // And it said so — the transient note, not silence.
    expect(find.text("Photo replaced — the end's scores stay"), findsOneWidget);
  });

  testWidgets('an unusable photo is reported, not swallowed', (tester) async {
    final repository = FakeSessionRepository();
    final photoStore = _FakePhotoStore();
    // Bytes no decoder claims — the shape of a format the pure-Dart
    // image package cannot read (a camera saving HEIC, say).
    ImagePickerPlatform.instance = _MockImagePicker(
      XFile.fromData(Uint8List.fromList([0, 1, 2, 3])),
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

    await tester.tap(find.byKey(const ValueKey('capture-photo')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('pick-photo')));
    await tester.pump();
    await tester.pumpAndSettle();

    // Nothing was stored or attached...
    expect(photoStore.stored, isEmpty);
    expect(repository.endPhotos, isEmpty);
    // ...the icon did not flip...
    expect(captureIcon(tester).fill, 0.0);
    // ...photo scoring did not open...
    expect(find.byKey(const ValueKey('photo-scoring-view')), findsNothing);
    // ...and the failure said so, instead of looking like a no-op.
    expect(find.textContaining('Could not use that photo'), findsOneWidget);
  });

  // #23's residue: both platforms convert HEIC picks to JPEG when
  // quality/resize parameters are set (the request the pipeline
  // test pins), and the in-app camera (#117) shoots JPEG by
  // construction — so an unconverted HEIC reaches the pipeline only
  // from a device whose platform decoder cannot read the file. That
  // case fails loudly with the same report, never silently.
  testWidgets(
    'a HEIC the platform could not convert is reported, not swallowed',
    (tester) async {
      final repository = FakeSessionRepository();
      final photoStore = _FakePhotoStore();
      // A minimal ISOBMFF header: a real 'ftyp' box with the 'heic'
      // brand — the signature the pure-Dart decoders reject.
      final heic = Uint8List.fromList([
        0x00, 0x00, 0x00, 0x18, // box size
        0x66, 0x74, 0x79, 0x70, // 'ftyp'
        0x68, 0x65, 0x69, 0x63, // major brand 'heic'
        0x00, 0x00, 0x00, 0x00, 0x6d, 0x69, 0x66, 0x31, 0x68, 0x65, 0x69, 0x63,
      ]);
      ImagePickerPlatform.instance = _MockImagePicker(XFile.fromData(heic));

      await pumpApp(
        tester,
        repository: repository,
        extraOverrides: [
          photoStoreProvider.overrideWithValue(photoStore),
          durablePhotoStoreProvider.overrideWithValue(photoStore),
        ],
      );
      await startRound(tester);

      await tester.tap(find.byKey(const ValueKey('capture-photo')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('pick-photo')));
      await tester.pump();
      await tester.pumpAndSettle();

      expect(photoStore.stored, isEmpty);
      expect(repository.endPhotos, isEmpty);
      expect(find.textContaining('Could not use that photo'), findsOneWidget);
    },
  );

  testWidgets('an opted-in end lands in the run-record sidecar', (
    tester,
  ) async {
    final repository = FakeSessionRepository();
    final photoStore = _FakePhotoStore();
    // Recording follows consent alone (#44: the record switch
    // retired; the consent screen is the opt-in).
    SharedPreferences.setMockInitialValues({'recognition.dataConsent': true});
    final jpeg = grayPhoto();
    ImagePickerPlatform.instance = _MockImagePicker(XFile.fromData(jpeg));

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

    await tester.tap(find.byKey(const ValueKey('capture-photo')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('pick-photo')));
    await tester.pump();
    await tester.pumpAndSettle();
    // The capture auto-opened photo scoring.
    final view = find.byKey(const ValueKey('photo-scoring-view'));
    expect(view, findsOneWidget);
    final rect = tester.getRect(view);

    // Manual calibration around the view center; the featureless
    // yields no candidates, so recognition succeeds empty — the
    // total-miss telemetry case.
    for (final offset in const [
      Offset(0, -80),
      Offset(80, 0),
      Offset(0, 80),
      Offset(-80, 0),
    ]) {
      await tester.tapAt(rect.center + offset);
      await tester.pump();
    }
    await tester.pumpAndSettle();

    // Fill the end (WA Indoor 18 m — 3 arrows): each tap positions
    // an arrow by hand (all misses, no proposals to snap to).
    for (var i = 0; i < 3; i++) {
      await tester.tapAt(rect.center + Offset(10.0 * i, 5.0 * i));
      await tester.pumpAndSettle();
    }

    // The end completed around the run: one record in the sidecar.
    final records = photoStore.runRecordsByHash.values.single;
    expect(records, hasLength(1));
    final record = records.single;
    expect(record.runId, isNotEmpty);
    expect(record.candidates, isEmpty);
    expect(record.arrows, hasLength(3));
    expect(record.arrows.every((a) => a.candidateIndex == null), isTrue);
    // The inline runner makes the engine's fate deterministic here:
    // the featureless photo yields no candidates, so the run
    // succeeded — not degraded to manual. (Failure-path records are
    // covered by the inline-engine tests in photo_recognition_test.)
    expect(record.context.degradedToManual, isFalse);
    expect(record.context.arrowsPerEnd, 3);
    expect(record.calibration.mode.name, 'manual');
    expect(record.calibration.taps, hasLength(4));
  });

  testWidgets('the photo viewer exports recorded runs', (tester) async {
    final share = _CapturingSharePlatform();
    SharePlatform.instance = share;
    final repository = FakeSessionRepository();
    final photoStore = _FakePhotoStore();
    SharedPreferences.setMockInitialValues({'recognition.dataConsent': true});
    final jpeg = grayPhoto();
    ImagePickerPlatform.instance = _MockImagePicker(XFile.fromData(jpeg));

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

    await tester.tap(find.byKey(const ValueKey('capture-photo')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('pick-photo')));
    await tester.pump();
    await tester.pumpAndSettle();
    final view = find.byKey(const ValueKey('photo-scoring-view'));
    final rect = tester.getRect(view);
    for (final offset in const [
      Offset(0, -80),
      Offset(80, 0),
      Offset(0, 80),
      Offset(-80, 0),
    ]) {
      await tester.tapAt(rect.center + offset);
      await tester.pump();
    }
    await tester.pumpAndSettle();

    // Recalibrate: the run in place finalizes (replaced), landing a
    // record in the sidecar while the end — and its photo — stay
    // current, so the viewer can still reach them. (End completion
    // would advance the session away from this photo; that path is
    // covered by the opted-in recording test.)
    await tester.tap(find.byKey(const ValueKey('recalibrate')));
    await tester.pumpAndSettle();
    expect(photoStore.runRecordsByHash.values.single, hasLength(1));

    // The viewer's share action hands the sidecar to the system
    // share sheet as JSON.
    await tester.tap(find.byKey(const ValueKey('capture-photo')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('view-photo')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('share-run-records')));
    await tester.pumpAndSettle();

    expect(share.shared, hasLength(1));
    final text = share.shared.single.text!;
    expect(text, contains('"schemaVersion": 1'));
    expect(text, contains('"arrowsPerEnd": 3'));
    expect(text, contains('"taps"'));

    // The labeling bundle: the records as a file plus the stored
    // photo, named by the hash that binds them — what the label
    // gate's batch tool consumes (the stored photo is the only
    // durable artifact that hashes to the record's key). The names
    // ride fileNameOverrides: cross_file ignores fromData's name on
    // IO platforms.
    final shared = share.shared.single;
    final files = shared.files!;
    expect(files, hasLength(2));
    expect(files.first.mimeType, 'application/json');
    expect(files.last.mimeType, 'image/jpeg');
    final hash = photoStore.runRecordsByHash.keys.single;
    expect(shared.fileNameOverrides, [
      'upshot-records-$hash.json',
      '$hash.jpg',
    ]);
  });

  testWidgets('a cancelled pick changes nothing', (tester) async {
    final repository = FakeSessionRepository();
    final photoStore = _FakePhotoStore();
    ImagePickerPlatform.instance = _MockPickerReturningNothing();

    await pumpApp(
      tester,
      repository: repository,
      extraOverrides: [
        photoStoreProvider.overrideWithValue(photoStore),
        durablePhotoStoreProvider.overrideWithValue(photoStore),
      ],
    );
    await startRound(tester);

    await tester.tap(find.byKey(const ValueKey('capture-photo')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('pick-photo')));
    await tester.pumpAndSettle();

    expect(photoStore.stored, isEmpty);
    expect(repository.endPhotos, isEmpty);
    expect(captureIcon(tester).fill, 0.0);
  });
}

class _MockPickerReturningNothing extends ImagePickerPlatform {
  @override
  Future<XFile?> getImage({
    required ImageSource source,
    double? maxWidth,
    double? maxHeight,
    int? imageQuality,
    CameraDevice preferredCameraDevice = CameraDevice.rear,
  }) async => null;
}

/// Captures what the app hands to the system share sheet.
class _CapturingSharePlatform extends SharePlatform {
  final shared = <ShareParams>[];

  @override
  Future<ShareResult> share(ShareParams params) async {
    shared.add(params);
    return ShareResult('mock', ShareResultStatus.success);
  }
}
