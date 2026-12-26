/// The admin API client against a mock transport: request shaping
/// (paths, bearer header, JSON bodies) and response parsing,
/// including the Worker's uniform error body. The contract is
/// docs/DATA_SERVICE.md "Endpoints" — these tests pin the client to
/// it.
library;

import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:upshot/service/admin_api.dart';
import 'package:upshot/service/transport.dart';

void main() {
  test(
    'health hits /v1/health without auth, trailing slash tolerated',
    () async {
      late http.Request seen;
      final api = AdminApi(
        client: MockClient((request) async {
          seen = request;
          return http.Response('{"version": "0.1.0"}', 200);
        }),
      );

      final version = await api.serviceHealth(
        Uri.parse('http://localhost:8787/'),
      );

      expect(version, '0.1.0');
      expect(seen.url.toString(), 'http://localhost:8787/v1/health');
      expect(seen.headers['authorization'], isNull);
    },
  );

  test('mintCodes posts count and TTL with the bearer token', () async {
    late http.Request seen;
    final api = AdminApi(
      client: MockClient((request) async {
        seen = request;
        return http.Response(
          jsonEncode({
            'codes': [
              {'code': 'AB1CD2EFGH', 'expiresAt': 1800000000},
            ],
          }),
          201,
        );
      }),
    );

    final codes = await api.mintCodes(
      base: Uri.parse('https://svc.example'),
      token: 'op-token',
      count: 5,
      ttlSeconds: 3600,
    );

    expect(seen.url.toString(), 'https://svc.example/v1/admin/codes');
    expect(seen.headers['authorization'], 'Bearer op-token');
    expect(seen.headers['content-type'], 'application/json');
    expect(jsonDecode(seen.body), {'count': 5, 'ttlSeconds': 3600});
    expect(codes.single.code, 'AB1CD2EFGH');
    expect(
      codes.single.expiresAt,
      DateTime.fromMillisecondsSinceEpoch(1800000000 * 1000, isUtc: true),
    );
  });

  test('listEnrollments parses pending rows', () async {
    late http.Request seen;
    final api = AdminApi(
      client: MockClient((request) async {
        seen = request;
        return http.Response(
          jsonEncode({
            'enrollments': [
              {
                'device_id': '0123456789abcdef0123456789abcdef',
                'public_key': 'cHVi',
                'status': 'pending',
                'platform': 'android',
                'app_version': '0.4.0+42',
                'created_at': 1800000000,
                'expires_at': 1801210000,
              },
            ],
          }),
          200,
        );
      }),
    );

    final pending = await api.listEnrollments(
      base: Uri.parse('https://svc.example'),
      token: 'op-token',
    );

    expect(
      seen.url.toString(),
      'https://svc.example/v1/admin/enrollments?status=pending',
    );
    expect(pending.single.deviceId, '0123456789abcdef0123456789abcdef');
    expect(pending.single.platform, 'android');
    expect(pending.single.status, 'pending');
  });

  test('listEnrollments accepts a response above the default cap', () async {
    final rows = [
      for (var i = 0; i < 500; i++)
        {
          'device_id': i.toRadixString(16).padLeft(32, '0'),
          'public_key': 'cHVi',
          'status': 'pending',
          'platform': 'android',
          'app_version': '0.4.0+42',
          'created_at': 1800000000,
          'expires_at': 1801210000,
        },
    ];
    final payload = jsonEncode({'enrollments': rows});
    expect(utf8.encode(payload).length, greaterThan(defaultMaxResponseBytes));
    final api = AdminApi(
      client: MockClient((request) async => http.Response(payload, 200)),
    );

    final pending = await api.listEnrollments(
      base: Uri.parse('https://svc.example'),
      token: 'op-token',
    );

    expect(pending, hasLength(500));
  });

  test('decideEnrollment routes approve and reject to their paths', () async {
    for (final approve in [true, false]) {
      late http.Request seen;
      final api = AdminApi(
        client: MockClient((request) async {
          seen = request;
          return http.Response('', 204);
        }),
      );

      await api.decideEnrollment(
        base: Uri.parse('https://svc.example'),
        token: 'op-token',
        deviceId: '0123456789abcdef0123456789abcdef',
        approve: approve,
      );

      expect(
        seen.url.toString(),
        'https://svc.example/v1/admin/enrollments/0123456789abcdef0123456789abcdef/'
        '${approve ? 'approve' : 'reject'}',
      );
      // The decision lives in the path; the body is empty (the
      // Worker reads it only for signature verification).
      expect(seen.body, isEmpty);
    }
  });

  test('promoteDevice posts the device kind and returns id + secret', () async {
    late http.Request seen;
    final api = AdminApi(
      client: MockClient((request) async {
        seen = request;
        return http.Response('{"adminId": "abc-123", "secret": "s3cret"}', 201);
      }),
    );

    final promoted = await api.promoteDevice(
      base: Uri.parse('https://svc.example'),
      token: 'op-token',
      deviceId: '0123456789abcdef0123456789abcdef',
    );

    expect(seen.url.toString(), 'https://svc.example/v1/admin/admins');
    expect(jsonDecode(seen.body), {
      'kind': 'device',
      'deviceId': '0123456789abcdef0123456789abcdef',
    });
    expect(promoted.adminId, 'abc-123');
    expect(promoted.secret, 's3cret');
  });

  test('errors carry the Worker uniform body', () async {
    final api = AdminApi(
      client: MockClient(
        (request) async => http.Response(
          jsonEncode({
            'error': {
              'code': 'identity_dead',
              'message': 'deviceId is revoked or deleted',
            },
          }),
          409,
        ),
      ),
    );

    await expectLater(
      api.decideEnrollment(
        base: Uri.parse('https://svc.example'),
        token: 'op-token',
        deviceId: '0123456789abcdef0123456789abcdef',
        approve: true,
      ),
      throwsA(
        isA<AdminApiException>()
            .having((e) => e.status, 'status', 409)
            .having((e) => e.code, 'code', 'identity_dead')
            .having(
              (e) => e.toString(),
              'toString',
              'identity_dead: deviceId is revoked or deleted',
            ),
      ),
    );
  });

  test('a transport failure surfaces as a status-0 exception', () async {
    final api = AdminApi(
      client: MockClient(
        (request) async => throw Exception('connection refused'),
      ),
    );

    await expectLater(
      api.serviceHealth(Uri.parse('http://localhost:8787')),
      throwsA(
        isA<AdminApiException>()
            .having((e) => e.status, 'status', 0)
            .having((e) => e.code, 'code', isNull),
      ),
    );
  });
}
