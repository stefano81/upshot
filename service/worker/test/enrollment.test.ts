/// The enrollment procedure's device-facing behavior (#36,
/// docs/DATA_SERVICE.md "Enrollment procedure"): the two register
/// doors, the status polling endpoint, the code lifecycle, and the
/// caps (per-IP attempts, global approvals).

import { env, SELF } from 'cloudflare:test';
import { expect, test } from 'vitest';
import { attemptBucket, codeHash } from '../src/enrollment';
import { utcDay } from '../src/quotas';
import { APP_AUTH, deviceHeaders, newTestDevice, OPERATOR_AUTH, registerDevice } from './helpers';

const now = () => Math.floor(Date.now() / 1000);

test('IP buckets are day-scoped and keyed by the operator secret', async () => {
  const ip = '203.0.113.7';
  const day = new Date('2026-12-26T12:00:00Z');
  const bucket = await attemptBucket(env, ip, day);

  expect(await attemptBucket(env, ip, day)).toBe(bucket);
  expect(await attemptBucket(env, ip, new Date('2026-12-27T12:00:00Z'))).not.toBe(bucket);
  expect(await attemptBucket({ ...env, OPERATOR_TOKEN: 'z'.repeat(32) }, ip, day)).not.toBe(bucket);
});

/** The attempt count [ip]'s bucket holds right now (0 = never
 * spent, or fully refunded). */
async function attemptsSpent(ip: string): Promise<number> {
  const bucket = await attemptBucket(env, ip);
  const row = await env.DB.prepare('SELECT count FROM rate_counters WHERE bucket = ? AND day = ?')
    .bind(bucket, utcDay())
    .first<{ count: number }>();
  return row?.count ?? 0;
}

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
  opts: { code?: string; ip?: string } = {},
): Promise<Response> {
  return SELF.fetch('https://example.com/v1/register', {
    method: 'POST',
    headers: {
      ...APP_AUTH,
      ...(opts.ip === undefined ? {} : { 'cf-connecting-ip': opts.ip }),
    },
    body: JSON.stringify({
      deviceId: device.deviceId,
      publicKey: device.publicKeySpkiBase64,
      platform: 'test',
      appVersion: '0.4.0+42',
      ...(opts.code === undefined ? {} : { enrollmentCode: opts.code }),
    }),
  });
}

async function pollStatus(device: Awaited<ReturnType<typeof newTestDevice>>, timestamp?: string) {
  const headers = await deviceHeaders(
    device,
    'GET',
    '/v1/enrollment/status',
    new Uint8Array(0),
    timestamp,
  );
  return SELF.fetch('https://example.com/v1/enrollment/status', {
    headers: { ...APP_AUTH, ...headers },
  });
}

async function approve(deviceId: string): Promise<Response> {
  return SELF.fetch(`https://example.com/v1/admin/enrollments/${deviceId}/approve`, {
    method: 'POST',
    headers: OPERATOR_AUTH,
  });
}

// ---- the request door + status polling ----

test('status polling: pending → approved, signed with the pending key', async () => {
  const device = await newTestDevice();
  const queued = await register(device);
  expect(queued.status).toBe(202);

  const pending = await pollStatus(device);
  expect(pending.status).toBe(200);
  expect(await pending.json()).toEqual({ status: 'pending', deviceId: device.deviceId });

  expect((await approve(device.deviceId)).status).toBe(204);

  const approved = await pollStatus(device);
  expect(approved.status).toBe(200);
  expect(await approved.json()).toEqual({ status: 'approved', deviceId: device.deviceId });

  // And the devices row exists — the identity can now upload.
  const row = await env.DB.prepare('SELECT device_id FROM devices WHERE device_id = ?')
    .bind(device.deviceId)
    .first();
  expect(row).not.toBeNull();
});

