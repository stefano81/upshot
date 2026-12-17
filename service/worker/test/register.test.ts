/// POST /v1/register — bearer gate, SPKI validation, the
/// deviceId-derivation pairing check, idempotent upsert.

import { env, SELF } from 'cloudflare:test';
import { expect, test } from 'vitest';
import { base64Encode } from '../src/auth';
import { APP_AUTH, badJson, newTestDevice } from './helpers';

test('registers a device, idempotently', async () => {
  const device = await newTestDevice();
  const body = JSON.stringify({
    deviceId: device.deviceId,
    publicKey: device.publicKeySpkiBase64,
    platform: 'android',
    appVersion: '0.4.0+42',
  });

  const first = await SELF.fetch('https://example.com/v1/register', {
    method: 'POST',
    headers: APP_AUTH,
    body,
  });
  expect(first.status).toBe(204);

  const row = await env.DB.prepare('SELECT * FROM devices WHERE device_id = ?')
    .bind(device.deviceId)
    .first<any>();
  expect(row.public_key).toBe(device.publicKeySpkiBase64);
  expect(row.platform).toBe('android');
  expect(row.revoked).toBe(0);

  // Same registration again: still 204, still one row.
  const second = await SELF.fetch('https://example.com/v1/register', {
    method: 'POST',
    headers: APP_AUTH,
    body,
  });
  expect(second.status).toBe(204);
  const count = await env.DB.prepare('SELECT COUNT(*) AS n FROM devices WHERE device_id = ?')
    .bind(device.deviceId)
    .first<any>();
  expect(count.n).toBe(1);
});

test('rejects a mismatched deviceId/publicKey pairing', async () => {
  const device = await newTestDevice();
  const response = await SELF.fetch('https://example.com/v1/register', {
    method: 'POST',
    headers: APP_AUTH,
    body: JSON.stringify({
      deviceId: '0123456789abcdef0123456789abcdef',
      publicKey: device.publicKeySpkiBase64,
    }),
  });
  expect(response.status).toBe(422);
});

test('rejects a public key that is not an Ed25519 SPKI', async () => {
  const junk = new Uint8Array(44).fill(0x41); // 'A' * 44 — right size, wrong bytes
  const response = await SELF.fetch('https://example.com/v1/register', {
    method: 'POST',
    headers: APP_AUTH,
    body: JSON.stringify({
      deviceId: '0123456789abcdef0123456789abcdef',
      publicKey: base64Encode(junk),
    }),
  });
  expect(response.status).toBe(422);
});

test('requires the app bearer token', async () => {
  const response = await SELF.fetch('https://example.com/v1/register', {
    method: 'POST',
    headers: { authorization: 'Bearer wrong-token' },
    body: badJson('{}'),
  });
  expect(response.status).toBe(401);
});
