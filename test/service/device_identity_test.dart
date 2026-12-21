/// The identity service over the real secure-backed store (#70):
/// a device-migration restore delivers the encrypted file without
/// its Keystore key — reads must fail soft ("no identity"), never
/// throw the queue pass or the enrollment screen dead. The fresh
/// start the design calls for stays reachable on a migrated
/// device, and the mint's write heals over the junk.
library;

import 'dart:typed_data';

import 'package:flutter/services.dart' show PlatformException;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:upshot/service/device_identity.dart';

/// In-memory secure storage with a D2D-junk mode: [readThrows]
/// models the restored file whose Keystore key did not come along.
class _FakeSecureStorage implements FlutterSecureStorage {
  final Map<String, String> values = {};
  bool readThrows = false;

  @override
  Future<String?> read({
    required String key,
    AppleOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    AppleOptions? mOptions,
    WindowsOptions? wOptions,
  }) async {
    if (readThrows) {
      throw PlatformException(code: 'invalid_key');
    }
    return values[key];
  }

  @override
  Future<void> write({
    required String key,
    required String? value,
    AppleOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    AppleOptions? mOptions,
    WindowsOptions? wOptions,
  }) async {
    values[key] = value ?? '';
  }

  @override
  Future<void> delete({
    required String key,
    AppleOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    AppleOptions? mOptions,
    WindowsOptions? wOptions,
  }) async => values.remove(key);

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw StateError('unexpected storage call: ${invocation.memberName}');
}

void main() {
  test('an unreadable storage reads as no identity (#70)', () async {
    final store = SecureDeviceIdentityStore(
      storage: _FakeSecureStorage()..readThrows = true,
    );
    expect(await store.readSeed(), isNull);
  });

  test(
    'a value that is not the seed’s base64 reads as no identity (#70)',
    () async {
      final storage = _FakeSecureStorage()
        ..values['service.deviceSeed'] = 'junk';
      final store = SecureDeviceIdentityStore(storage: storage);
      expect(await store.readSeed(), isNull);
    },
  );

  test(
    'the service mints fresh over a junk store, the write healing it (#70)',
    () async {
      final storage = _FakeSecureStorage()..readThrows = true;
      final service = DeviceIdentityService(
        store: SecureDeviceIdentityStore(storage: storage),
      );

      // The migrated device: no identity readable — not a throw that
      // kills the queue pass or the enrollment screen.
      expect(await service.load(), isNull);

      // The enrollment screen's mint works anyway, writing over the
      // junk…
      final identity = await service.ensure();
      expect(storage.values['service.deviceSeed'], isNotNull);

      // …and once written, the minted identity is loadable — the
      // deviceId is the keypair's, stable across the heal.
      storage.readThrows = false;
      final reloaded = await service.load();
      expect(reloaded, isNotNull);
      expect(reloaded!.deviceId, identity.deviceId);
    },
  );

  test('write and clear pass through untouched (#70)', () async {
    final storage = _FakeSecureStorage();
    final store = SecureDeviceIdentityStore(storage: storage);

    await store.writeSeed(Uint8List.fromList(List.filled(32, 7)));
    expect((await store.readSeed())!.length, 32);
    await store.clear();
    expect(await store.readSeed(), isNull);
  });
}
