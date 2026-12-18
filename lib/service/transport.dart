/// The shared HTTP transport for the collection service's clients
/// (the bearer-authed admin API, the device-signed collection
/// client): uniform error parsing, non-JSON-body hardening, and
/// request shaping. Extracted from AdminApi when the second client
/// arrived (#42), so both speak exactly the same failure contract.
library;

import 'dart:convert';

import 'package:http/http.dart' as http;

/// The uniform error the Worker returns, or a transport failure.
/// The Worker's shape: `{error: {code, message}}` — operator- and
/// archer-facing surfaces both surface the technical reason.
class ApiException implements Exception {
  ApiException(this.status, this.code, this.message);

  /// HTTP status; 0 means the request never completed (network,
  /// timeout) or the response was not the promised JSON.
  final int status;

  /// The Worker's error code, when the body was the uniform shape.
  final String? code;

  final String message;

  @override
  String toString() => code == null ? message : '$code: $message';
}

/// Sends one JSON request and parses the response body.
///
/// Hardening (each earned in review): the edge — not the Worker —
/// answers some failures with HTML pages, and a mistyped endpoint
/// can serve any JSON-less 200, so a non-JSON body surfaces as an
/// [ApiException] carrying the status, never a parse escape; a 2xx
/// body missing its expected shape is the caller's `_expectList`
/// style check to make.
Future<Map<String, dynamic>> sendJson({
  required Uri base,
  required String path,
  required String method,
  required http.Client client,
  String? bearerToken,
  Map<String, String> extraHeaders = const {},
  Map<String, dynamic>? body,
  String? rawBody,
  Duration timeout = const Duration(seconds: 15),
}) async {
  // Endpoint without a trailing slash, so `base + path` joins.
  var s = base.toString();
  while (s.endsWith('/')) {
    s = s.substring(0, s.length - 1);
  }
  final request = http.Request(method, Uri.parse('$s$path'));
  if (bearerToken != null) {
    request.headers['authorization'] = 'Bearer $bearerToken';
  }
  request.headers.addAll(extraHeaders);
  if (rawBody != null) {
    // Pre-encoded: signed requests sign exactly these bytes, so the
    // wire body must be the same string that was hashed.
    request.headers['content-type'] = 'application/json';
    request.body = rawBody;
  } else if (body != null) {
    request.headers['content-type'] = 'application/json';
    request.body = jsonEncode(body);
  }

  final http.StreamedResponse response;
  try {
    response = await client.send(request).timeout(timeout);
  } on Object {
    throw ApiException(0, null, 'request failed: $method $path');
  }

  final String text;
  try {
    text = await response.stream.bytesToString();
  } on Object {
    throw ApiException(0, null, 'response interrupted: $method $path');
  }

  final dynamic decoded;
  if (text.isEmpty) {
    decoded = const <String, dynamic>{};
  } else {
    try {
      decoded = jsonDecode(text);
    } on FormatException {
      throw ApiException(
        response.statusCode,
        null,
        'response body is not JSON',
      );
    }
  }
  if (decoded is! Map<String, dynamic>) {
    throw ApiException(
      response.statusCode,
      null,
      'response body is not a JSON object',
    );
  }

  if (response.statusCode >= 400) {
    final error = decoded['error'];
    throw ApiException(
      response.statusCode,
      error is Map ? error['code'] as String? : null,
      error is Map
          ? (error['message'] as String? ?? 'request failed')
          : 'request failed',
    );
  }
  return decoded;
}

/// A 2xx body missing its key array — a wrong-endpoint or
/// wrong-version service answering JSON of another shape.
List<dynamic> expectList(Map<String, dynamic> body, String key) {
  final value = body[key];
  if (value is! List) {
    throw ApiException(0, null, 'malformed response: no "$key" array');
  }
  return value;
}
