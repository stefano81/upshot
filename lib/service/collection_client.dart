/// The device-signed collection client (#42): the archer's half of
/// the enrollment procedure (docs/DATA_SERVICE.md "Enrollment
/// procedure"). Both doors of POST /v1/register, the request
/// door's polling via GET /v1/enrollment/status, and — for a
/// promoted device — the signed actor echo GET /v1/admin/me (#49).
///
/// The signature contract (the executable spec is the Worker's
/// src/auth.ts doc comment + test/helpers.ts — the Dart side must
/// produce byte-identical input): the UTF-8 encoding of exactly
///
///     <METHOD>\n<path>\n<body-sha256-hex>\n<timestamp>
///
/// signed with the device's Ed25519 key, sent as standard base64 in
/// `X-Signature`; `X-Device-Id` (32 hex) and `X-Timestamp` (ISO
/// 8601 UTC, no milliseconds — the Worker's own helper format) ride
/// along. The Worker verifies where the key is already known — the
/// status poll here, and the run/data endpoints once enrolled —
/// with ±5 min of skew allowed; register itself is gated by the
/// bearer token and the two doors (a first contact's key cannot be
/// looked up yet — possession is first proven at the status poll).
library;

import 'dart:convert';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;

import 'admin_api.dart';
import 'device_identity.dart';
import 'transport.dart';

/// What register came back as.
enum EnrollmentOutcome { approved, pending }

/// The request door's status, as the service reports it.
enum EnrollmentStatus { pending, approved, rejected, expired }

class CollectionClient {
  CollectionClient({
    http.Client? client,
    this.timeout = const Duration(seconds: 15),
  }) : _client = client ?? http.Client();

  final http.Client _client;
  final Duration timeout;

  /// POST /v1/register — both doors. With an enrollment code: the
  /// synchronous door (201/204 → approved, the receipt). Without:
  /// the asynchronous door (202 → pending; the operator decides,
  /// the device polls). A live device re-registers idempotently
  /// (approved); a dead identity gets the service's 403 — the
  /// caller surfaces sticky deletion and offers the fresh start.
  Future<EnrollmentOutcome> register({
    required Uri base,
    required DeviceIdentity identity,
    required String appToken,
    String? enrollmentCode,
    String? platform,
    String? appVersion,
  }) async {
    final body = {
      'deviceId': identity.deviceId,
      'publicKey': identity.publicKeySpkiBase64,
      'platform': ?platform,
      'appVersion': ?appVersion,
      'enrollmentCode': ?enrollmentCode,
    };
    final rawBody = jsonEncode(body);
    final headers = await _signedHeaders(
      identity,
      method: 'POST',
      path: '/v1/register',
      body: utf8.encode(rawBody),
    );
    final response = await sendJson(
      base: base,
      path: '/v1/register',
      method: 'POST',
      client: _client,
      bearerToken: appToken,
      extraHeaders: headers,
      rawBody: rawBody,
      timeout: timeout,
    );
    // 204 (empty body) → approved; 202 {status: 'pending'} → pending.
    return response['status'] == 'pending'
        ? EnrollmentOutcome.pending
        : EnrollmentOutcome.approved;
  }

  /// GET /v1/enrollment/status — the request door's polling
  /// endpoint, signed with the pending key against `enrollments`
  /// (an unapproved identity has no devices row; this is how it
  /// learns whether it now has one).
  Future<EnrollmentStatus> enrollmentStatus({
    required Uri base,
    required DeviceIdentity identity,
    required String appToken,
  }) async {
    final headers = await _signedHeaders(
      identity,
      method: 'GET',
      path: '/v1/enrollment/status',
      body: Uint8List(0),
    );
    final response = await sendJson(
      base: base,
      path: '/v1/enrollment/status',
      method: 'GET',
      client: _client,
      bearerToken: appToken,
      extraHeaders: headers,
      timeout: timeout,
    );
    return switch (response['status']) {
      'approved' => EnrollmentStatus.approved,
      'rejected' => EnrollmentStatus.rejected,
      'expired' => EnrollmentStatus.expired,
      _ => EnrollmentStatus.pending,
    };
  }

  /// GET /v1/admin/me with the device's own signature — the
  /// promoted device's half of the verified-admin gate (#49). The
  /// signature is checked against the admins row the promotion
  /// created; a device that is not admin gets the transport's 401.
  /// No bearer: the signature is the whole credential here (the
  /// Worker's admin dispatch never wants the app token).
  Future<AdminActorEcho> adminMe({
    required Uri base,
    required DeviceIdentity identity,
  }) async {
    final headers = await _signedHeaders(
      identity,
      method: 'GET',
      path: '/v1/admin/me',
      body: Uint8List(0),
    );
    final response = await sendJson(
      base: base,
      path: '/v1/admin/me',
      method: 'GET',
      client: _client,
      extraHeaders: headers,
      timeout: timeout,
    );
    return AdminActorEcho.fromJson(response);
  }

  /// The three signature headers, over the exact contract bytes.
  Future<Map<String, String>> _signedHeaders(
    DeviceIdentity identity, {
    required String method,
    required String path,
    required List<int> body,
  }) async {
    final bodyHash = (await Sha256().hash(body)).bytes
        .map((b) => b.toRadixString(16).padLeft(2, '0'))
        .join();
    // Dart's toIso8601String emits microseconds; the Worker's helper
    // format has none — strip the whole fractional part.
    final timestamp = DateTime.now().toUtc().toIso8601String().replaceAll(
      RegExp(r'\.\d+Z$'),
      'Z',
    );
    final payload = utf8.encode('$method\n$path\n$bodyHash\n$timestamp');
    final signature = await Ed25519().sign(payload, keyPair: identity.keyPair);
    return {
      'x-device-id': identity.deviceId,
      'x-timestamp': timestamp,
      'x-signature': base64Encode(signature.bytes),
    };
  }
}

/// Constructs the client with a real transport; tests inject a fake
/// (or a MockClient).
final collectionClientProvider = Provider<CollectionClient>((_) {
  return CollectionClient();
});
