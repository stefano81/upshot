import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';

import 'package:archery_scorer/photos/photo_store.dart';

void main() {
  late Directory tempDir;
  late LocalPhotoStore store;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('photo_store_test');
    store = LocalPhotoStore(() async => tempDir);
  });

  tearDown(() async {
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  Uint8List bytesOf(String content) => Uint8List.fromList(content.codeUnits);

  test('put returns the sha-256 hash and stores a .jpg file', () async {
    final hash = await store.put(bytesOf('hello photo'));
    expect(hash, hasLength(64));
    expect(hash, matches(RegExp(r'^[0-9a-f]{64}$')));
    final file = File('${tempDir.path}/photos/$hash.jpg');
    expect(await file.exists(), isTrue);
    expect(await file.readAsBytes(), bytesOf('hello photo'));
  });

  test('get round-trips, null for unknown hashes', () async {
    final hash = await store.put(bytesOf('hello photo'));
    expect(await store.get(hash), bytesOf('hello photo'));
    expect(await store.get('0' * 64), isNull);
  });

  test('identical bytes deduplicate to one file', () async {
    final first = await store.put(bytesOf('same'));
    final second = await store.put(bytesOf('same'));
    expect(second, first);
    final photosDir = Directory('${tempDir.path}/photos');
    expect(await photosDir.list().length, 1);
  });

  test('delete removes the file; exists tracks it', () async {
    final hash = await store.put(bytesOf('gone soon'));
    expect(await store.exists(hash), isTrue);
    await store.delete(hash);
    expect(await store.exists(hash), isFalse);
    expect(await store.get(hash), isNull);
    // Deleting again is not an error.
    await store.delete(hash);
  });
}
