/// The device identity for the recognition-data program (#42):
/// an Ed25519 keypair minted on-device, private seed in secure
/// storage, public half expressed as the SPKI the Worker expects.
/// `deviceId = hex(sha256(SPKI))[0:32]` — derived, never trusted
/// from the client alone (the Worker re-derives and refuses a
/// mismatch).
///
/// The private key never leaves the device or transits any network
/// — not even once. Enrollment authorizes the identity the key
/// proves; it never uploads the key itself.
library;

import 'dart:convert';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// A bare Ed25519 SPKI is always 44 bytes with this 12-byte prefix —
/// the same constant the Worker's register door validates against.
const List<int> _ed25519SpkiPrefix = [
  0x30,
  0x2a,
  0x30,
  0x05,
  0x06,
  0x03,
  0x2b,
  0x65,
  0x70,
  0x03,
  0x21,
  0x00,
];

/// The loaded identity: everything the signed requests need.
class DeviceIdentity {
  const DeviceIdentity({
    required this.deviceId,
    required this.publicKeySpkiBase64,
    required this.keyPair,
  });

  /// `hex(sha256(SPKI))[0:32]`.
  final String deviceId;

  /// base64 of the 44-byte SPKI — what register sends.
  final String publicKeySpkiBase64;

  /// The signing key; stays in memory only.
  final SimpleKeyPair keyPair;
}

/// The storage seam — the same pattern as AdminCredentialStore:
/// widget tests run without platform channels.
abstract class DeviceIdentityStore {
  /// The 32-byte private seed, or null when no identity exists.
  Future<Uint8List?> readSeed();

  Future<void> writeSeed(Uint8List seed);

  /// The fresh start: forget the keypair entirely (a dead identity's
  /// only way back in is a new one).
  Future<void> clear();
}

final deviceIdentityStoreProvider = Provider<DeviceIdentityStore>((_) {
  return SecureDeviceIdentityStore();
});

class SecureDeviceIdentityStore implements DeviceIdentityStore {
  SecureDeviceIdentityStore({FlutterSecureStorage? storage})
    : _storage = storage ?? const FlutterSecureStorage();

  final FlutterSecureStorage _storage;

  static const _seedKey = 'service.deviceSeed';

  @override
  Future<Uint8List?> readSeed() async {
    // #70: a device-migration restore delivers the encrypted
    // secure-storage file without its Keystore key — reads throw
    // instead of returning null (backup_rules.xml documents the
    // same for cloud restores, which exclude the file on purpose;
    // device transfer deliberately keeps everything, so the throw
    // arrives on the new device). Unreadable reads as "no
    // identity": the queue pass no-ops and the enrollment screen
    // mints fresh on demand, the mint's write healing over the
    // junk. Transient read errors are not a real failure mode on
    // this path (foreground-only reads, no lock-gated key
    // accessibility), so absent-on-error carries no wipe risk to a
    // good key.
    try {
      final encoded = await _storage.read(key: _seedKey);
      if (encoded == null) return null;
      final seed = base64Decode(encoded);
      // The seed contract is 32 bytes (Ed25519) — anything else is
      // junk of another shape, and would otherwise explode later
      // in newKeyPairFromSeed: same absent reading.
      if (seed.length != 32) return null;
      return seed;
    } on Exception {
      return null;
    }
  }

  @override
  Future<void> writeSeed(Uint8List seed) =>
      _storage.write(key: _seedKey, value: base64Encode(seed));

  @override
  Future<void> clear() => _storage.delete(key: _seedKey);
}

/// Generates, loads, and forgets the identity. Keypair generation
/// happens on first entry to the enrollment screen (there is
/// nothing to sign before the first register call), not at consent
/// — the consent screen (#43) gates the program; this service
/// never touches the network.
class DeviceIdentityService {
  DeviceIdentityService({DeviceIdentityStore? store, Ed25519? algorithm})
    : _store = store ?? SecureDeviceIdentityStore(),
      _algorithm = algorithm ?? Ed25519();

  final DeviceIdentityStore _store;
  final Ed25519 _algorithm;

  /// The identity from the last successful ensure(), if any — the
  /// service is app-wide, so screens share one minted identity.
  DeviceIdentity? _cached;

  /// Serializes mints and forgets: two enrollment screens opened in
  /// quick succession (a double-tapped tile) must not race two
  /// keypairs into storage — last write wins and the loser's
  /// identity is orphaned from its seed. A forget must never
  /// interleave with a mint either (the mint would re-write its
  /// seed over the clear).
  Future<void> _queue = Future<void>.value();

  /// The identity, or null when none exists yet. Read-only: it
  /// never caches, so it cannot race a forget.
  Future<DeviceIdentity?> load() async {
    final seed = await _store.readSeed();
    if (seed == null) return null;
    return _identity(await _algorithm.newKeyPairFromSeed(seed));
  }

  /// The identity, generating and persisting a keypair if none
  /// exists — the device half's opt-in moment.
  Future<DeviceIdentity> ensure() {
    final cached = _cached;
    if (cached != null) return Future.value(cached);
    return _enqueue(() async {
      final cached = _cached;
      if (cached != null) return cached;
      final seed = await _store.readSeed();
      final SimpleKeyPair keyPair;
      if (seed == null) {
        keyPair = await _algorithm.newKeyPair();
        final seedBytes = await keyPair.extractPrivateKeyBytes();
        await _store.writeSeed(Uint8List.fromList(seedBytes));
      } else {
        keyPair = await _algorithm.newKeyPairFromSeed(seed);
      }
      return _cached = await _identity(keyPair);
    });
  }

  /// The fresh start after a dead identity (sticky deletion on the
  /// service side): forget the keypair; the next ensure() mints a
  /// new one.
  Future<void> forget() => _enqueue(() async {
    _cached = null;
    await _store.clear();
  });

  /// Runs [action] after any in-flight mint or forget settles. The
  /// queue itself never errors — each caller gets its own future
  /// with the real outcome.
  Future<T> _enqueue<T>(Future<T> Function() action) {
    final run = _queue.then((_) => action());
    _queue = run.then((_) {}, onError: (_) {});
    return run;
  }

  Future<DeviceIdentity> _identity(SimpleKeyPair keyPair) async {
    final publicKey = await keyPair.extractPublicKey();
    final spki = Uint8List.fromList([
      ..._ed25519SpkiPrefix,
      ...publicKey.bytes,
    ]);
    final digest = await Sha256().hash(spki);
    // First 16 bytes of the digest = 32 hex chars.
    final deviceId = digest.bytes
        .take(16)
        .map((b) => b.toRadixString(16).padLeft(2, '0'))
        .join();
    return DeviceIdentity(
      deviceId: deviceId,
      publicKeySpkiBase64: base64Encode(spki),
      keyPair: keyPair,
    );
  }
}

/// Watches the store provider so test overrides of the storage seam
/// reach the service.
final deviceIdentityProvider = Provider<DeviceIdentityService>((ref) {
  return DeviceIdentityService(store: ref.watch(deviceIdentityStoreProvider));
});
