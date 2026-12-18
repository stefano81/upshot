/// Where the operator's admin credentials live (#36): the admin
/// bearer token in platform secure storage (it may be the operator
/// token itself — never plaintext on disk), and the service endpoint
/// in SharedPreferences (a URL is not a secret). The official
/// instance's URL is the built-in default (#53); a stored endpoint
/// — a dev `wrangler dev` URL or a self-host — overrides it, and
/// docs/DATA_SERVICE.md "Open decisions" defers any first-class
/// user-facing endpoint configuration beyond that.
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

abstract class AdminCredentialStore {
  /// The admin bearer token, or null when none was entered.
  Future<String?> readToken();

  /// Persists the token; null clears it.
  Future<void> writeToken(String? token);

  /// The app bearer token — the coarse gate every /v1 endpoint
  /// wants (topology decision, 2026-12-15: baked per build once the
  /// queue ships; a developer setting until then, like the
  /// endpoint). Entered on the enrollment screen (#42).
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
  SecureAdminCredentialStore({FlutterSecureStorage? storage})
    : _storage = storage ?? const FlutterSecureStorage();

  final FlutterSecureStorage _storage;

  static const _tokenKey = 'service.adminToken';
  static const _appTokenKey = 'service.appToken';

  @override
  Future<String?> readToken() => _storage.read(key: _tokenKey);

  @override
  Future<void> writeToken(String? token) async {
    if (token == null) {
      await _storage.delete(key: _tokenKey);
    } else {
      await _storage.write(key: _tokenKey, value: token);
    }
  }

  @override
  Future<String?> readAppToken() => _storage.read(key: _appTokenKey);

  @override
  Future<void> writeAppToken(String? token) async {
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
