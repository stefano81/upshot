/// The enrollment QR's payload codec (#52): the v1 envelope's
/// round-trip, the bare-code compatibility, the future-version
/// reading, and the pin that nothing but v/code/url rides — the
/// APP_TOKEN never appears in a QR payload.
library;

import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:upshot/service/enrollment_qr.dart';

void main() {
  test('the v1 envelope round-trips', () {
    const payload = EnrollmentQrPayload(
      code: 'AB1CD2EFGH',
      endpoint: 'https://archery-scorer-collect.stefanob.workers.dev',
    );
    final scanned = scanEnrollmentCode(payload.encode());
    final envelope = scanned as EnvelopeEnrollmentCode;
    expect(envelope.payload.code, 'AB1CD2EFGH');
    expect(
      envelope.payload.endpoint,
      'https://archery-scorer-collect.stefanob.workers.dev',
    );
  });

  test('exactly v/code/url ride — the APP_TOKEN never appears', () {
    const payload = EnrollmentQrPayload(
      code: 'AB1CD2EFGH',
      endpoint: 'https://svc.example',
    );
    final encoded = payload.encode();
    final decoded = jsonDecode(encoded) as Map<String, dynamic>;
    // The key set is the pin: no token, no credentials, nothing a
    // future field adds silently.
    expect(decoded.keys.toSet(), {'v', 'code', 'url'});
    expect(encoded.contains('token'), isFalse);
  });

  test('bare codes — the #35 QR shape and typed codes — stay bare', () {
    expect(
      scanEnrollmentCode('AB1CD2EFGH'),
      isA<BareEnrollmentCode>().having(
        (code) => code.code,
        'code',
        'AB1CD2EFGH',
      ),
    );
    // Whitespace around a typed code is not the envelope's problem.
    expect(scanEnrollmentCode(' AB1CD2EFGH '), isA<BareEnrollmentCode>());
    // JSON, but not an envelope: a typed blob reads as a bare code
    // and the register door refuses it with its own reason.
    expect(scanEnrollmentCode('{"hello": "world"}'), isA<BareEnrollmentCode>());
    expect(scanEnrollmentCode('[1,2,3]'), isA<BareEnrollmentCode>());
  });

  test('a newer envelope says so instead of failing as a bad code', () {
    final scanned = scanEnrollmentCode(
      '{"v":2,"code":"AB1CD2EFGH","url":"https://svc.example"}',
    );
    final future = scanned as FutureEnrollmentCode;
    expect(future.version, 2);
  });

  test('a code-only envelope parses with a null endpoint', () {
    final scanned = scanEnrollmentCode('{"v":1,"code":"AB1CD2EFGH"}');
    final envelope = scanned as EnvelopeEnrollmentCode;
    expect(envelope.payload.code, 'AB1CD2EFGH');
    expect(envelope.payload.endpoint, isNull);
    // Its encoding omits the url key entirely.
    expect(envelope.payload.encode(), '{"v":1,"code":"AB1CD2EFGH"}');
  });
}