test('status polling reports revoked and deleted device states', async () => {
  const device = await newTestDevice();
  await registerDevice(device); // code path: approved + devices row

  const approved = await pollStatus(device);
  expect(await approved.json()).toEqual({ status: 'approved', deviceId: device.deviceId });

  const revoke = await SELF.fetch(
    `https://example.com/v1/admin/devices/${device.deviceId}/revoke`,
    { method: 'POST', headers: OPERATOR_AUTH },
  );
  expect(revoke.status).toBe(204);
  const revoked = await pollStatus(device);
  expect(await revoked.json()).toEqual({ status: 'revoked', deviceId: device.deviceId });

  // Dead identities may still erase; the stamp then reads deleted.
  const headers = await deviceHeaders(device, 'DELETE', '/v1/data', new Uint8Array());
  const erased = await SELF.fetch('https://example.com/v1/data', {
    method: 'DELETE',
    headers: { ...APP_AUTH, ...headers },
  });
  expect(erased.status).toBe(200);
  const deleted = await pollStatus(device);
  expect(await deleted.json()).toEqual({ status: 'deleted', deviceId: device.deviceId });
});

test('status polling rejects a wrong key and a stale timestamp', async () => {
  const device = await newTestDevice();
  await register(device);

  const other = await newTestDevice(); // a different pending key
  await register(other);

  const headers = await deviceHeaders(device, 'GET', '/v1/enrollment/status', new Uint8Array(0));
  const wrongKey = await SELF.fetch('https://example.com/v1/enrollment/status', {
    headers: { ...APP_AUTH, ...headers, 'x-device-id': other.deviceId }, // another enrollment's id
  });
  expect(wrongKey.status).toBe(401);

  const stale = '2020-01-01T00:00:00Z';
  const expired = await pollStatus(device, stale);
  expect(expired.status).toBe(401);
});

test('status polling: unknown identity 404s; expired pending reports expired', async () => {
  const unknown = await newTestDevice();
  const missing = await pollStatus(unknown);
  expect(missing.status).toBe(404);

  const device = await newTestDevice();
  await register(device);
  await env.DB.prepare('UPDATE enrollments SET expires_at = ? WHERE device_id = ?')
    .bind(now() - 1, device.deviceId)
    .run();

  const response = await pollStatus(device);
  expect(response.status).toBe(200);
  expect(await response.json()).toEqual({ status: 'expired', deviceId: device.deviceId });
});

test('a rejected identity may re-request; a redeemed code approves it', async () => {
  const device = await newTestDevice();
  await register(device);
  const reject = await SELF.fetch(
    `https://example.com/v1/admin/enrollments/${device.deviceId}/reject`,
    {
      method: 'POST',
      headers: OPERATOR_AUTH,
    },
  );
  expect(reject.status).toBe(204);

  // Rejection is not sticky: re-requesting re-arms the row…
  const requeued = await register(device);
  expect(requeued.status).toBe(202);
  const row = await env.DB.prepare('SELECT status FROM enrollments WHERE device_id = ?')
    .bind(device.deviceId)
    .first<any>();
  expect(row.status).toBe('pending');

  // …and a code redeems it straight to approved.
  const redeemed = await register(device, { code: await mintCode() });
  expect(redeemed.status).toBe(204);
});

// ---- the code door ----

test('a redeemed code records who used it and cannot be reused', async () => {
  const device = await newTestDevice();
  const code = await mintCode();

  expect((await register(device, { code })).status).toBe(204);

  const row = await env.DB.prepare(
    'SELECT used_by, used_at FROM enrollment_codes WHERE code_hash = ?',
  )
    .bind(await codeHash(code))
    .first<any>();
  expect(row.used_by).toBe(device.deviceId);
  expect(row.used_at).not.toBeNull();

  const second = await newTestDevice();
  expect((await register(second, { code })).status).toBe(403);
  expect(await countDevices(second.deviceId)).toBe(0);
});

