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

/** Signs like the app will: headers X-Device-Id/-Timestamp/-Signature. */
export async function deviceHeaders(
  device: TestDevice,
  method: string,
  path: string,
  body: Uint8Array,
  timestamp = new Date().toISOString().replace(/\.\d{3}Z$/, 'Z'),
): Promise<Record<string, string>> {
  const payload = await signingPayload(method, path, body, timestamp);
  const signature = await crypto.subtle.sign('Ed25519', device.privateKey, payload);
  return {
    'x-device-id': device.deviceId,
    'x-timestamp': timestamp,
    'x-signature': base64Encode(new Uint8Array(signature)),
  };
}

export const APP_AUTH = { authorization: 'Bearer test-app-token' };
export const badJson = (s: string) => new TextEncoder().encode(s);

/** Registers `device` through the real endpoint (idempotent upsert). */
export async function registerDevice(device: TestDevice): Promise<void> {
  const response = await SELF.fetch('https://example.com/v1/register', {
    method: 'POST',
    headers: APP_AUTH,
    body: JSON.stringify({
      deviceId: device.deviceId,
      publicKey: device.publicKeySpkiBase64,
      platform: 'test',
      appVersion: '0.4.0+42',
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
