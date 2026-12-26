/// The collection service's admin surface (#36) — the operator half
/// of the enrollment procedure (docs/DATA_SERVICE.md "Admins").
///
/// Thin and typed over the Worker's `/v1/admin/*` endpoints: mint
/// enrollment codes (the sync door's keys), list pending enrollments
/// with approve/reject (the async door), promote a device to
/// admin, and the actor echo `me` (#49's verified-admin gate).
/// Authentication is a bearer token — the operator token or
/// any admin token; promoted devices sign instead, which is the
/// device client's (#42) signing, reused.
///
/// Deliberately stateless: every call carries its endpoint and
/// token, so there is no hidden session to invalidate when the
/// operator rotates credentials. The HTTP plumbing and the failure
/// contract live in transport.dart, shared with the device-signed
/// collection client — both clients speak exactly the same
/// hardened send.
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;

import 'transport.dart';

/// The admin surface's error type — the shared transport's
/// (kept as a name so operator tooling and its tests read naturally).
typedef AdminApiException = ApiException;

/// A freshly minted enrollment code — visible exactly once, here.
class MintedCode {
  const MintedCode({required this.code, required this.expiresAt});

  final String code;
  final DateTime expiresAt;
}

/// A promote outcome: the adminId plus, on services since
/// 2026-12-21, the minted promotion secret — the device door's
/// second factor, shown exactly once at hand-off.
typedef PromotionResult = ({String adminId, String? secret});

/// The actor echo — `GET /v1/admin/me`'s answer (#49): which
/// credential opened the admin surface. The app's verified-admin
/// gate watches this, not any local flag; a 401 (the transport's
/// [ApiException]) is the "no".
class AdminActorEcho {
  const AdminActorEcho({
    required this.kind,
    this.adminId,
    this.deviceId,
    this.pendingEnrollments = 0,
  });

  /// `'operator'` or `'admin'`.
  final String kind;

  /// The admins-row id, when the credential is an admin (token or
  /// promoted device); the operator is not a row.
  final String? adminId;

  /// The promoted device's own id, when the credential was its
  /// signature.
  final String? deviceId;

  /// Pending enrollment requests waiting on an operator decision —
  /// the thin app's whole admin workload: a count on the settings
  /// tile, the list and the decision living in the operator CLI.
  /// Absent on services older than 2026-12-21; 0 then.
  final int pendingEnrollments;

  factory AdminActorEcho.fromJson(Map<String, dynamic> json) {
    final kind = json['kind'];
    if (kind != 'operator' && kind != 'admin') {
      // A 2xx that is not the promised shape — same posture as the
      // transport's non-JSON hardening: surface it, never parse
      // around it.
      throw ApiException(0, null, 'malformed actor echo');
    }
    final pending = json['pendingEnrollments'];
    return AdminActorEcho(
      kind: kind,
      adminId: json['adminId'] as String?,
      deviceId: json['deviceId'] as String?,
      pendingEnrollments: pending is int && pending > 0 ? pending : 0,
    );
  }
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

/// The Worker stores unix seconds.
DateTime _date(int seconds) =>
    DateTime.fromMillisecondsSinceEpoch(seconds * 1000, isUtc: true);

/// Parses a mint response — one reader for the Worker's shape, shared
/// by the bearer door here and the signature door in the collection
/// client, so the two cannot drift.
List<MintedCode> parseMintedCodes(Map<String, dynamic> body) {
  final codes = expectList(body, 'codes');
  return [
    for (final Map<String, dynamic> entry in codes)
      MintedCode(
        code: entry['code'] as String,
        expiresAt: _date(entry['expiresAt'] as int),
      ),
  ];
}

/// Parses an enrollments list — see [parseMintedCodes] for why one
/// reader.
List<EnrollmentInfo> parseEnrollments(Map<String, dynamic> body) {
  final enrollments = expectList(body, 'enrollments');
  return [
    for (final Map<String, dynamic> entry in enrollments)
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

/// Parses a promote response — the secret rides only services since
/// 2026-12-21; older ones answer adminId alone.
PromotionResult parsePromotion(Map<String, dynamic> body) =>
    (adminId: body['adminId'] as String, secret: body['secret'] as String?);

class AdminApi {
  AdminApi({http.Client? client, this.timeout = const Duration(seconds: 15)})
    : _client = client ?? http.Client();

  final http.Client _client;
  final Duration timeout;

  /// The service's own version — the cheapest reachability check.
  Future<String> serviceHealth(Uri base) async {
    final body = await sendJson(
      base: base,
      path: '/v1/health',
      method: 'GET',
      client: _client,
      timeout: timeout,
    );
    return (body['version'] as String?) ?? 'unknown';
  }

  /// GET /v1/admin/me with the bearer credential (operator or token
  /// admin) — the verified-admin gate's check (#49). A promoted
  /// device signs instead: [CollectionClient.adminMe].
  Future<AdminActorEcho> me({required Uri base, required String token}) async {
    final body = await sendJson(
      base: base,
      path: '/v1/admin/me',
      method: 'GET',
      client: _client,
      bearerToken: token,
      timeout: timeout,
    );
    return AdminActorEcho.fromJson(body);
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
    final body = await sendJson(
      base: base,
      path: '/v1/admin/codes',
      method: 'POST',
      client: _client,
      bearerToken: token,
      body: {'count': count, 'ttlSeconds': ttlSeconds},
      timeout: timeout,
    );
    return parseMintedCodes(body);
  }

  Future<List<EnrollmentInfo>> listEnrollments({
    required Uri base,
    required String token,
    String status = 'pending',
  }) async {
    final body = await sendJson(
      base: base,
      // The status is operator-influenced API surface — encode it,
      // don't interpolate (a '&' or '+' would reshape the query).
      path: '/v1/admin/enrollments?status=${Uri.encodeQueryComponent(status)}',
      method: 'GET',
      client: _client,
      bearerToken: token,
      timeout: timeout,
      maxResponseBytes: maxListResponseBytes,
    );
    return parseEnrollments(body);
  }

  /// The async door's decision. Approving a dead identity is the
  /// service's 409 (sticky deletion).
  Future<void> decideEnrollment({
    required Uri base,
    required String token,
    required String deviceId,
    required bool approve,
  }) => sendJson(
    base: base,
    path: '/v1/admin/enrollments/$deviceId/${approve ? 'approve' : 'reject'}',
    method: 'POST',
    client: _client,
    bearerToken: token,
    timeout: timeout,
  );

  /// Promotes a registered device to admin by its deviceId. Since
  /// 2026-12-21 the response also carries the minted promotion
  /// secret — the second factor the device types into its admin
  /// screen once; older services answer adminId alone.
  Future<PromotionResult> promoteDevice({
    required Uri base,
    required String token,
    required String deviceId,
  }) async {
    final body = await sendJson(
      base: base,
      path: '/v1/admin/admins',
      method: 'POST',
      client: _client,
      bearerToken: token,
      body: {'kind': 'device', 'deviceId': deviceId},
      timeout: timeout,
    );
    return parsePromotion(body);
  }
}
