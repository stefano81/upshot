/// POST /v1/register — the two doors (docs/DATA_SERVICE.md
/// "Enrollment procedure"): bearer gate, SPKI validation, the
/// deviceId-derivation pairing check, code-door redemption (204,
/// idempotent for a live device), sticky deletion.

import { env, SELF } from 'cloudflare:test';
import { expect, test } from 'vitest';
import { base64Encode } from '../src/auth';
import { APP_AUTH, badJson, newTestDevice, OPERATOR_AUTH, registerDevice } from './helpers';

/** Mints one operator code. */
async function mintCode(): Promise<string> {
  const minted = await SELF.fetch('https://example.com/v1/admin/codes', {
    method: 'POST',
    headers: OPERATOR_AUTH,
    body: JSON.stringify({ count: 1 }),
  });
  expect(minted.status).toBe(201);
  const { codes } = (await minted.json()) as { codes: { code: string }[] };
  return codes[0].code;
}

async function register(
  device: { deviceId: string; publicKeySpkiBase64: string },
  enrollmentCode?: string,
): Promise<Response> {
  return SELF.fetch('https://example.com/v1/register', {
    method: 'POST',
    headers: APP_AUTH,
    body: JSON.stringify({
      deviceId: device.deviceId,
      publicKey: device.publicKeySpkiBase64,
      platform: 'android',
      appVersion: '0.4.0+42',
      ...(enrollmentCode === undefined ? {} : { enrollmentCode }),
    }),
  });
}

test('the code door enrolls: 204, devices row, idempotent re-register', async () => {
  const device = await newTestDevice();
  const code = await mintCode();

  const first = await register(device, code);
  expect(first.status).toBe(204);

  // A live device re-registers without a code: identity is the
  // keypair, and a surviving keypair needs no new permission.
  const again = await register(device);
  expect(again.status).toBe(204);

  const count = await env.DB.prepare('SELECT COUNT(*) AS n FROM devices WHERE device_id = ?')
    .bind(device.deviceId)
    .first<any>();
  expect(count.n).toBe(1);
});

test('the request door enqueues: 202 pending, no devices row', async () => {
  const device = await newTestDevice();
  const response = await register(device);
  expect(response.status).toBe(202);
  expect(await response.json()).toEqual({ status: 'pending' });

  const devices = await env.DB.prepare('SELECT COUNT(*) AS n FROM devices WHERE device_id = ?')
    .bind(device.deviceId)
    .first<any>();
  expect(devices.n).toBe(0);

  const enrollment = await env.DB.prepare('SELECT status FROM enrollments WHERE device_id = ?')
    .bind(device.deviceId)
    .first<any>();
  expect(enrollment.status).toBe('pending');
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

test('rejects malformed base64 publicKey with 422, not 500', async () => {
  const response = await SELF.fetch('https://example.com/v1/register', {
    method: 'POST',
    headers: APP_AUTH,
    body: JSON.stringify({
      deviceId: '0123456789abcdef0123456789abcdef',
      publicKey: '!!!not-base64!!!',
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

// #54: the rotation window — app versions baked with the previous
// token generation keep passing the gate. The test environment
// keeps APP_TOKEN_PREVIOUS set (vitest.config.ts), so this pins
// the wired path end to end: the gate passes (the body fails on
// its own merits, 422 — not the gate's 401).
test('the previous token generation still passes during the rotation window', async () => {
  const response = await SELF.fetch('https://example.com/v1/register', {
    method: 'POST',
    headers: { authorization: 'Bearer test-previous-app-token' },
    body: badJson('{}'),
  });
  expect(response.status).toBe(422);
});

test('a dead identity cannot re-enroll, even with a fresh code', async () => {
  const device = await newTestDevice();
  await registerDevice(device);
  // delete-my-data's stamp; re-registering after it must yield a
  // fresh identity, never a revival.
  await env.DB.prepare('UPDATE devices SET deleted_at = ? WHERE device_id = ?')
    .bind(Math.floor(Date.now() / 1000), device.deviceId)
    .run();

  const response = await register(device, await mintCode());
  expect(response.status).toBe(403);
});
