/// The endpoint policy check (#57): the loopback allowance that
/// keeps `wrangler dev` usable, and the https requirement that
/// keeps every other host off cleartext.
library;

import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:upshot/service/transport.dart';

class _FakeClient extends http.BaseClient {
  _FakeClient(this._makeResponse);

  final http.StreamedResponse Function() _makeResponse;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async =>
      _makeResponse();
}

Future<Map<String, dynamic>> _send(
  http.Client client, {
  Duration timeout = const Duration(seconds: 1),
  int maxResponseBytes = defaultMaxResponseBytes,
}) => sendJson(
  base: Uri.parse('https://svc.example'),
  path: '/v1/test',
  method: 'GET',
  client: client,
  timeout: timeout,
  maxResponseBytes: maxResponseBytes,
);

final _tooLarge = throwsA(
  isA<ApiException>()
      .having((error) => error.status, 'status', 0)
      .having((error) => error.message, 'message', contains('too large')),
);

final _timedOut = throwsA(
  isA<ApiException>()
      .having((error) => error.status, 'status', 0)
      .having((error) => error.message, 'message', contains('timed out')),
);

void main() {
  test('https endpoints pass anywhere', () {
    expect(checkEndpoint('https://svc.example'), isNull);
    expect(checkEndpoint('https://svc.example:8787/v1'), isNull);
  });

  test('plain http passes for loopback hosts only', () {
    expect(checkEndpoint('http://localhost:8787'), isNull);
    expect(checkEndpoint('http://127.0.0.1:8787'), isNull);
    expect(checkEndpoint('http://[::1]:8787'), isNull);
    // The Android emulator's alias for the host's loopback — the
    // wrangler dev flow the fields' hint text describes.
    expect(checkEndpoint('http://10.0.2.2:8787'), isNull);
    // Hosts are case-insensitive; Uri.parse lowercases.
    expect(checkEndpoint('http://LOCALHOST:8787'), isNull);
  });

  test('plain http to any other host is insecure', () {
    expect(checkEndpoint('http://svc.example'), EndpointProblem.insecure);
    expect(checkEndpoint('http://192.168.1.10:8787'), EndpointProblem.insecure);
  });

  test('anything that is not an absolute http(s) URL is notUrl', () {
    expect(checkEndpoint('not a url'), EndpointProblem.notUrl);
    // Parses as scheme "localhost" — the lenient-Uri trap the
    // scheme check exists for.
    expect(checkEndpoint('localhost:8787'), EndpointProblem.notUrl);
    expect(checkEndpoint('ftp://svc.example'), EndpointProblem.notUrl);
    expect(checkEndpoint('http://svc.example:abc/'), EndpointProblem.notUrl);
  });

  test('sendJson reads a normal JSON response', () async {
    final client = _FakeClient(
      () => http.StreamedResponse(
        Stream.fromIterable([utf8.encode('{"ok":true}')]),
        200,
      ),
    );

    expect(await _send(client), {'ok': true});
  });

  test('sendJson rejects an over-cap Content-Length before reading', () async {
    final controller = StreamController<List<int>>();
    addTearDown(controller.close);
    final client = _FakeClient(
      () => http.StreamedResponse(controller.stream, 200, contentLength: 1024),
    );

    // The body never arrives; only the header precheck can reject it
    // before the timeout.
    await expectLater(
      _send(
        client,
        timeout: const Duration(milliseconds: 200),
        maxResponseBytes: 16,
      ),
      _tooLarge,
    );
  });

  test('sendJson aborts a chunked response over the byte cap', () async {
    final client = _FakeClient(
      () => http.StreamedResponse(
        Stream.fromIterable([List.filled(8, 0), List.filled(8, 0)]),
        200,
      ),
    );

    await expectLater(_send(client, maxResponseBytes: 10), _tooLarge);
  });

  test('sendJson times out a stalled response body', () async {
    final controller = StreamController<List<int>>();
    addTearDown(controller.close);
    final client = _FakeClient(
      () => http.StreamedResponse(controller.stream, 200),
    );

    await expectLater(
      _send(client, timeout: const Duration(milliseconds: 50)),
      _timedOut,
    );
  });

  test('sendJson applies one overall deadline to a trickling body', () async {
    Stream<List<int>> trickling() async* {
      for (var i = 0; i < 5; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 40));
        yield utf8.encode(' ');
      }
    }

    final client = _FakeClient(() => http.StreamedResponse(trickling(), 200));

    // Gaps stay under the timeout; only an overall deadline rejects
    // the body before the stream finishes.
    await expectLater(
      _send(client, timeout: const Duration(milliseconds: 100)),
      _timedOut,
    );
  });

  test('sendJson honors an explicit larger response limit', () async {
    final payload = jsonEncode({'blob': 'x' * 128});
    final client = _FakeClient(
      () => http.StreamedResponse(
        Stream.fromIterable([utf8.encode(payload)]),
        200,
      ),
    );

    await expectLater(_send(client, maxResponseBytes: 32), _tooLarge);
    final body = await _send(client, maxResponseBytes: 4096);
    expect(body['blob'], 'x' * 128);
  });
}
