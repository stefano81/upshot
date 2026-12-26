/// The device-signed collection client (#42) against fakes: the
/// signature contract (the executable spec is the Worker's
/// src/auth.ts + test/helpers.ts — the Dart side must produce
/// byte-identical input), request shaping for both register doors,
/// status mapping, and the identity service's derivation and
/// storage round-trip.
library;

import 'dart:convert';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:upshot/service/collection_client.dart';
import 'package:upshot/service/device_identity.dart';
import 'package:upshot/service/transport.dart';

class _FakeStore implements DeviceIdentityStore {
  Uint8List? seed;
  int writes = 0;

  @override
  Future<Uint8List?> readSeed() async => seed;

  @override
  Future<void> writeSeed(Uint8List seed) async {
    writes++;
    this.seed = seed;
  }

  @override
  Future<void> clear() async => seed = null;
}

Future<DeviceIdentity> _identity(DeviceIdentityService service) =>
    service.ensure();

/// The signature-contract check the register/status tests inline,
/// factored for the signed admin actions: the payload must verify
/// against the SPKI on the wire over exactly `METHOD\nsignedPath\n
/// sha256(body)\ntimestamp`.
Future<void> _expectValidSignature(
  http.Request seen,
  String method,
  String signedPath,
  String body,
  DeviceIdentity identity,
) async {
  final timestamp = seen.headers['x-timestamp']!;
  final bodyHash = (await Sha256().hash(utf8.encode(body))).bytes
      .map((b) => b.toRadixString(16).padLeft(2, '0'))
      .join();
  final payload = utf8.encode('$method\n$signedPath\n$bodyHash\n$timestamp');
  final wireKey = SimplePublicKey(
    base64Decode(identity.publicKeySpkiBase64).sublist(12),
    type: KeyPairType.ed25519,
  );
  expect(
    await Ed25519().verify(
      payload,
      signature: Signature(
        base64Decode(seen.headers['x-signature']!),
        publicKey: wireKey,
      ),
    ),
    isTrue,
  );
}

