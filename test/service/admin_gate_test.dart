/// The verified-admin gate (#49) against fakes: no credentials →
/// hidden with no network, the bearer and signature check paths,
/// the 401 re-hide, and offline last-known persistence. The store,
/// admin API, and device client are provider seams; the identity
/// service runs real Ed25519 over a fake store (pure Dart, no
/// platform channels).
library;

import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:upshot/service/admin_api.dart';
import 'package:upshot/service/admin_credentials.dart';
import 'package:upshot/service/admin_gate.dart';
import 'package:upshot/service/collection_client.dart';
import 'package:upshot/service/device_identity.dart';
import 'package:upshot/service/transport.dart';

class _GateStore implements AdminCredentialStore {
  _GateStore({this.token, this.secret, this.endpoint, this.verified = false});

  final String? token;
  final String? secret;
  final String? endpoint;
  bool verified;
  final List<bool> verifiedWrites = [];

  @override
  Future<String?> readAdminSecret() async => secret;

  @override
  Future<void> writeAdminSecret(String? secret) async {}

  @override
  Future<String?> readToken() async => token;

  @override
  Future<void> writeToken(String? token) async {}

  @override
  Future<String?> readAppToken() async => null;

  @override
  Future<void> writeAppToken(String? token) async {}

  @override
  Future<String?> readEndpoint() async => endpoint;

  @override
  Future<void> writeEndpoint(String? endpoint) async {}

  @override
  Future<bool> readAdminVerified() async => verified;

  @override
  Future<void> writeAdminVerified(bool value) async {
    verified = value;
    verifiedWrites.add(value);
  }
}

/// Never used — every method the gate reaches is overridden.
class _NoHttpClient implements http.Client {
  @override
  Object noSuchMethod(Invocation invocation) =>
      throw StateError('the gate must not hit a transport');
}

class _FakeApi extends AdminApi {
  _FakeApi() : super(client: _NoHttpClient());

  final List<(Uri, String)> meCalls = [];
  ApiException? meFailure;

  /// The echo a successful me() returns — the count varies per
  /// test, the kind does not.
  AdminActorEcho echo = const AdminActorEcho(kind: 'operator');

  @override
  Future<AdminActorEcho> me({required Uri base, required String token}) async {
    if (meFailure != null) throw meFailure!;
    meCalls.add((base, token));
    return echo;
  }
}

class _FakeClient extends CollectionClient {
  _FakeClient() : super(client: _NoHttpClient());

  final List<(Uri, String?)> adminMeCalls = [];
  ApiException? adminMeFailure;

  @override
  Future<AdminActorEcho> adminMe({
    required Uri base,
    required DeviceIdentity identity,
    String? secret,
  }) async {
    if (adminMeFailure != null) throw adminMeFailure!;
    adminMeCalls.add((base, secret));
    return AdminActorEcho(kind: 'admin', deviceId: identity.deviceId);
  }
}

class _FakeIdentityStore implements DeviceIdentityStore {
  _FakeIdentityStore(this.seed);

  final Uint8List? seed;

  @override
  Future<Uint8List?> readSeed() async => seed;

  @override
  Future<void> writeSeed(Uint8List seed) async {}

  @override
  Future<void> clear() async {}
}

/// A container with the gate's seams overridden, plus a listener
/// that keeps the auto-dispose provider alive.
ProviderContainer _container({
  required AdminCredentialStore store,
  required _FakeApi api,
  required _FakeClient client,
  Uint8List? seed,
}) {
  final container = ProviderContainer(
    overrides: [
      adminCredentialStoreProvider.overrideWithValue(store),
      adminApiProvider.overrideWithValue(api),
      collectionClientProvider.overrideWithValue(client),
      deviceIdentityProvider.overrideWithValue(
        DeviceIdentityService(store: _FakeIdentityStore(seed)),
      ),
    ],
  );
  addTearDown(container.dispose);
  container.listen(adminGateProvider, (_, _) {}, fireImmediately: true);
  return container;
}

/// The background check runs detached from build — let it settle
/// before reading the final state.
Future<void> _settle() =>
    Future<void>.delayed(const Duration(milliseconds: 20));

