/// The photo persistence gate (2026-12-19 privacy decision): the
/// store behind photoStoreProvider is transient unless the user
/// consented to the recognition-data program or flipped the
/// developer keep-photos switch — photos exist on device only to
/// share or to debug. Plain tests, no widgets: the local store's
/// base directory resolves lazily, so the durable branch is only
/// ever *constructed* here, never used (no path-provider channel
/// in a plain test).
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:upshot/photos/photo_store.dart';
import 'package:upshot/ui/session_controller.dart';
import 'package:upshot/ui/settings_controller.dart';

void main() {
  test(
    'photos are transient without consent or the keep-photos switch',
    () async {
      SharedPreferences.setMockInitialValues({});
      final container = ProviderContainer();
      addTearDown(container.dispose);

      await container.read(settingsProvider.future);
      expect(container.read(photoStoreProvider), isA<TransientPhotoStore>());
    },
  );

  test(
    'consent makes the store durable; revocation makes it transient again',
    () async {
      SharedPreferences.setMockInitialValues({});
      final container = ProviderContainer();
      addTearDown(container.dispose);

      await container.read(settingsProvider.notifier).agreeRecognitionData();
      expect(container.read(photoStoreProvider), isA<LocalPhotoStore>());

      await container.read(settingsProvider.notifier).revokeRecognitionData();
      expect(container.read(photoStoreProvider), isA<TransientPhotoStore>());
    },
  );

  test('the keep-photos switch alone makes the store durable', () async {
    SharedPreferences.setMockInitialValues({});
    final container = ProviderContainer();
    addTearDown(container.dispose);

    await container.read(settingsProvider.notifier).setKeepPhotosOnDevice(true);
    expect(container.read(photoStoreProvider), isA<LocalPhotoStore>());
  });

  test('one transient instance across swaps — the upgrade drains it, never replaces it', () async {
    SharedPreferences.setMockInitialValues({});
    final container = ProviderContainer();
    addTearDown(container.dispose);

    final transient = container.read(transientPhotoStoreProvider);
    await container.read(settingsProvider.notifier).setKeepPhotosOnDevice(true);
    await container
        .read(settingsProvider.notifier)
        .setKeepPhotosOnDevice(false);
    expect(container.read(transientPhotoStoreProvider), same(transient));
  });
}
