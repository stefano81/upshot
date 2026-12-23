/// Test doubles for a registered device — and executable
/// documentation of the signature contract (src/auth.ts): the M2
/// Dart upload code must produce exactly these bytes.

import { SELF } from 'cloudflare:test';
import { expect } from 'vitest';
import { base64Encode, toHex } from '../src/auth';

export interface TestDevice {
  deviceId: string;
  publicKeySpkiBase64: string;
  privateKey: CryptoKey;
}

export async function newTestDevice(): Promise<TestDevice> {
  const pair = (await crypto.subtle.generateKey({ name: 'Ed25519' }, false, [
    'sign',
    'verify',
  ])) as CryptoKeyPair;
  const spki = new Uint8Array(
    (await crypto.subtle.exportKey('spki', pair.publicKey)) as ArrayBuffer,
  );
  const digest = new Uint8Array(await crypto.subtle.digest('SHA-256', spki));
  return {
    deviceId: toHex(digest).slice(0, 32),
    publicKeySpkiBase64: base64Encode(spki),
    privateKey: pair.privateKey,
  };
}

/** The signed payload: `METHOD\npath\nhex(sha256(body))\ntimestamp`. */
async function signingPayload(
  method: string,
  path: string,
  body: Uint8Array,
  timestamp: string,
): Promise<Uint8Array> {
  const digest = new Uint8Array(await crypto.subtle.digest('SHA-256', body));
  return new TextEncoder().encode(`${method}\n${path}\n${toHex(digest)}\n${timestamp}`);
}

/** Signs like the app will: headers X-Device-Id/-Timestamp/-Signature,
 * plus X-Admin-Secret when the promoted device carries its promotion
 * secret (the second factor — absent for legacy secretless rows). */
export async function deviceHeaders(
  device: TestDevice,
  method: string,
  path: string,
  body: Uint8Array,
  timestamp = new Date().toISOString().replace(/\.\d{3}Z$/, 'Z'),
  adminSecret?: string,
): Promise<Record<string, string>> {
  const payload = await signingPayload(method, path, body, timestamp);
  const signature = await crypto.subtle.sign('Ed25519', device.privateKey, payload);
  return {
    'x-device-id': device.deviceId,
    'x-timestamp': timestamp,
    'x-signature': base64Encode(new Uint8Array(signature)),
    ...(adminSecret === undefined ? {} : { 'x-admin-secret': adminSecret }),
  };
}

export const APP_AUTH = { authorization: 'Bearer test-app-token' };
export const OPERATOR_AUTH = {
  authorization: 'Bearer test-operator-token-0123456789abcdef0123456789abcdef',
};
export const badJson = (s: string) => new TextEncoder().encode(s);

/// ---- structural JPEG builders (src/jpeg.ts tests + image fixtures) ----

export const SOI = new Uint8Array([0xff, 0xd8]);
export const EOI = new Uint8Array([0xff, 0xd9]);

export function concat(...parts: Uint8Array[]): Uint8Array {
  let total = 0;
  for (const p of parts) total += p.length;
  const out = new Uint8Array(total);
  let at = 0;
  for (const p of parts) {
    out.set(p, at);
    at += p.length;
  }
  return out;
}

/** A length-bearing segment: `FF <marker> <len> <payload>`. */
export function segment(marker: number, payload: Uint8Array): Uint8Array {
  const out = new Uint8Array(payload.length + 4);
  out[0] = 0xff;
  out[1] = marker;
  const len = payload.length + 2;
  out[2] = len >> 8;
  out[3] = len & 0xff;
  out.set(payload, 4);
  return out;
}

/** Does `bytes` contain the marker `FF <marker>`? (Fixture-scale check.) */
export function containsMarker(bytes: Uint8Array, marker: number): boolean {
  for (let i = 0; i + 1 < bytes.length; i++) {
    if (bytes[i] === 0xff && bytes[i + 1] === marker) return true;
  }
  return false;
}

/**
 * A structurally valid JPEG shaped like an app artifact: JFIF
 * APP0, quantization, frame, Huffman, one scan with a stuffed
 * byte in the entropy data. No APP1/COM — the sanitizer's no-op
 * case, matching what a re-encode emits.
 */
export function cleanJpeg(): Uint8Array {
  return concat(
    SOI,
    segment(0xe0, new TextEncoder().encode('JFIF\0')),
    segment(0xdb, new Uint8Array(65)),
    segment(0xc0, new Uint8Array(15)),
    segment(0xc4, new Uint8Array(27)),
    segment(0xda, new Uint8Array(6)),
    new Uint8Array([0x12, 0x34, 0xff, 0x00, 0x56]),
    EOI,
  );
}

/** The same JPEG with EXIF (APP1) and a comment (COM) after SOI. */
export function exifJpeg(): Uint8Array {
  const clean = cleanJpeg();
  const extras = concat(
    segment(0xe1, concat(new TextEncoder().encode('Exif\0\0'), new Uint8Array(40))),
    segment(0xfe, new TextEncoder().encode('shot at the club hall')),
  );
  return concat(clean.subarray(0, 2), extras, clean.subarray(2));
}

/** Registers `device` through the real endpoints: an operator-minted
 * code, then the code door — the synchronous path a real enrollment
 * takes. */
export async function registerDevice(device: TestDevice): Promise<void> {
  const minted = await SELF.fetch('https://example.com/v1/admin/codes', {
    method: 'POST',
    headers: OPERATOR_AUTH,
    body: JSON.stringify({ count: 1 }),
  });
  expect(minted.status).toBe(201);
  const { codes } = (await minted.json()) as { codes: { code: string }[] };

  const response = await SELF.fetch('https://example.com/v1/register', {
    method: 'POST',
    headers: APP_AUTH,
    body: JSON.stringify({
      deviceId: device.deviceId,
      publicKey: device.publicKeySpkiBase64,
      platform: 'test',
      appVersion: '0.4.0+42',
      enrollmentCode: codes[0].code,
    }),
  });
  expect(response.status).toBe(204);
}

/** A fresh device + a validly-signed record POST. */
export async function postRun(record: unknown, device: TestDevice, timestamp?: string) {
  const body = badJson(JSON.stringify(record));
  const headers = await deviceHeaders(device, 'POST', '/v1/runs', body, timestamp);
  return SELF.fetch('https://example.com/v1/runs', {
    method: 'POST',
    headers: { ...APP_AUTH, ...headers, 'content-type': 'application/json' },
    body,
  });
}
