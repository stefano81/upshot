/// Content-Length pre-checks (#119 SEC-119-25): an over-cap body
/// is refused before it is buffered, so a client cannot force
/// Cloudflare-maximum-size buffering ahead of the 413.

import { expect, test } from 'vitest';
import { contentLengthExceeds } from '../src/http';

function request(headers: Record<string, string> = {}): Request {
  return new Request('https://example.com/v1/runs', { method: 'POST', headers });
}

test('contentLengthExceeds: declared length over the cap', () => {
  expect(contentLengthExceeds(request({ 'content-length': '101' }), 100)).toBe(true);
  expect(contentLengthExceeds(request({ 'content-length': '100' }), 100)).toBe(false);
  expect(contentLengthExceeds(request({ 'content-length': '0' }), 100)).toBe(false);
});

test('contentLengthExceeds: missing or malformed headers defer to the post-read cap', () => {
  expect(contentLengthExceeds(request(), 100)).toBe(false);
  expect(contentLengthExceeds(request({ 'content-length': 'abc' }), 100)).toBe(false);
  expect(contentLengthExceeds(request({ 'content-length': '-1' }), 100)).toBe(false);
});
