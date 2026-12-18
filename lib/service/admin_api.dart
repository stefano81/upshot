/// The collection service's admin surface (#36) — the operator half
/// of the enrollment procedure (docs/DATA_SERVICE.md "Admins").
///
/// Thin and typed over the Worker's `/v1/admin/*` endpoints: mint
/// enrollment codes (the sync door's keys), list pending enrollments
/// with approve/reject (the async door), and promote a device to
/// admin. Authentication is a bearer token — the operator token or
/// any admin token; promoted devices sign instead, which is #37's
/// app-side work.
///
/// Deliberately stateless: every call carries its endpoint and
/// token, so there is no hidden session to invalidate when the
/// operator rotates credentials. Failures throw [AdminApiException]
/// carrying the Worker's uniform `{error: {code, message}}` body —
/// operator tooling always shows the technical reason.
library;

import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;

/// The uniform error the Worker returns, or a transport failure.
class AdminApiException implements Exception {
  AdminApiException(this.status, this.code, this.message);

  /// HTTP status; 0 means the request never completed (network,
  /// timeout).
  final int status;

  /// The Worker's error code, when the body was the uniform shape.
  final String? code;

  final String message;

  @override
  String toString() => code == null ? message : '$code: $message';
}

/// A freshly minted enrollment code — visible exactly once, here.
class MintedCode {
  const MintedCode({required this.code, required this.expiresAt});

  final String code;
  final DateTime expiresAt;
}

/// An enrollment row (the async door's queue, or its history).
class EnrollmentInfo {
  const EnrollmentInfo({
    required this.deviceId,
    required this.publicKey,
    required this.status,
    required this.createdAt,
    required this.expiresAt,
    this.platform,
    this.appVersion,
  });

  final String deviceId;
  final String publicKey;
  final String status;
  final String? platform;
  final String? appVersion;
  final DateTime createdAt;
  final DateTime expiresAt;
}

/// Constructs the API with a real client; tests inject a fake.
final adminApiProvider = Provider<AdminApi>((_) => AdminApi());

class AdminApi {
  AdminApi({http.Client? client, this.timeout = const Duration(seconds: 15)})
    : _client = client ?? http.Client();

  final http.Client _client;
  final Duration timeout;

  /// The service's own version — the cheapest reachability check.
  Future<String> serviceHealth(Uri base) async {
    final body = await _get(base, '/v1/health', token: null);
    return (body['version'] as String?) ?? 'unknown';
  }

  /// Mints [count] single-use enrollment codes valid for
  /// [ttlSeconds]. The response is the only time the codes exist in
  /// the clear outside the operator's handoff.
  Future<List<MintedCode>> mintCodes({
    required Uri base,
    required String token,
    int count = 1,
    int ttlSeconds = 14 * 24 * 3600,
  }) async {
    final body = await _post(base, '/v1/admin/codes', token, {
      'count': count,
      'ttlSeconds': ttlSeconds,
    });
    final codes = _expectList(body, 'codes');
    return [
      for (final entry in codes)
        MintedCode(
          code: entry['code'] as String,
          expiresAt: _date(entry['expiresAt'] as int),
        ),
    ];
  }

  Future<List<EnrollmentInfo>> listEnrollments({
    required Uri base,
    required String token,
    String status = 'pending',
  }) async {
    final body = await _get(
      base,
      // The status is operator-influenced API surface — encode it,
      // don't interpolate (a '&' or '+' would re-shape the query).
      '/v1/admin/enrollments?status=${Uri.encodeQueryComponent(status)}',
      token: token,
    );
    final enrollments = _expectList(body, 'enrollments');
    return [
      for (final entry in enrollments)
        EnrollmentInfo(
          deviceId: entry['device_id'] as String,
          publicKey: entry['public_key'] as String,
          status: entry['status'] as String,
          platform: entry['platform'] as String?,
          appVersion: entry['app_version'] as String?,
          createdAt: _date(entry['created_at'] as int),
          expiresAt: _date(entry['expires_at'] as int),
        ),
    ];
  }

