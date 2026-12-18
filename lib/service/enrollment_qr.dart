/// The enrollment QR's payload codec (#52): the scan is the full
/// bootstrap — endpoint and code, nothing typed. A versioned JSON
/// envelope supersedes the bare-code QR (#35) on purpose; bare
/// codes and typed codes remain accepted, so nothing that worked
/// before stops working.
///
/// The endpoint is public information — fine to carry. The
/// APP_TOKEN never rides a QR: it is release-baked (or
/// dev-pasted), and a long-lived token in a distributable QR is a
/// leak by construction. A codec test pins its absence.
///
/// Trust (docs/DATA_SERVICE.md "Enrollment codes", the superseded
/// no-URL decision): a swapped QR points the device's contributions
/// at an attacker's endpoint, so the enrollment screen shows the
/// target domain and asks one explicit confirmation before
/// consuming a non-official one — the same hostile-but-acceptable
/// in-person-handoff call as admin-token distribution.
library;

import 'dart:convert';

/// The v1 envelope: `{"v":1,"code":"…","url":"https://…"}`.
class EnrollmentQrPayload {
  const EnrollmentQrPayload({required this.code, this.endpoint});

  /// The envelope version this codec speaks.
  static const int version = 1;

  /// The enrollment code (Crockford base32 — no braces, so the
  /// envelope and bare-code shapes cannot collide).
  final String code;

  /// The service endpoint the code's service lives at — the QR's
  /// whole point. Null in a code-only envelope; the screen's
  /// resolution then falls through to the stored override / the
  /// official default.
  final String? endpoint;

  /// The QR string: the v1 envelope, JSON-encoded. Exactly the
  /// `v`/`code`/`url` keys — nothing else rides (the token pin).
  String encode() => jsonEncode({
    'v': version,
    'code': code,
    if (endpoint != null) 'url': endpoint,
  });
}

/// What a scanned string decoded to.
sealed class ScannedEnrollmentCode {
  const ScannedEnrollmentCode();
}

/// A bare code string — the pre-#52 QR shape and typed codes.
class BareEnrollmentCode extends ScannedEnrollmentCode {
  const BareEnrollmentCode(this.code);

  final String code;
}

/// The v1 envelope: the code plus its service endpoint.
class EnvelopeEnrollmentCode extends ScannedEnrollmentCode {
  const EnvelopeEnrollmentCode(this.payload);

  final EnrollmentQrPayload payload;
}

/// An envelope from a newer app — a version this one cannot read.
/// The archer needs an app update, not a confusing
/// invalid-enrollment-code failure.
class FutureEnrollmentCode extends ScannedEnrollmentCode {
  const FutureEnrollmentCode(this.version);

  final int version;
}

/// Decodes a scanned string. Anything that is not a JSON object
/// carrying a version reads as a bare code — codes are Crockford
/// base32, so a real code can never look like the envelope.
ScannedEnrollmentCode scanEnrollmentCode(String scanned) {
  final trimmed = scanned.trim();
  if (!trimmed.startsWith('{')) return BareEnrollmentCode(trimmed);
  final Object? decoded;
  try {
    decoded = jsonDecode(trimmed);
  } on FormatException {
    return BareEnrollmentCode(trimmed);
  }
  if (decoded is! Map<String, dynamic>) return BareEnrollmentCode(trimmed);
  final version = decoded['v'];
  final code = decoded['code'];
  if (version is! int || code is! String || code.isEmpty) {
    // JSON, but not the envelope — a typed JSON blob is not a code
    // either; the bare-code reading lets the register door refuse
    // it with its own reason.
    return BareEnrollmentCode(trimmed);
  }
  if (version > EnrollmentQrPayload.version) {
    return FutureEnrollmentCode(version);
  }
  final url = decoded['url'];
  return EnvelopeEnrollmentCode(
    EnrollmentQrPayload(code: code, endpoint: url is String ? url : null),
  );
}
