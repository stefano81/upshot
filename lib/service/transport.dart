/// The shared HTTP transport for the collection service's clients
/// (the bearer-authed admin API, the device-signed collection
/// client): uniform error parsing, non-JSON-body hardening, and
/// request shaping. Extracted from AdminApi when the second client
/// arrived (#42), so both speak exactly the same failure contract.
/// The endpoint policy check (#57) lives here too — every surface
/// that takes a service URL validates through [checkEndpoint].
library;

import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

/// Default ceiling for a JSON response body. Status and mutation
/// responses are small; list endpoints opt into [maxListResponseBytes].
const int defaultMaxResponseBytes = 64 * 1024;

/// Ceiling for list endpoints that can legitimately return hundreds
/// of rows (the Worker caps these at 500).
const int maxListResponseBytes = 1024 * 1024;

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
  Uint8List? rawBodyBytes,
  Duration timeout = const Duration(seconds: 15),
  int maxResponseBytes = defaultMaxResponseBytes,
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
  if (rawBodyBytes != null) {
    // Pre-encoded binary (the image PUT): signed requests sign
    // exactly these bytes, so the wire body must be the same byte
    // sequence that was hashed.
    request.headers['content-type'] = 'application/octet-stream';
    request.bodyBytes = rawBodyBytes;
  } else if (rawBody != null) {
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
    text = await _readResponseBody(
      response,
      method: method,
      path: path,
      timeout: timeout,
      maxBytes: maxResponseBytes,
    );
  } on ApiException {
    rethrow;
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

/// Reads a response body under an overall deadline and a byte cap.
///
/// `client.send` completes when headers arrive; the body is the
/// unbounded part. The Content-Length precheck rejects an honestly
/// oversized response before reading, and the streaming count catches
/// chunked or dishonest lengths. Both paths cancel the subscription
/// rather than draining the body.
Future<String> _readResponseBody(
  http.StreamedResponse response, {
  required String method,
  required String path,
  required Duration timeout,
  required int maxBytes,
}) async {
  final contentLength = response.contentLength;
  if (contentLength != null && contentLength > maxBytes) {
    await response.stream.listen((_) {}).cancel();
    throw ApiException(0, null, 'response body too large: $method $path');
  }

  final iterator = StreamIterator<List<int>>(response.stream);
  final bytes = BytesBuilder(copy: false);
  final stopwatch = Stopwatch()..start();
  var total = 0;
  try {
    while (true) {
      final remaining = timeout - stopwatch.elapsed;
      if (remaining <= Duration.zero) {
        throw ApiException(0, null, 'response timed out: $method $path');
      }
      final bool hasNext;
      try {
        hasNext = await iterator.moveNext().timeout(remaining);
      } on TimeoutException {
        throw ApiException(0, null, 'response timed out: $method $path');
      }
      if (!hasNext) break;
      final chunk = iterator.current;
      total += chunk.length;
      if (total > maxBytes) {
        throw ApiException(0, null, 'response body too large: $method $path');
      }
      bytes.add(chunk);
    }
  } finally {
    await iterator.cancel();
  }
  return utf8.decode(bytes.takeBytes());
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

/// Why a user-entered service endpoint was rejected.
enum EndpointProblem {
  /// Not an absolute http(s) URL — a typo, a bare `host:port`, or
  /// a URL with another scheme.
  notUrl,

  /// Plain http to a non-loopback host: everything the device
  /// sends — keypair registration, request signatures, bearer
  /// token, run records, image artifacts — would travel in
  /// cleartext. The signatures keep integrity and authenticity,
  /// not confidentiality.
  insecure,
}

/// Policy-checks a user-entered service endpoint (#57): an
/// absolute http(s) URL, and plain http only for loopback hosts —
/// `wrangler dev` from a desktop build (`localhost`, `127.0.0.1`,
/// `::1`) or the Android emulator's alias for the host's loopback
/// (`10.0.2.2`). Every other host must be https. `Uri.parse` is
/// lenient — "not a url" parses as a relative URI, and
/// "localhost:8787" as scheme "localhost" — so the scheme check
/// is what actually rejects typos, before they become confusing
/// transport failures.
EndpointProblem? checkEndpoint(String raw) {
  final Uri base;
  try {
    base = Uri.parse(raw);
  } on FormatException {
    return EndpointProblem.notUrl;
  }
  if (base.scheme != 'http' && base.scheme != 'https') {
    return EndpointProblem.notUrl;
  }
  if (base.scheme == 'http' && !_isLoopback(base.host)) {
    return EndpointProblem.insecure;
  }
  return null;
}

/// Uri.parse lowercases the host and strips IPv6 brackets, so the
/// comparison set is exact strings.
bool _isLoopback(String host) {
  switch (host) {
    case 'localhost' || '127.0.0.1' || '::1' || '10.0.2.2':
      return true;
    default:
      return false;
  }
}
