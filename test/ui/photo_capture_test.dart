import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:image_picker_platform_interface/image_picker_platform_interface.dart';

import 'package:archery_scorer/main.dart';
import 'package:archery_scorer/photos/photo_store.dart';
import 'package:archery_scorer/photos/run_record.dart';
import 'package:archery_scorer/ui/session_controller.dart';

import 'fake_repository.dart';
import 'scoring_flow_test.dart' show startRound;

/// Returns picker "results" for the capture pipeline.
class _MockImagePicker extends ImagePickerPlatform {
  _MockImagePicker(this.file);

  final XFile file;

  @override
  Future<XFile?> getImage({
    required ImageSource source,
    double? maxWidth,
    double? maxHeight,
    int? imageQuality,
    CameraDevice preferredCameraDevice = CameraDevice.rear,
  }) async => file;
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
  Future<bool> exists(String contentHash) async =>
      stored.containsKey(contentHash);

  @override
  Future<void> appendRunRecord(String contentHash, RunRecord record) async =>
      runRecordsByHash.putIfAbsent(contentHash, () => []).add(record);

  @override
  Future<List<RunRecord>> runRecords(String contentHash) async =>
      List.of(runRecordsByHash[contentHash] ?? const []);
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

void main() {
  testWidgets('capturing an end photo runs the full pipeline', (tester) async {
    final repository = FakeSessionRepository();
    final photoStore = _FakePhotoStore();
    // A real (tiny) JPEG so processPhoto accepts it.
    final jpeg = Uint8List.fromList(
      img.encodeJpg(img.Image(width: 640, height: 480)),
    );
    ImagePickerPlatform.instance = _MockImagePicker(XFile.fromData(jpeg));

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          repositoryProvider.overrideWithValue(repository),
          photoStoreProvider.overrideWithValue(photoStore),
        ],
        child: const ArcheryScorerApp(),
      ),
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

    // The X chip shows in the current end panel.
    expect(find.text('X'), findsWidgets);
    expect(
      repository.sessions.values.single.currentEndArrows.single.isX,
      isTrue,
    );
  });

  testWidgets('an unusable photo is reported, not swallowed', (tester) async {
    final repository = FakeSessionRepository();
    final photoStore = _FakePhotoStore();
    // Bytes no decoder claims — the shape of a format the pure-Dart
    // image package cannot read (a camera saving HEIC, say).
    ImagePickerPlatform.instance = _MockImagePicker(
      XFile.fromData(Uint8List.fromList([0, 1, 2, 3])),
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          repositoryProvider.overrideWithValue(repository),
          photoStoreProvider.overrideWithValue(photoStore),
        ],
        child: const ArcheryScorerApp(),
      ),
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

  testWidgets('a cancelled pick changes nothing', (tester) async {
    final repository = FakeSessionRepository();
    final photoStore = _FakePhotoStore();
    ImagePickerPlatform.instance = _MockPickerReturningNothing();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          repositoryProvider.overrideWithValue(repository),
          photoStoreProvider.overrideWithValue(photoStore),
        ],
        child: const ArcheryScorerApp(),
      ),
    );
    await startRound(tester);

    await tester.tap(find.byKey(const ValueKey('capture-photo')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('take-photo')));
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