test('unknown, expired, and revoked codes are refused', async () => {
  const unknown = await newTestDevice();
  expect((await register(unknown, { code: 'ZZZZZZZZZZ' })).status).toBe(403);

  const expiredCode = await mintCode();
  await env.DB.prepare('UPDATE enrollment_codes SET expires_at = ? WHERE code_hash = ?')
    .bind(now() - 1, await codeHash(expiredCode))
    .run();
  const expired = await newTestDevice();
  expect((await register(expired, { code: expiredCode })).status).toBe(403);

  const revokedCode = await mintCode();
  const revoke = await SELF.fetch(
    `https://example.com/v1/admin/codes/${await codeHash(revokedCode)}`,
    { method: 'DELETE', headers: OPERATOR_AUTH },
  );
  expect(revoke.status).toBe(204);
  const revoked = await newTestDevice();
  expect((await register(revoked, { code: revokedCode })).status).toBe(403);
});

test('typed codes normalize: case, illegible letters, separators', async () => {
  const device = await newTestDevice();
  const code = await mintCode();
  // A human typing it: lowercase, 'o' for '0', a stray dash.
  const mangled = code
    .toLowerCase()
    .replace(/0/g, 'o')
    .replace(/(.{5})/, '$1-');

  expect((await register(device, { code: mangled })).status).toBe(204);
});

// ---- caps ----

test('per-IP attempts cap at 50/day; the 51st is refused', async () => {
  const ip = '203.0.113.7';
  for (let i = 0; i < 50; i++) {
    const device = await newTestDevice();
    const response = await register(device, { ip });
    expect(response.status).toBe(202);
  }
  const fiftyFirst = await newTestDevice();
  const response = await register(fiftyFirst, { ip });
  expect(response.status).toBe(429);
  expect(response.headers.get('retry-after')).not.toBeNull();
  // The refused attempt wrote nothing.
  expect(await countDevices(fiftyFirst.deviceId)).toBe(0);
});

// 2026-12-19 security review, W2 — the club enrollment evening:
// valid-code redemptions are refunded (an authorization is not a
// flood), so a shared-IP event never locks out. More than the cap
// (50) to pin the refund itself, not just the headroom: without
// the refund the 51st of these would be refused.
test('valid-code enrollments never spend the shared IP bucket (the club evening)', async () => {
  const ip = '203.0.113.7';
  for (let i = 0; i < 55; i++) {
    const device = await newTestDevice();
    const response = await register(device, { code: await mintCode(), ip });
    expect(response.status).toBe(204);
  }
  // Every consume was refunded: the bucket is where it started.
  expect(await attemptsSpent(ip)).toBe(0);
});

test('wrong codes still spend the bucket — the brute-force bound', async () => {
  const ip = '203.0.113.7';
  const device = await newTestDevice();
  for (let i = 0; i < 50; i++) {
    const response = await register(device, { code: '0000000000', ip });
    expect(response.status).toBe(403); // invalid_enrollment_code
  }
  // The 51st is refused at the gate, before its (valid) code is
  // even looked at — the bucket gates before validation.
  const response = await register(device, { code: await mintCode(), ip });
  expect(response.status).toBe(429);
});

test('only the code door is exempt: an idempotent re-registration still spends the bucket', async () => {
  const ip = '203.0.113.7';
  const device = await newTestDevice();
  await register(device, { code: await mintCode(), ip });
  expect(await attemptsSpent(ip)).toBe(0); // the code door's refund

  const again = await register(device, { ip });
  expect(again.status).toBe(204);
  expect(await attemptsSpent(ip)).toBe(1); // the 204 path counts
});

test('the approvals cap refuses the code door without burning the code', async () => {
  await env.DB.prepare(`INSERT INTO rate_counters (bucket, day, count) VALUES ('approvals', ?, ?)`)
    .bind(utcDay(), 100)
    .run();

  const device = await newTestDevice();
  const code = await mintCode();
  const response = await register(device, { code });
  expect(response.status).toBe(429);

  const row = await env.DB.prepare('SELECT used_at FROM enrollment_codes WHERE code_hash = ?')
    .bind(await codeHash(code))
    .first<any>();
  expect(row.used_at).toBeNull();
  expect(await countDevices(device.deviceId)).toBe(0);
});

// ---- helpers ----

async function countDevices(deviceId: string): Promise<number> {
  const row = await env.DB.prepare('SELECT COUNT(*) AS n FROM devices WHERE device_id = ?')
    .bind(deviceId)
    .first<any>();
  return row.n;
}