  /// The async door's decision. Approving a dead identity is the
  /// service's 409 (sticky deletion).
  Future<void> decideEnrollment({
    required Uri base,
    required String token,
    required String deviceId,
    required bool approve,
  }) => _post(
    base,
    '/v1/admin/enrollments/$deviceId/${approve ? 'approve' : 'reject'}',
    token,
    null,
  );

  /// Promotes a registered device to admin by its deviceId; its own
  /// Ed25519 signature then authorizes admin calls.
  Future<String> promoteDevice({
    required Uri base,
    required String token,
    required String deviceId,
  }) async {
    final body = await _post(base, '/v1/admin/admins', token, {
      'kind': 'device',
      'deviceId': deviceId,
    });
    return body['adminId'] as String;
  }

  /// A 2xx body missing its key array — a wrong-endpoint or
  /// wrong-version service answering JSON of another shape.
  static List<dynamic> _expectList(Map<String, dynamic> body, String key) {
    final value = body[key];
    if (value is! List) {
      throw AdminApiException(0, null, 'malformed response: no "$key" array');
    }
    return value;
  }

  // ---- plumbing ----

  Future<Map<String, dynamic>> _get(
    Uri base,
    String path, {
    required String? token,
  }) => _send('GET', base, path, token, null);

  Future<Map<String, dynamic>> _post(
    Uri base,
    String path,
    String? token,
    Map<String, dynamic>? body,
  ) => _send('POST', base, path, token, body);

  Future<Map<String, dynamic>> _send(
    String method,
    Uri base,
    String path,
    String? token,
    Map<String, dynamic>? body,
  ) async {
    final uri = Uri.parse('${_normalize(base)}$path');
    final request = http.Request(method, uri);
    if (token != null) request.headers['authorization'] = 'Bearer $token';
    if (body != null) {
      request.headers['content-type'] = 'application/json';
      request.body = jsonEncode(body);
    }

    final http.StreamedResponse response;
    try {
      response = await _client.send(request).timeout(timeout);
    } on Object {
      // Transport-level failure: no status, no uniform body.
      throw AdminApiException(0, null, 'request failed: $method $path');
    }

    final String text;
    try {
      text = await response.stream.bytesToString();
    } on Object {
      throw AdminApiException(0, null, 'response interrupted: $method $path');
    }

    // The edge — not the Worker — answers some failures (script
    // crashes, 5xx gateways) with HTML pages, and a mistyped
    // endpoint can serve any JSON-less 200. A non-JSON body must
    // surface as an AdminApiException carrying the status, not
    // escape as a parse error.
    final dynamic decoded;
    if (text.isEmpty) {
      decoded = const <String, dynamic>{};
    } else {
      try {
        decoded = jsonDecode(text);
      } on FormatException {
        throw AdminApiException(
          response.statusCode,
          null,
          'response body is not JSON',
        );
      }
    }
    if (decoded is! Map<String, dynamic>) {
      throw AdminApiException(
        response.statusCode,
        null,
        'response body is not a JSON object',
      );
    }
    final map = decoded;

    if (response.statusCode >= 400) {
      final error = map['error'];
      throw AdminApiException(
        response.statusCode,
        error is Map ? error['code'] as String? : null,
        error is Map
            ? (error['message'] as String? ?? 'request failed')
            : 'request failed',
      );
    }
    return map;
  }

  /// Endpoint without a trailing slash, so `base + path` joins.
  static String _normalize(Uri base) {
    var s = base.toString();
    while (s.endsWith('/')) {
      s = s.substring(0, s.length - 1);
    }
    return s;
  }

  /// The Worker stores unix seconds.
  static DateTime _date(int seconds) =>
      DateTime.fromMillisecondsSinceEpoch(seconds * 1000, isUtc: true);
}
