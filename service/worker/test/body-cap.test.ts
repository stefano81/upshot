/// Body caps (#119 SEC-119-25 and the chunked-body residual): a
/// declared over-cap Content-Length is refused before reading, and
/// a chunked/unknown-length body is streamed only to the cap.

import { expect, test } from 'vitest';
import { contentLengthExceeds, readBodyWithCap, readJsonBody } from '../src/http';

function request(headers: Record<string, string> = {}): Request {
  return new Request('https://example.com/v1/runs', { method: 'POST', headers });
}

function streamRequest(chunks: Uint8Array[]): Request {
  const stream = new ReadableStream<Uint8Array>({
    start(controller) {
      for (const chunk of chunks) controller.enqueue(chunk);
      controller.close();
    },
  });
  return new Request('https://example.com/v1/runs', {
    method: 'POST',
    body: stream,
  } as RequestInit);
}

test('contentLengthExceeds: declared length over the cap', () => {
  expect(contentLengthExceeds(request({ 'content-length': '101' }), 100)).toBe(true);
  expect(contentLengthExceeds(request({ 'content-length': '100' }), 100)).toBe(false);
  expect(contentLengthExceeds(request({ 'content-length': '0' }), 100)).toBe(false);
});

test('contentLengthExceeds: missing or malformed headers defer to the streaming cap', () => {
  expect(contentLengthExceeds(request(), 100)).toBe(false);
  expect(contentLengthExceeds(request({ 'content-length': 'abc' }), 100)).toBe(false);
  expect(contentLengthExceeds(request({ 'content-length': '-1' }), 100)).toBe(false);
});

test('readBodyWithCap: a chunked body at the cap is read exactly', async () => {
  const result = await readBodyWithCap(
    streamRequest([new Uint8Array(60), new Uint8Array(40)]),
    100,
  );
  expect(result.ok).toBe(true);
  if (result.ok) expect(result.bytes.byteLength).toBe(100);
});

test('readBodyWithCap: a chunked body over the cap is refused', async () => {
  const result = await readBodyWithCap(
    streamRequest([new Uint8Array(60), new Uint8Array(60)]),
    100,
  );
  expect(result).toEqual({ ok: false, status: 413 });
});

test('readJsonBody: a chunked JSON body parses under the cap', async () => {
  const bytes = new TextEncoder().encode('{"hello":"world"}');
  const result = await readJsonBody(streamRequest([bytes]), 1024);
  expect(result).toEqual({ ok: true, value: { hello: 'world' } });
});
