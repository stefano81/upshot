/// stripJpegMetadata (src/jpeg.ts) — the marker walk, unit level:
/// what drops (APP1/COM), what passes (APP0/APP2/structural), the
/// zero-copy no-op, and every way the parse can fail.

import { expect, test } from 'vitest';
import { stripJpegMetadata } from '../src/jpeg';
import { EOI, SOI, cleanJpeg, concat, containsMarker, exifJpeg, segment } from './helpers';

test('a clean JPEG is a zero-copy no-op: same reference, not stripped', () => {
  const clean = cleanJpeg();
  const result = stripJpegMetadata(clean);
  expect(result.ok).toBe(true);
  if (result.ok) {
    expect(result.stripped).toBe(false);
    expect(result.bytes).toBe(clean);
  }
});

test('APP1 (EXIF) and COM drop; APP0 and structure pass verbatim', () => {
  const dirty = exifJpeg();
  const result = stripJpegMetadata(dirty);
  expect(result.ok).toBe(true);
  if (!result.ok) return;
  expect(result.stripped).toBe(true);
  expect(result.bytes.length).toBeLessThan(dirty.length);
  expect(containsMarker(result.bytes, 0xe1)).toBe(false); // APP1 gone
  expect(containsMarker(result.bytes, 0xfe)).toBe(false); // COM gone
  expect(containsMarker(result.bytes, 0xe0)).toBe(true); // JFIF kept
  expect(containsMarker(result.bytes, 0xda)).toBe(true); // scan kept
  // Stripping exifJpeg yields exactly the clean artifact — the
  // dropped segments are the only difference, byte-exact.
  expect(result.bytes).toEqual(cleanJpeg());
});

test('APP2 (ICC profile) is kept — function, not metadata', () => {
  const withIcc = concat(
    SOI,
    segment(0xe2, new TextEncoder().encode('ICC_PROFILE\0')),
    segment(0xda, new Uint8Array(6)),
    new Uint8Array([0x01]),
    EOI,
  );
  const result = stripJpegMetadata(withIcc);
  expect(result.ok).toBe(true);
  if (result.ok) {
    expect(result.stripped).toBe(false);
    expect(result.bytes).toBe(withIcc);
  }
});

test('progressive files: several scans round-trip', () => {
  const progressive = concat(
    SOI,
    segment(0xc0, new Uint8Array(15)),
    segment(0xda, new Uint8Array(6)),
    new Uint8Array([0xaa, 0xff, 0x00, 0xbb]), // stuffed byte in scan 1
    segment(0xc4, new Uint8Array(27)), // DHT between scans
    segment(0xda, new Uint8Array(6)),
    new Uint8Array([0xcc, 0xff, 0xd0, 0xdd]), // restart marker in scan 2
    EOI,
  );
  const result = stripJpegMetadata(progressive);
  expect(result.ok).toBe(true);
  if (result.ok) {
    expect(result.stripped).toBe(false);
    expect(result.bytes).toBe(progressive);
  }
});

test('unparseable inputs are rejected', () => {
  const cases: Uint8Array[] = [
    new Uint8Array(0),
    new Uint8Array([0xff]),
    new Uint8Array([0x00, 0x01, 0x02, 0x03]), // no SOI
    concat(SOI, EOI, new Uint8Array([0x00])), // trailing garbage after EOI
    concat(SOI, segment(0xdb, new Uint8Array(65))).subarray(0, 40), // truncated
    concat(SOI, new Uint8Array([0x00, 0x12])), // desync: not a marker
    concat(SOI, new Uint8Array([0xff, 0xd0])), // standalone marker in header position
    // Length overruns the file: DQT claiming more bytes than remain.
    (() => {
      const lying = segment(0xdb, new Uint8Array(65));
      lying[2] = 0xff; // length := 0xff.. > file
      lying[3] = 0xff;
      return concat(SOI, lying, EOI);
    })(),
    // Length field below 2 (cannot contain itself).
    (() => {
      const bad = new Uint8Array([0xff, 0xdb, 0x00, 0x01, 0x00, 0x00]);
      return concat(SOI, bad, EOI);
    })(),
  ];
  for (const input of cases) {
    expect(stripJpegMetadata(input).ok).toBe(false);
  }
});

test('the empty scanless JPEG (SOI+EOI only) parses as a no-op', () => {
  const minimal = concat(SOI, EOI);
  const result = stripJpegMetadata(minimal);
  expect(result.ok).toBe(true);
  if (result.ok) expect(result.bytes).toBe(minimal);
});
