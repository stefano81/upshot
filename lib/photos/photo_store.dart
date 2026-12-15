/// Content-addressed photo storage (docs/DESIGN.md, "Photo pipeline").
///
/// Files are named by the SHA-256 of their bytes, so identical photos
/// deduplicate for free and a future sync backend can verify
/// integrity by re-hashing. The interface is the seam: local files
/// today, a remote backup implementation later, callers unchanged.
library;

import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:path/path.dart' as p;

abstract class PhotoStore {
  /// Stores processed image bytes; returns the content hash (the
  /// store key). Idempotent: identical bytes are written once.
  Future<String> put(Uint8List bytes);

  /// The stored bytes, or null when the hash is unknown.
  Future<Uint8List?> get(String contentHash);

  Future<void> delete(String contentHash);

  Future<bool> exists(String contentHash);
}

class LocalPhotoStore implements PhotoStore {
  /// [_baseDirectory] is resolved lazily on first use (the app's
  /// documents directory comes from an async API).
  LocalPhotoStore(this._baseDirectory);

  final Future<Directory> Function() _baseDirectory;

  Future<Directory> get _photosDirectory async {
    final base = await _baseDirectory();
    final directory = Directory(p.join(base.path, 'photos'));
    await directory.create(recursive: true);
    return directory;
  }

  Future<File> _fileFor(String contentHash) async =>
      File(p.join((await _photosDirectory).path, '$contentHash.jpg'));

  @override
  Future<String> put(Uint8List bytes) async {
    final contentHash = sha256.convert(bytes).toString();
    final file = await _fileFor(contentHash);
    if (!await file.exists()) {
      await file.writeAsBytes(bytes, flush: true);
    }
    return contentHash;
  }

  @override
  Future<Uint8List?> get(String contentHash) async {
    final file = await _fileFor(contentHash);
    if (!await file.exists()) return null;
    return Uint8List.fromList(await file.readAsBytes());
  }

  @override
  Future<void> delete(String contentHash) async {
    final file = await _fileFor(contentHash);
    if (await file.exists()) {
      await file.delete();
    }
  }

  @override
  Future<bool> exists(String contentHash) async {
    return (await _fileFor(contentHash)).exists();
  }
}