void main() {
  test('no credentials: hidden, and no network call at all', () async {
    final api = _FakeApi();
    final client = _FakeClient();
    final store = _GateStore(verified: true); // a stale yes
    final container = _container(store: store, api: api, client: client);

    expect((await container.read(adminGateProvider.future)).isAdmin, false);
    await _settle();
    // The stale flag cannot outlive its credentials.
    expect(store.verifiedWrites, [false]);
    expect(api.meCalls, isEmpty);
    expect(client.adminMeCalls, isEmpty);
  });

  test('a stored token that verifies opens the gate', () async {
    final api = _FakeApi();
    final store = _GateStore(token: 'op', endpoint: 'https://svc.example');
    final container = _container(store: store, api: api, client: _FakeClient());

    expect((await container.read(adminGateProvider.future)).isAdmin, false);
    await _settle();

    expect(container.read(adminGateProvider).value!.isAdmin, true);
    expect(api.meCalls, [(Uri.parse('https://svc.example'), 'op')]);
    expect(store.verifiedWrites, [true]);
  });

  test('the echo pending count rides the gate state', () async {
    final api = _FakeApi()
      ..echo = const AdminActorEcho(kind: 'operator', pendingEnrollments: 3);
    final store = _GateStore(token: 'op', endpoint: 'https://svc.example');
    final container = _container(store: store, api: api, client: _FakeClient());

    await _settle();

    final status = container.read(adminGateProvider).value!;
    expect(status.isAdmin, true);
    expect(status.pendingEnrollments, 3);
  });

  test('a promoted device verifies with its signature, not a bearer', () async {
    final api = _FakeApi();
    final client = _FakeClient();
    final store = _GateStore(endpoint: 'https://svc.example'); // no token
    final container = _container(
      store: store,
      api: api,
      client: client,
      seed: Uint8List(32),
    );

    expect((await container.read(adminGateProvider.future)).isAdmin, false);
    await _settle();

    expect(container.read(adminGateProvider).value!.isAdmin, true);
    expect(client.adminMeCalls, [(Uri.parse('https://svc.example'), null)]);
    expect(api.meCalls, isEmpty);
  });

  test(
    'the signature door\'s me carries the stored promotion secret',
    () async {
      final api = _FakeApi();
      final client = _FakeClient();
      final store = _GateStore(
        secret: 'promo-secret',
        endpoint: 'https://svc.example',
      );
      final container = _container(
        store: store,
        api: api,
        client: client,
        seed: Uint8List(32),
      );

      await _settle();

      expect(container.read(adminGateProvider).value!.isAdmin, true);
      expect(client.adminMeCalls, [
        (Uri.parse('https://svc.example'), 'promo-secret'),
      ]);
      expect(api.meCalls, isEmpty);
    },
  );

  test('a 401 re-hides the entry and clears the flag', () async {
    final api = _FakeApi()..meFailure = ApiException(401, 'unauthorized', 'no');
    final store = _GateStore(
      token: 'revoked',
      endpoint: 'https://svc.example',
      verified: true,
    );
    final container = _container(store: store, api: api, client: _FakeClient());

    // Last-known shows first, then the authoritative no lands.
    expect((await container.read(adminGateProvider.future)).isAdmin, true);
    await _settle();

    expect(container.read(adminGateProvider).value!.isAdmin, false);
    expect(store.verifiedWrites, [false]);
  });

  test('an unreachable service keeps the last-known state', () async {
    final api = _FakeApi()..meFailure = ApiException(0, null, 'offline');
    final store = _GateStore(
      token: 'op',
      endpoint: 'https://svc.example',
      verified: true,
    );
    final container = _container(store: store, api: api, client: _FakeClient());

    expect((await container.read(adminGateProvider.future)).isAdmin, true);
    await _settle();

    expect(container.read(adminGateProvider).value!.isAdmin, true);
    expect(store.verifiedWrites, isEmpty); // untouched, not cleared
  });

  test('a malformed echo is not a yes', () async {
    final api = _FakeApi()
      ..meFailure = ApiException(0, null, 'malformed actor echo');
    final store = _GateStore(
      token: 'op',
      endpoint: 'https://svc.example',
      verified: true,
    );
    final container = _container(store: store, api: api, client: _FakeClient());

    expect((await container.read(adminGateProvider.future)).isAdmin, true);
    await _settle();
    // Same posture as offline: last-known stands, no flag change.
    expect(container.read(adminGateProvider).value!.isAdmin, true);
    expect(store.verifiedWrites, isEmpty);
  });

  test('no endpoint: last-known stands without a network call', () async {
    final api = _FakeApi();
    final store = _GateStore(token: 'op', verified: true); // no endpoint
    final container = _container(store: store, api: api, client: _FakeClient());

    expect((await container.read(adminGateProvider.future)).isAdmin, true);
    await _settle();
    expect(api.meCalls, isEmpty);
    expect(store.verifiedWrites, isEmpty);
  });
}
