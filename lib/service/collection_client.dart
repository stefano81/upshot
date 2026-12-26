/// The device-signed collection client (#42): the archer's half of
/// the enrollment procedure (docs/DATA_SERVICE.md "Enrollment
/// procedure"). Both doors of POST /v1/register, the request
/// door's polling via GET /v1/enrollment/status, and — for a
/// promoted device — the whole admin surface over its own
/// signature: the actor echo GET /v1/admin/me (#49) plus the
/// signed twins of the admin screen's actions (mint, list, decide,
/// promote). The promoted device's admin credential is two-factor
/// (2026-12-21): the signature plus the promotion secret the
/// operator hands over at promotion, riding `X-Admin-Secret`.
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
/// along. The path is the URL pathname only — no query string — so
/// the signed list call below signs `/v1/admin/enrollments` while
/// sending `?status=…`. The Worker verifies where the key is
/// already known — the status poll here, and the run/data endpoints
/// once enrolled — with ±5 min of skew allowed; register itself is
/// gated by the bearer token and the two doors (a first contact's
/// key cannot be looked up yet — possession is first proven at the
/// status poll).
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

  /// GET /v1/operator — the codeless door's contact path: where a
  /// waiting contributor reaches this endpoint's operator. Public
  /// and static (no bearer, no signature — nothing identifies the
  /// caller), fetched only once a request sits pending, so the
  /// screen can point a random installer at a human. Null when the
  /// operator has not set one; the screen then hides the section.
  Future<String?> operatorContact({required Uri base}) async {
    final response = await sendJson(
      base: base,
      path: '/v1/operator',
      method: 'GET',
      client: _client,
      timeout: timeout,
    );
    final url = response['contactUrl'];
    return url is String ? url : null;
  }

  /// GET /v1/admin/me with the device's own signature — the
  /// promoted device's half of the verified-admin gate (#49). The
  /// signature is checked against the admins row the promotion
  /// created; a device that is not admin gets the transport's 401.
  /// [secret] is the promotion secret when one was handed over —
  /// a secreted row refuses the signature alone. No bearer: the
  /// signature (plus the secret) is the whole credential here (the
  /// Worker's admin dispatch never wants the app token).
  Future<AdminActorEcho> adminMe({
    required Uri base,
    required DeviceIdentity identity,
    String? secret,
  }) async {
    final response = await _signedAdmin(
      base,
      identity,
      secret,
      method: 'GET',
      path: '/v1/admin/me',
    );
    return AdminActorEcho.fromJson(response);
  }

  /// POST /v1/admin/codes — the signed twin of the admin screen's
  /// mint, for a promoted device acting with its own credential.
  Future<List<MintedCode>> adminMintCodes({
    required Uri base,
    required DeviceIdentity identity,
    String? secret,
    int count = 1,
    int ttlSeconds = 14 * 24 * 3600,
  }) async {
    final rawBody = jsonEncode({'count': count, 'ttlSeconds': ttlSeconds});
    final body = await _signedAdmin(
      base,
      identity,
      secret,
      method: 'POST',
      path: '/v1/admin/codes',
      rawBody: rawBody,
    );
    return parseMintedCodes(body);
  }

  /// GET /v1/admin/enrollments — the signed twin of the pending
  /// list. The signature covers the bare path (the Worker verifies
  /// the pathname only); the query rides unsigned beside it.
  Future<List<EnrollmentInfo>> adminListEnrollments({
    required Uri base,
    required DeviceIdentity identity,
    String? secret,
    String status = 'pending',
  }) async {
    final body = await _signedAdmin(
      base,
      identity,
      secret,
      method: 'GET',
      path: '/v1/admin/enrollments',
      query: 'status=${Uri.encodeQueryComponent(status)}',
      maxResponseBytes: maxListResponseBytes,
    );
    return parseEnrollments(body);
  }

  /// POST /v1/admin/enrollments/{deviceId}/approve|reject — the
  /// signed twin of the decision.
  Future<void> adminDecideEnrollment({
    required Uri base,
    required DeviceIdentity identity,
    String? secret,
    required String deviceId,
    required bool approve,
  }) => _signedAdmin(
    base,
    identity,
    secret,
    method: 'POST',
    path: '/v1/admin/enrollments/$deviceId/${approve ? 'approve' : 'reject'}',
  );

  /// POST /v1/admin/admins — the signed twin of the promote. The
  /// response carries the new device's promotion secret (services
  /// since 2026-12-21): this device is its operator stand-in and
  /// must hand the secret over.
  Future<PromotionResult> adminPromoteDevice({
    required Uri base,
    required DeviceIdentity identity,
    String? secret,
    required String deviceId,
  }) async {
    final rawBody = jsonEncode({'kind': 'device', 'deviceId': deviceId});
    final body = await _signedAdmin(
      base,
      identity,
      secret,
      method: 'POST',
      path: '/v1/admin/admins',
      rawBody: rawBody,
    );
    return parsePromotion(body);
  }

  /// One admin-surface call under the device's own credential: the
  /// three signature headers over the exact contract bytes, the
  /// promotion secret beside them when one exists, no bearer. POSTs
  /// without [rawBody] sign the empty byte sequence (the decision
  /// endpoint reads no body).
  Future<Map<String, dynamic>> _signedAdmin(
    Uri base,
    DeviceIdentity identity,
    String? secret, {
    required String method,
    required String path,
    String? rawBody,
    String? query,
    int? maxResponseBytes,
  }) async {
    final bodyBytes = rawBody == null ? Uint8List(0) : utf8.encode(rawBody);
    final headers = await _signedHeaders(
      identity,
      method: method,
      path: path,
      body: bodyBytes,
    );
    return sendJson(
      base: base,
      path: query == null ? path : '$path?$query',
      method: method,
      client: _client,
      extraHeaders: {...headers, 'x-admin-secret': ?secret},
      rawBody: rawBody,
      timeout: timeout,
      maxResponseBytes: maxResponseBytes ?? defaultMaxResponseBytes,
    );
  }

  /// POST /v1/runs — the signed run record (#44). [recordJson] is
  /// the exact JSON string that was hashed for the signature
  /// (idempotency keys off these bytes; the queue builds them
  /// deterministically so retries are verbatim). The Worker
  /// answers `201 {runId}` — a verbatim retry is a free 201.
  Future<void> uploadRun({
    required Uri base,
    required DeviceIdentity identity,
    required String appToken,
    required String recordJson,
  }) async {
    final bytes = utf8.encode(recordJson);
    final headers = await _signedHeaders(
      identity,
      method: 'POST',
      path: '/v1/runs',
      body: bytes,
    );
    await sendJson(
      base: base,
      path: '/v1/runs',
      method: 'POST',
      client: _client,
      bearerToken: appToken,
      extraHeaders: headers,
      rawBody: recordJson,
      timeout: timeout,
    );
  }

  /// PUT /v1/runs/{runId}/image — the artifact bytes (#44),
  /// signed over the exact bytes. The Worker verifies
  /// `sha256(body)` against the record's `photo.artifactHash`
  /// before storing: end-to-end integrity, and a verbatim retry
  /// is a free 201.
  Future<void> uploadImage({
    required Uri base,
    required DeviceIdentity identity,
    required String appToken,
    required String runId,
    required Uint8List bytes,
  }) async {
    final headers = await _signedHeaders(
      identity,
      method: 'PUT',
      path: '/v1/runs/$runId/image',
      body: bytes,
    );
    await sendJson(
      base: base,
      path: '/v1/runs/$runId/image',
      method: 'PUT',
      client: _client,
      bearerToken: appToken,
      extraHeaders: headers,
      rawBodyBytes: bytes,
      timeout: timeout,
    );
  }

  /// DELETE /v1/data — the GDPR right (#41), signed with the
  /// strong proof-of-key request. Wipes both prefixes on the
  /// service; returns the object count so the button can report
  /// what left. The right outlives revocation: a dead identity may
  /// still delete.
  Future<int> deleteMyData({
    required Uri base,
    required DeviceIdentity identity,
    required String appToken,
  }) async {
    final headers = await _signedHeaders(
      identity,
      method: 'DELETE',
      path: '/v1/data',
      body: Uint8List(0),
    );
    final response = await sendJson(
      base: base,
      path: '/v1/data',
      method: 'DELETE',
      client: _client,
      bearerToken: appToken,
      extraHeaders: headers,
      timeout: timeout,
    );
    return (response['objectsDeleted'] as num?)?.toInt() ?? 0;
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
