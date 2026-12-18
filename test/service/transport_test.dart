/// The endpoint policy check (#57): the loopback allowance that
/// keeps `wrangler dev` usable, and the https requirement that
/// keeps every other host off cleartext.
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:upshot/service/transport.dart';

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
}