void main() {
  test(
    'the identity derives deviceId from the SPKI and round-trips storage',
    () async {
      final store = _FakeStore();
      final service = DeviceIdentityService(store: store);

      final identity = await _identity(service);
      expect(store.seed, isNotNull);
      expect(identity.deviceId, matches(RegExp(r'^[0-9a-f]{32}$')));

      // The public key is the 44-byte SPKI with the standard prefix.
      final spki = base64Decode(identity.publicKeySpkiBase64);
      expect(spki.length, 44);
      expect(spki.sublist(0, 12), [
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
      ]);

      // deviceId = hex(sha256(spki))[0:32] — the Worker re-derives and
      // refuses a mismatch, so pin the derivation.
      final digest = await Sha256().hash(spki);
      final expected = digest.bytes
          .take(16)
          .map((b) => b.toRadixString(16).padLeft(2, '0'))
          .join();
      expect(identity.deviceId, expected);

      // A reload reproduces the same identity; forget starts fresh.
      final reloaded = await service.load();
      expect(reloaded!.deviceId, identity.deviceId);
      await service.forget();
      expect(await service.load(), isNull);
      final fresh = await _identity(service);
      expect(fresh.deviceId, isNot(identity.deviceId));
    },
  );

  test('concurrent ensures share one mint', () async {
    // Two enrollment screens opened in quick succession (a
    // double-tapped tile) must not race two keypairs into storage:
    // last write wins and the loser's identity is orphaned from
    // its seed.
    final store = _FakeStore();
    final service = DeviceIdentityService(store: store);

    final identities = await Future.wait([
      service.ensure(),
      service.ensure(),
      service.ensure(),
    ]);
    expect(store.writes, 1);
    expect(identities.map((identity) => identity.deviceId).toSet().length, 1);
  });

  test('a forget waits for an in-flight mint and stays final', () async {
    final store = _FakeStore();
    final service = DeviceIdentityService(store: store);

    final minting = service.ensure();
    final forgetting = service.forget();
    final identity = await minting;
    await forgetting;

    // Serialized: the mint's write settled first, then the clear
    // won — storage is empty and the next ensure mints fresh.
    expect(store.seed, isNull);
    expect(await service.load(), isNull);
    final fresh = await service.ensure();
    expect(fresh.deviceId, isNot(identity.deviceId));
  });

  test('register signs the exact contract bytes over the code door', () async {
    final service = DeviceIdentityService(store: _FakeStore());
    final identity = await _identity(service);

    late http.Request seen;
    late String rawBody;
    final client = CollectionClient(
      client: MockClient((request) async {
        seen = request;
        rawBody = request.body;
        return http.Response('', 204);
      }),
    );

    final outcome = await client.register(
      base: Uri.parse('https://svc.example'),
      identity: identity,
      appToken: 'app-token',
      enrollmentCode: 'AB1CD2EFGH',
      platform: 'android',
      appVersion: '0.4.0+42',
    );
    expect(outcome, EnrollmentOutcome.approved);

    // The body carries the door's fields.
    expect(jsonDecode(rawBody), {
      'deviceId': identity.deviceId,
      'publicKey': identity.publicKeySpkiBase64,
      'platform': 'android',
      'appVersion': '0.4.0+42',
      'enrollmentCode': 'AB1CD2EFGH',
    });

    // The signature contract: METHOD\npath\nhex(sha256(body))\n
    // timestamp, Ed25519, standard base64; timestamp ISO-8601 UTC
    // without milliseconds (the Worker helper's format).
    expect(seen.url.toString(), 'https://svc.example/v1/register');
    expect(seen.headers['authorization'], 'Bearer app-token');
    expect(seen.headers['x-device-id'], identity.deviceId);
    final timestamp = seen.headers['x-timestamp']!;
    expect(
      timestamp,
      matches(RegExp(r'^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}Z$')),
    );
    expect(DateTime.parse(timestamp).isUtc, isTrue);

    final bodyHash = (await Sha256().hash(utf8.encode(rawBody))).bytes
        .map((b) => b.toRadixString(16).padLeft(2, '0'))
        .join();
    final payload = utf8.encode('POST\n/v1/register\n$bodyHash\n$timestamp');
    final signature = base64Decode(seen.headers['x-signature']!);
    expect(signature.length, 64);

    // Verified against the SPKI on the wire — the Worker's actual
    // verification basis — not the signing keypair's own public
    // key: a self-referential check would stay green even if the
    // SPKI spliced the wrong 32 bytes.
    final wireKey = SimplePublicKey(
      base64Decode((jsonDecode(rawBody) as Map)['publicKey'] as String)
          .sublist(12),
      type: KeyPairType.ed25519,
    );
    final valid = await Ed25519().verify(
      payload,
      signature: Signature(signature, publicKey: wireKey),
    );
    expect(valid, isTrue);
  });

  test('the request door maps the 202 pending response', () async {
    final service = DeviceIdentityService(store: _FakeStore());
    final identity = await _identity(service);
    late http.Request seen;
    final client = CollectionClient(
      client: MockClient((request) async {
        seen = request;
        return http.Response('{"status": "pending"}', 202);
      }),
    );

    final outcome = await client.register(
      base: Uri.parse('https://svc.example'),
      identity: identity,
      appToken: 'app-token',
    );
    expect(outcome, EnrollmentOutcome.pending);
    // No code in the body — the request door.
    expect((jsonDecode(seen.body) as Map)['enrollmentCode'], isNull);
  });

  test('status signs a GET over the empty body and maps the states', () async {
    final service = DeviceIdentityService(store: _FakeStore());
    final identity = await _identity(service);

    for (final (statusText, expected) in [
      ('pending', EnrollmentStatus.pending),
      ('approved', EnrollmentStatus.approved),
      ('rejected', EnrollmentStatus.rejected),
      ('expired', EnrollmentStatus.expired),
    ]) {
      late http.Request seen;
      final client = CollectionClient(
        client: MockClient((request) async {
          seen = request;
          return http.Response('{"status": "$statusText"}', 200);
        }),
      );

      final status = await client.enrollmentStatus(
        base: Uri.parse('https://svc.example'),
        identity: identity,
        appToken: 'app-token',
      );
      expect(status, expected);

      // The GET signature hashes the empty byte sequence.
      expect(seen.method, 'GET');
      expect(seen.url.toString(), 'https://svc.example/v1/enrollment/status');
      final timestamp = seen.headers['x-timestamp']!;
      final emptyHash = (await Sha256().hash(Uint8List(0))).bytes
          .map((b) => b.toRadixString(16).padLeft(2, '0'))
          .join();
      final payload = utf8.encode(
        'GET\n/v1/enrollment/status\n$emptyHash\n$timestamp',
      );
      // The key the Worker looks up: the SPKI field register sent
      // (what it stores), not the keypair's own public key.
      final wireKey = SimplePublicKey(
        base64Decode(identity.publicKeySpkiBase64).sublist(12),
        type: KeyPairType.ed25519,
      );
      expect(
        await Ed25519().verify(
          payload,
          signature: Signature(
            base64Decode(seen.headers['x-signature']!),
            publicKey: wireKey,
          ),
        ),
        isTrue,
      );
    }
  });

  test('the signed mint posts the exact body with both factors', () async {
    final service = DeviceIdentityService(store: _FakeStore());
    final identity = await _identity(service);

    late http.Request seen;
    final client = CollectionClient(
      client: MockClient((request) async {
        seen = request;
        return http.Response(
          jsonEncode({
            'codes': [
              {'code': 'AB1CD2EFGH', 'expiresAt': 1767225600},
            ],
          }),
          201,
        );
      }),
    );

    final codes = await client.adminMintCodes(
      base: Uri.parse('https://svc.example'),
      identity: identity,
      secret: 'promo-secret',
      count: 5,
    );
    expect(codes.single.code, 'AB1CD2EFGH');

    expect(seen.url.toString(), 'https://svc.example/v1/admin/codes');
    expect(seen.method, 'POST');
    expect(seen.headers['x-admin-secret'], 'promo-secret');
    // The signature (plus the secret) is the whole credential — no
    // bearer rides a signed admin call.
    expect(seen.headers.containsKey('authorization'), isFalse);
    expect(jsonDecode(seen.body), {'count': 5, 'ttlSeconds': 14 * 24 * 3600});
    await _expectValidSignature(
      seen,
      'POST',
      '/v1/admin/codes',
      seen.body,
      identity,
    );
  });

  test('the signed list sends the query but signs the bare path', () async {
    final service = DeviceIdentityService(store: _FakeStore());
    final identity = await _identity(service);

    late http.Request seen;
    final client = CollectionClient(
      client: MockClient((request) async {
        seen = request;
        return http.Response(
          jsonEncode({
            'enrollments': [
              {
                'device_id': '0123456789abcdef0123456789abcdef',
                'public_key': identity.publicKeySpkiBase64,
                'status': 'pending',
                'platform': 'android',
                'app_version': null,
                'created_at': 1767139200,
                'expires_at': 1768348800,
              },
            ],
          }),
          200,
        );
      }),
    );

    final enrollments = await client.adminListEnrollments(
      base: Uri.parse('https://svc.example'),
      identity: identity,
      secret: 'promo-secret',
    );
    expect(enrollments.single.deviceId, '0123456789abcdef0123456789abcdef');

    // The query rides the URL; the signature covers the pathname
    // only — the Worker verifies `new URL(url).pathname`.
    expect(
      seen.url.toString(),
      'https://svc.example/v1/admin/enrollments?status=pending',
    );
    expect(seen.method, 'GET');
    await _expectValidSignature(
      seen,
      'GET',
      '/v1/admin/enrollments',
      '',
      identity,
    );
  });

  test('the signed list accepts a response above the default cap', () async {
    final service = DeviceIdentityService(store: _FakeStore());
    final identity = await _identity(service);
    final rows = [
      for (var i = 0; i < 500; i++)
        {
          'device_id': i.toRadixString(16).padLeft(32, '0'),
          'public_key': identity.publicKeySpkiBase64,
          'status': 'pending',
          'platform': 'android',
          'app_version': null,
          'created_at': 1767139200,
          'expires_at': 1768348800,
        },
    ];
    final payload = jsonEncode({'enrollments': rows});
    expect(utf8.encode(payload).length, greaterThan(defaultMaxResponseBytes));
    final client = CollectionClient(
      client: MockClient((request) async => http.Response(payload, 200)),
    );

    final enrollments = await client.adminListEnrollments(
      base: Uri.parse('https://svc.example'),
      identity: identity,
      secret: 'promo-secret',
    );

    expect(enrollments, hasLength(500));
  });

  test('the signed decision posts an empty body signed as empty', () async {
    final service = DeviceIdentityService(store: _FakeStore());
    final identity = await _identity(service);

    late http.Request seen;
    final client = CollectionClient(
      client: MockClient((request) async {
        seen = request;
        return http.Response('', 204);
      }),
    );

    await client.adminDecideEnrollment(
      base: Uri.parse('https://svc.example'),
      identity: identity,
      secret: 'promo-secret',
      deviceId: '0123456789abcdef0123456789abcdef',
      approve: true,
    );

    expect(
      seen.url.toString(),
      'https://svc.example/v1/admin/enrollments/0123456789abcdef0123456789abcdef/approve',
    );
    expect(seen.method, 'POST');
    expect(seen.body, '');
    expect(seen.headers['x-admin-secret'], 'promo-secret');
    await _expectValidSignature(
      seen,
      'POST',
      '/v1/admin/enrollments/0123456789abcdef0123456789abcdef/approve',
      '',
      identity,
    );
  });

  test('the signed promote returns the minted secret', () async {
    final service = DeviceIdentityService(store: _FakeStore());
    final identity = await _identity(service);

    late http.Request seen;
    final client = CollectionClient(
      client: MockClient((request) async {
        seen = request;
        return http.Response('{"adminId": "abc-123", "secret": "s3cret"}', 201);
      }),
    );

    final promoted = await client.adminPromoteDevice(
      base: Uri.parse('https://svc.example'),
      identity: identity,
      secret: 'promo-secret',
      deviceId: '0123456789abcdef0123456789abcdef',
    );

    expect(promoted.adminId, 'abc-123');
    expect(promoted.secret, 's3cret');
    expect(jsonDecode(seen.body), {
      'kind': 'device',
      'deviceId': '0123456789abcdef0123456789abcdef',
    });
    await _expectValidSignature(
      seen,
      'POST',
      '/v1/admin/admins',
      seen.body,
      identity,
    );
  });

  test('adminMe carries the secret only when one exists', () async {
    final service = DeviceIdentityService(store: _FakeStore());
    final identity = await _identity(service);

    late http.Request seen;
    final client = CollectionClient(
      client: MockClient((request) async {
        seen = request;
        return http.Response(
          jsonEncode({
            'kind': 'admin',
            'adminId': 'abc-123',
            'deviceId': identity.deviceId,
            'pendingEnrollments': 2,
          }),
          200,
        );
      }),
    );

    final withSecret = await client.adminMe(
      base: Uri.parse('https://svc.example'),
      identity: identity,
      secret: 'promo-secret',
    );
    expect(withSecret.pendingEnrollments, 2);
    expect(seen.headers['x-admin-secret'], 'promo-secret');

    // The legacy shape: no secret stored, no header sent.
    await client.adminMe(
      base: Uri.parse('https://svc.example'),
      identity: identity,
    );
    expect(seen.headers.containsKey('x-admin-secret'), isFalse);
  });
}
