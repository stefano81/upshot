/// The credential store's app-token resolution (#54): the stored
/// developer override wins, the release bake is the fallback, and
/// the bake itself is never persisted — a stored copy would shadow
/// the *current* generation after an app update brings a new one.
/// Plain tests over the real store with an in-memory
/// secure-storage fake.
library;

import 'package:flutter/services.dart' show PlatformException;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:upshot/service/admin_credentials.dart';

/// In-memory secure storage; everything the store doesn't touch in
/// these tests would be a surprise.
class _FakeSecureStorage implements FlutterSecureStorage {
  final Map<String, String> values = {};

  /// Keys whose reads throw — the D2D-restored shape (#70): the
  /// encrypted file arrived without its Keystore key.
  final Set<String> unreadable = {};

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
    if (unreadable.contains(key)) {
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
    if (value == null) {
      values.remove(key);
    } else {
      values[key] = value;
    }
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

SecureAdminCredentialStore _store(_FakeSecureStorage storage, String baked) =>
    SecureAdminCredentialStore(storage: storage, bakedToken: baked);

void main() {
  test('the stored developer override wins over the bake', () async {
    final storage = _FakeSecureStorage()
      ..values['service.appToken'] = 'dev-token';
    expect(await _store(storage, 'baked-token').readAppToken(), 'dev-token');
  });

  test('nothing stored + a bake → the bake (the release shape)', () async {
    final storage = _FakeSecureStorage();
    expect(await _store(storage, 'baked-token').readAppToken(), 'baked-token');
  });

  test(
    'nothing stored + no bake → null (the dev shape, manual field)',
    () async {
      final storage = _FakeSecureStorage();
      expect(await _store(storage, '').readAppToken(), isNull);
    },
  );

  test('an empty stored string falls through to the bake', () async {
    final storage = _FakeSecureStorage()..values['service.appToken'] = '';
    expect(await _store(storage, 'baked-token').readAppToken(), 'baked-token');
  });

  test(
    'the bake is never written to storage; dev tokens persist and clear',
    () async {
      final storage = _FakeSecureStorage();
      final store = _store(storage, 'baked-token');

      // Writing the bake is a no-op — a stored copy would shadow the
      // next build's generation.
      await store.writeAppToken('baked-token');
      expect(storage.values, isEmpty);

      // A developer-entered token does persist.
      await store.writeAppToken('dev-token');
      expect(storage.values['service.appToken'], 'dev-token');

      // Clearing it falls back to the bake again.
      await store.writeAppToken(null);
      expect(storage.values, isEmpty);
      expect(await store.readAppToken(), 'baked-token');
    },
  );

  test('the promotion secret persists and clears, keyed apart', () async {
    final storage = _FakeSecureStorage();
    final store = _store(storage, 'baked-token');

    expect(await store.readAdminSecret(), isNull);
    await store.writeAdminSecret('promo-secret');
    expect(storage.values['service.adminSecret'], 'promo-secret');
    expect(await store.readAdminSecret(), 'promo-secret');

    // A distinct key from the admin token — the two doors' inputs
    // never shadow one another.
    await store.writeToken('op-token');
    expect(storage.values.keys.toSet(), {
      'service.adminSecret',
      'service.adminToken',
    });

    await store.writeAdminSecret(null);
    expect(storage.values.containsKey('service.adminSecret'), isFalse);
    expect(await store.readAdminSecret(), isNull);
  });

  test('an unreadable storage reads as nothing stored (#70)', () async {
    // The device-migration shape: every secure key throws on read.
    final storage = _FakeSecureStorage()
      ..unreadable.addAll([
        'service.adminToken',
        'service.adminSecret',
        'service.appToken',
      ]);
    final store = _store(storage, 'baked-token');

    expect(await store.readToken(), isNull);
    expect(await store.readAdminSecret(), isNull);
    // The app token falls through to the release bake: a migrated
    // release device keeps uploading without re-entering anything.
    expect(await store.readAppToken(), 'baked-token');
  });

  test('writing heals over the junk (#70)', () async {
    final storage = _FakeSecureStorage()..unreadable.add('service.adminToken');
    final store = _store(storage, '');

    await store.writeToken('operator-token');
    storage.unreadable.clear();
    expect(await store.readToken(), 'operator-token');
  });
}
