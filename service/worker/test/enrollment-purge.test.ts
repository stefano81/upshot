/// Pending-enrollment bounds and reaping (#119 SEC-119-10): the
/// request door has a global ceiling, and the operator can purge
/// expired/old rows and rate counters.

import { env, SELF } from 'cloudflare:test';
import { expect, test } from 'vitest';
import { APP_AUTH, newTestDevice, OPERATOR_AUTH } from './helpers';

async function register(device: {
  deviceId: string;
  publicKeySpkiBase64: string;
}): Promise<Response> {
  return SELF.fetch('https://example.com/v1/register', {
    method: 'POST',
    headers: APP_AUTH,
    body: JSON.stringify({
      deviceId: device.deviceId,
      publicKey: device.publicKeySpkiBase64,
      platform: 'test',
      appVersion: '0.4.0+42',
    }),
  });
}

async function fillPending(count: number): Promise<void> {
  await env.DB.prepare(
    `INSERT INTO enrollments (public_key, device_id, status, created_at, expires_at)
     WITH RECURSIVE seq(n) AS (SELECT 1 UNION ALL SELECT n + 1 FROM seq WHERE n < ?)
     SELECT printf('pk-%d', n), printf('%032x', n), 'pending', 0, 9999999999 FROM seq`,
  )
    .bind(count)
    .run();
}

test('the request door refuses new pending rows at the global ceiling', async () => {
  const existing = await newTestDevice();
  expect((await register(existing)).status).toBe(202);

  await fillPending(499); // 500 pending rows including `existing`

  // An existing pending row is an update, not a new row.
  expect((await register(existing)).status).toBe(202);

  const newcomer = await newTestDevice();
  const response = await register(newcomer);
  expect(response.status).toBe(429);
  const body = (await response.json()) as { error: { code: string } };
  expect(body.error.code).toBe('enrollment_cap_reached');
  expect(response.headers.get('retry-after')).toBe('3600');
});

test('operator purge deletes expired pending, old decided rows, and old rate counters', async () => {
  const now = Math.floor(Date.now() / 1000);
  const day = 86400;
  await env.DB.prepare(
    `INSERT INTO enrollments (public_key, device_id, status, created_at, expires_at, decided_at)
     VALUES
       ('pk-expired', 'expired-device', 'pending', 0, ?, NULL),
       ('pk-old-rejected', 'old-rejected', 'rejected', 0, 0, ?),
       ('pk-recent-rejected', 'recent-rejected', 'rejected', 0, 0, ?),
       ('pk-old-approved', 'old-approved', 'approved', 0, 0, ?)`,
  )
    .bind(now - 1, now - 31 * day, now - day, now - 365 * day)
    .run();
  await env.DB.prepare(
    `INSERT INTO rate_counters (bucket, day, count) VALUES
       ('ip:old', '2000-01-01', 1),
       ('ip:today', ?, 1)`,
  )
    .bind(new Date().toISOString().slice(0, 10))
    .run();

  const response = await SELF.fetch('https://example.com/v1/admin/enrollments/purge', {
    method: 'POST',
    headers: OPERATOR_AUTH,
  });
  expect(response.status).toBe(200);
  expect(await response.json()).toEqual({ expiredPending: 1, decided: 1, rateCounters: 1 });

  const remaining = await env.DB.prepare(
    'SELECT device_id FROM enrollments ORDER BY device_id',
  ).all();
  expect((remaining.results as { device_id: string }[]).map((row) => row.device_id)).toEqual([
    'old-approved',
    'recent-rejected',
  ]);
  const counters = await env.DB.prepare('SELECT bucket FROM rate_counters').all();
  expect((counters.results as { bucket: string }[]).map((row) => row.bucket)).toEqual(['ip:today']);

  const audit = await env.DB.prepare(
    "SELECT actor, action, detail FROM admin_audit WHERE action = 'enrollments.purge'",
  ).first<{ actor: string; action: string; detail: string }>();
  expect(audit?.actor).toBe('operator');
  expect(JSON.parse(audit?.detail ?? '{}')).toEqual({
    expiredPending: 1,
    decided: 1,
    rateCounters: 1,
  });
});
