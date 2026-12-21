/// Where the operator's admin credentials live (#36): the admin
/// bearer token in platform secure storage (it may be the operator
/// token itself — never plaintext on disk), and the service endpoint
/// in SharedPreferences (a URL is not a secret). The official
/// instance's URL is the built-in default (#53); a stored endpoint
/// — a dev `wrangler dev` URL or a self-host — overrides it, and
/// docs/DATA_SERVICE.md "Open decisions" defers any first-class
/// user-facing endpoint configuration beyond that.
///
/// The app bearer token has a second source (#54): release builds
/// bake it via --dart-define from the release workflow's secret
/// ([bakedAppToken]); the stored value stays the developer's
/// wrangler-dev override, and reads fall back to the bake. The
/// bake is never written to storage — a stored copy would shadow
/// the *current* bake after an app update brings a new generation.
///
/// The store is an interface so widget tests run without the
/// secure-storage plugin, the same seam the repository uses for
/// drift.
///
/// iOS note: `flutter_secure_storage` wants the Keychain Sharing
/// entitlement (an empty `keychain-access-groups` array in both
/// DebugProfile and Release entitlements) for values to persist.
/// This app has no entitlements files yet — wire them when iOS
/// builds become real (#30); until then Android is the only
/// platform that runs this code.
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The release-baked app bearer (#54): the release workflow's
/// `UPSHOT_APP_TOKEN` secret, passed as --dart-define. Empty in
/// dev builds, which keep the manual field. Not a secret — the
/// token is the coarse gate, extractable from the APK by design
/// (docs/DATA_SERVICE.md "Auth model"); the enrollment doors,
/// quotas, and device signatures are the real bounds.
const String bakedAppToken = String.fromEnvironment('UPSHOT_APP_TOKEN');

abstract class AdminCredentialStore {
  /// The admin bearer token, or null when none was entered.
  Future<String?> readToken();

  /// Persists the token; null clears it.
  Future<void> writeToken(String? token);

  /// The promotion secret — the promoted device's second factor
  /// (2026-12-21), typed once from the operator's `npm run promote`
  /// output and kept beside the enrollment seed. Null when this
  /// device was never promoted, or holds a legacy secretless row.
  Future<String?> readAdminSecret();

  /// Persists the promotion secret; null clears it.
  Future<void> writeAdminSecret(String? secret);

  /// The app bearer token — the coarse gate every /v1 endpoint
  /// wants (topology decision, 2026-12-15). The stored developer
  /// override (entered on the enrollment screen, #42), falling
  /// back to the release bake (#54) when nothing is stored.
  Future<String?> readAppToken();

  Future<void> writeAppToken(String? token);

  /// The collection service endpoint (a dev `wrangler dev` URL or
  /// a self-host), or null when unset — the official default (#53)
  /// applies then.
  Future<String?> readEndpoint();

  Future<void> writeEndpoint(String? endpoint);

  /// The verified-admin gate's last-known answer (#49): true when
  /// the last successful `GET /v1/admin/me` said this device is an
  /// admin. Not a secret — a UI-visibility flag — so it lives in
  /// preferences, not secure storage; an offline cold start shows
  /// the entry from it while the next check runs, and a 401 clears
  /// it.
  Future<bool> readAdminVerified();

  Future<void> writeAdminVerified(bool verified);
}

final adminCredentialStoreProvider = Provider<AdminCredentialStore>((_) {
  return SecureAdminCredentialStore();
});

class SecureAdminCredentialStore implements AdminCredentialStore {
  SecureAdminCredentialStore({
    FlutterSecureStorage? storage,
    String? bakedToken,
  }) : _storage = storage ?? const FlutterSecureStorage(),
       // Null falls back to the compile-time define so tests can
       // inject a baked generation; the release wiring is the const.
       _bakedToken = bakedToken ?? bakedAppToken;

  final FlutterSecureStorage _storage;
  final String _bakedToken;

  static const _tokenKey = 'service.adminToken';
  static const _appTokenKey = 'service.appToken';
  static const _adminSecretKey = 'service.adminSecret';

  /// #70: a device-migration restore delivers the encrypted
  /// secure-storage file without its Keystore key — reads throw
  /// instead of returning null (cloud backup excludes the file;
  /// device transfer deliberately keeps everything, so the throw
  /// arrives on the new device). Unreadable reads as "nothing
  /// stored": the fields read empty, the queue pass no-ops, the
  /// app token falls through to the release bake, and the next
  /// entry's write heals over the junk.
  Future<String?> _read(String key) async {
    try {
      return await _storage.read(key: key);
    } on Exception {
      return null;
    }
  }

  @override
  Future<String?> readToken() => _read(_tokenKey);

  @override
  Future<void> writeToken(String? token) async {
    if (token == null) {
      await _storage.delete(key: _tokenKey);
    } else {
      await _storage.write(key: _tokenKey, value: token);
    }
  }

  @override
  Future<String?> readAdminSecret() => _read(_adminSecretKey);

  @override
  Future<void> writeAdminSecret(String? secret) async {
    if (secret == null) {
      await _storage.delete(key: _adminSecretKey);
    } else {
      await _storage.write(key: _adminSecretKey, value: secret);
    }
  }

  @override
  Future<String?> readAppToken() async {
    final stored = await _read(_appTokenKey);
    if (stored != null && stored.isNotEmpty) return stored;
    // Dev override unset: the release bake, when this build has
    // one (empty in dev builds → null keeps the manual field).
    return _bakedToken.isEmpty ? null : _bakedToken;
  }

  @override
  Future<void> writeAppToken(String? token) async {
    // Never store the bake (#54): a stored copy would shadow the
    // *current* bake after an app update brings a new generation —
    // the fallback must always resolve to what this build carries.
    if (token != null && token == _bakedToken) return;
    if (token == null) {
      await _storage.delete(key: _appTokenKey);
    } else {
      await _storage.write(key: _appTokenKey, value: token);
    }
  }

  @override
  Future<String?> readEndpoint() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_endpointKey);
  }

  @override
  Future<void> writeEndpoint(String? endpoint) async {
    final prefs = await SharedPreferences.getInstance();
    if (endpoint == null || endpoint.isEmpty) {
      await prefs.remove(_endpointKey);
    } else {
      await prefs.setString(_endpointKey, endpoint);
    }
  }

  @override
  Future<bool> readAdminVerified() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_adminVerifiedKey) ?? false;
  }

  @override
  Future<void> writeAdminVerified(bool verified) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_adminVerifiedKey, verified);
  }

  static const _endpointKey = 'service.endpoint';
  static const _adminVerifiedKey = 'service.adminVerified';
}
