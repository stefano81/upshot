/// The admin surface (#36, docs/DATA_SERVICE.md "Enrollment
/// procedure" → "Admins"): three credentials (operator token, token
/// admins, promoted devices), enrollment-code lifecycle,
/// pending-enrollment decisions, admin management, and the global
/// approvals cap.

import { env, SELF } from 'cloudflare:test';
import { expect, test } from 'vitest';
import { codeHash } from '../src/enrollment';
import { utcDay } from '../src/quotas';
import { APP_AUTH, deviceHeaders, newTestDevice, OPERATOR_AUTH, registerDevice } from './helpers';

const now = () => Math.floor(Date.now() / 1000);
const PENDING_TTL = 14 * 24 * 3600;

async function createCodes(count = 1, ttlSeconds?: number) {
  const response = await SELF.fetch('https://example.com/v1/admin/codes', {
    method: 'POST',
    headers: OPERATOR_AUTH,
    body: JSON.stringify({ count, ...(ttlSeconds === undefined ? {} : { ttlSeconds }) }),
  });
  expect(response.status).toBe(201);
  return (await response.json()) as { codes: { code: string; expiresAt: number }[] };
}

async function seedPending(device: {
  deviceId: string;
  publicKeySpkiBase64: string;
  platform?: string;
}) {
  await env.DB.prepare(
    `INSERT INTO enrollments (public_key, device_id, status, platform, created_at, expires_at)
     VALUES (?, ?, 'pending', ?, ?, ?)
     ON CONFLICT (public_key) DO UPDATE SET status = 'pending', decided_at = NULL`,
  )
    .bind(
      device.publicKeySpkiBase64,
      device.deviceId,
      device.platform ?? 'test',
      now(),
      now() + PENDING_TTL,
    )
    .run();
}

async function decide(deviceId: string, action: 'approve' | 'reject') {
  return SELF.fetch(`https://example.com/v1/admin/enrollments/${deviceId}/${action}`, {
    method: 'POST',
    headers: OPERATOR_AUTH,
  });
}

/** Promotes via the API and returns the minted promotion secret —
 * the device's second factor, shown exactly once like a token. */
async function promoteDevice(deviceId: string): Promise<{ adminId: string; secret: string }> {
  const promoted = await SELF.fetch('https://example.com/v1/admin/admins', {
    method: 'POST',
    headers: OPERATOR_AUTH,
    body: JSON.stringify({ kind: 'device', deviceId }),
  });
  expect(promoted.status).toBe(201);
  return (await promoted.json()) as { adminId: string; secret: string };
}

test('operator token generates codes; a code is visible exactly once', async () => {
  const { codes } = await createCodes(2);
  expect(codes).toHaveLength(2);
  for (const { code } of codes) {
    expect(code).toMatch(/^[0-9A-HJKMNP-TV-Z]{10}$/); // Crockford base32
  }

  const list = await SELF.fetch('https://example.com/v1/admin/codes', { headers: OPERATOR_AUTH });
  expect(list.status).toBe(200);
  const body = (await list.json()) as { codes: { code?: string; code_hash: string }[] };
  expect(body.codes).toHaveLength(2);
  for (const row of body.codes) {
    expect(row.code).toBeUndefined(); // never the code itself
    expect(row.code_hash).toMatch(/^[0-9a-f]{64}$/);
  }
});

test('code generation honors the requested TTL', async () => {
  const { codes } = await createCodes(1, 3600);
  expect(codes[0].expiresAt).toBeGreaterThan(now() + 3500);
  expect(codes[0].expiresAt).toBeLessThanOrEqual(now() + 3600);
});

test('admin endpoints reject missing, app-token, and wrong credentials', async () => {
  const noAuth = await SELF.fetch('https://example.com/v1/admin/codes');
  expect(noAuth.status).toBe(401);

  // The app bearer token is not an admin credential.
  const appAuth = await SELF.fetch('https://example.com/v1/admin/codes', {
    headers: { authorization: 'Bearer test-app-token' },
  });
  expect(appAuth.status).toBe(401);

  const wrong = await SELF.fetch('https://example.com/v1/admin/codes', {
    headers: { authorization: 'Bearer not-an-admin' },
  });
  expect(wrong.status).toBe(401);
});

test('wrong method on an admin endpoint is 405', async () => {
  const response = await SELF.fetch('https://example.com/v1/admin/codes', {
    method: 'PUT',
    headers: OPERATOR_AUTH,
    body: '{}',
  });
  expect(response.status).toBe(405);
});

test('token admin: issued once (hash at rest), revoked kills it', async () => {
  const created = await SELF.fetch('https://example.com/v1/admin/admins', {
    method: 'POST',
    headers: OPERATOR_AUTH,
    body: JSON.stringify({ kind: 'token' }),
  });
  expect(created.status).toBe(201);
  const { adminId, token } = (await created.json()) as { adminId: string; token: string };
  expect(adminId).toMatch(/^[0-9a-f-]{36}$/);

  const works = await SELF.fetch('https://example.com/v1/admin/codes', {
    method: 'POST',
    headers: { authorization: `Bearer ${token}` },
    body: JSON.stringify({ count: 1 }),
  });
  expect(works.status).toBe(201);

  const row = await env.DB.prepare('SELECT token_hash FROM admins WHERE admin_id = ?')
    .bind(adminId)
    .first<any>();
  expect(row.token_hash).toMatch(/^[0-9a-f]{64}$/);

  const revoked = await SELF.fetch(`https://example.com/v1/admin/admins/${adminId}`, {
    method: 'DELETE',
    headers: OPERATOR_AUTH,
  });
  expect(revoked.status).toBe(204);

  const fails = await SELF.fetch('https://example.com/v1/admin/codes', {
    method: 'POST',
    headers: { authorization: `Bearer ${token}` },
    body: JSON.stringify({ count: 1 }),
  });
  expect(fails.status).toBe(401);
});

test('token admins cannot mint, list, or revoke admin credentials', async () => {
  const created = await SELF.fetch('https://example.com/v1/admin/admins', {
    method: 'POST',
    headers: OPERATOR_AUTH,
    body: JSON.stringify({ kind: 'token' }),
  });
  expect(created.status).toBe(201);
  const { adminId, token } = (await created.json()) as { adminId: string; token: string };
  const headers = { authorization: `Bearer ${token}` };

  const list = await SELF.fetch('https://example.com/v1/admin/admins', { headers });
  expect(list.status).toBe(403);

  const mint = await SELF.fetch('https://example.com/v1/admin/admins', {
    method: 'POST',
    headers,
    body: JSON.stringify({ kind: 'token' }),
  });
  expect(mint.status).toBe(403);

  const revoke = await SELF.fetch(`https://example.com/v1/admin/admins/${adminId}`, {
    method: 'DELETE',
    headers,
  });
  expect(revoke.status).toBe(403);
});

test('promoted device admins cannot mint admin credentials', async () => {
  const device = await newTestDevice();
  await registerDevice(device);
  const { secret } = await promoteDevice(device.deviceId);
  const body = JSON.stringify({ kind: 'token' });
  const headers = await deviceHeaders(
    device,
    'POST',
    '/v1/admin/admins',
    new TextEncoder().encode(body),
    undefined,
    secret,
  );

  const response = await SELF.fetch('https://example.com/v1/admin/admins', {
    method: 'POST',
    headers: { ...headers, 'content-type': 'application/json' },
    body,
  });
  expect(response.status).toBe(403);
});

test('admin credentials carry created_by and revoked_by attribution', async () => {
  const created = await SELF.fetch('https://example.com/v1/admin/admins', {
    method: 'POST',
    headers: OPERATOR_AUTH,
    body: JSON.stringify({ kind: 'token' }),
  });
  expect(created.status).toBe(201);
  const { adminId } = (await created.json()) as { adminId: string };

  const live = await env.DB.prepare('SELECT created_by, revoked_by FROM admins WHERE admin_id = ?')
    .bind(adminId)
    .first<{ created_by: string; revoked_by: string | null }>();
  expect(live).toMatchObject({ created_by: 'operator', revoked_by: null });

  const revoked = await SELF.fetch(`https://example.com/v1/admin/admins/${adminId}`, {
    method: 'DELETE',
    headers: OPERATOR_AUTH,
  });
  expect(revoked.status).toBe(204);
  const dead = await env.DB.prepare('SELECT created_by, revoked_by FROM admins WHERE admin_id = ?')
    .bind(adminId)
    .first<{ created_by: string; revoked_by: string }>();
  expect(dead).toMatchObject({ created_by: 'operator', revoked_by: 'operator' });
});

test('promoted device admin signs with its own key; revoking the device kills the rights', async () => {
  const device = await newTestDevice();
  await registerDevice(device);
  const { secret } = await promoteDevice(device.deviceId);

  const headers = await deviceHeaders(
    device,
    'GET',
    '/v1/admin/codes',
    new Uint8Array(0),
    undefined,
    secret,
  );
  const works = await SELF.fetch('https://example.com/v1/admin/codes', { headers });
  expect(works.status).toBe(200);

  // A tampered signature fails closed — the secret is present and
  // correct; only the signature is broken.
  const badSig = await SELF.fetch('https://example.com/v1/admin/codes', {
    headers: { ...headers, 'x-signature': 'AAAA' },
  });
  expect(badSig.status).toBe(401);

  // Revoking the device kills its admin rights through the one
  // existing mechanism — no separate admin revocation needed.
  await env.DB.prepare('UPDATE devices SET revoked = 1 WHERE device_id = ?')
    .bind(device.deviceId)
    .run();
  const after = await SELF.fetch('https://example.com/v1/admin/codes', {
    headers: await deviceHeaders(
      device,
      'GET',
      '/v1/admin/codes',
      new Uint8Array(0),
      undefined,
      secret,
    ),
  });
  expect(after.status).toBe(401);
});

test("the promotion secret is the device door's second factor", async () => {
  const device = await newTestDevice();
  await registerDevice(device);
  const { adminId, secret } = await promoteDevice(device.deviceId);

  // Hashed at rest, never the secret itself.
  const row = await env.DB.prepare('SELECT secret_hash FROM admins WHERE admin_id = ?')
    .bind(adminId)
    .first<any>();
  expect(row.secret_hash).toMatch(/^[0-9a-f]{64}$/);
  expect(row.secret_hash).not.toContain(secret);

  // The signature alone no longer opens a secreted row…
  const noSecret = await deviceHeaders(device, 'GET', '/v1/admin/codes', new Uint8Array(0));
  const refused = await SELF.fetch('https://example.com/v1/admin/codes', {
    headers: noSecret,
  });
  expect(refused.status).toBe(401);

  // …nor does a wrong secret…
  const wrongSecret = await deviceHeaders(
    device,
    'GET',
    '/v1/admin/codes',
    new Uint8Array(0),
    undefined,
    'not-the-secret',
  );
  const mismatch = await SELF.fetch('https://example.com/v1/admin/codes', {
    headers: wrongSecret,
  });
  expect(mismatch.status).toBe(401);

  // …but the pair does.
  const both = await deviceHeaders(
    device,
    'GET',
    '/v1/admin/codes',
    new Uint8Array(0),
    undefined,
    secret,
  );
  const works = await SELF.fetch('https://example.com/v1/admin/codes', { headers: both });
  expect(works.status).toBe(200);
});

test('a secretless legacy row stays signature-only until upgraded', async () => {
  const device = await newTestDevice();
  await registerDevice(device);
  await promoteDevice(device.deviceId);
  // The pre-2026-12-21 shape: a device row promoted before the
  // secret existed.
  await env.DB.prepare('UPDATE admins SET secret_hash = NULL WHERE device_id = ?')
    .bind(device.deviceId)
    .run();

  const headers = await deviceHeaders(device, 'GET', '/v1/admin/codes', new Uint8Array(0));
  const works = await SELF.fetch('https://example.com/v1/admin/codes', { headers });
  expect(works.status).toBe(200);

  // The upgrade: re-promoting mints one, and the signature alone
  // stops working — the row is now two-factor.
  const upgraded = await SELF.fetch('https://example.com/v1/admin/admins', {
    method: 'POST',
    headers: OPERATOR_AUTH,
    body: JSON.stringify({ kind: 'device', deviceId: device.deviceId }),
  });
  expect(upgraded.status).toBe(200);
  const { secret } = (await upgraded.json()) as { adminId: string; secret: string };
  const stillSignatureOnly = await SELF.fetch('https://example.com/v1/admin/codes', {
    headers,
  });
  expect(stillSignatureOnly.status).toBe(401);
  const withSecret = await SELF.fetch('https://example.com/v1/admin/codes', {
    headers: await deviceHeaders(
      device,
      'GET',
      '/v1/admin/codes',
      new Uint8Array(0),
      undefined,
      secret,
    ),
  });
  expect(withSecret.status).toBe(200);
});

test('re-promoting a secreted device is refused — rotation is revoke + re-promote', async () => {
  const device = await newTestDevice();
  await registerDevice(device);
  await promoteDevice(device.deviceId);

  const again = await SELF.fetch('https://example.com/v1/admin/admins', {
    method: 'POST',
    headers: OPERATOR_AUTH,
    body: JSON.stringify({ kind: 'device', deviceId: device.deviceId }),
  });
  expect(again.status).toBe(409);
  const body = (await again.json()) as { error: { code: string } };
  expect(body.error.code).toBe('admin_already_promoted');
});

// The actor echo (#49): the app's verified-admin gate polls `me`
// to decide whether its settings entry renders. These pin the
// response shape exactly — toEqual, not property checks, so an
// extra field leaking in fails the test.

test('me echoes the operator token', async () => {
  const response = await SELF.fetch('https://example.com/v1/admin/me', {
    headers: OPERATOR_AUTH,
  });
  expect(response.status).toBe(200);
  expect(await response.json()).toEqual({ kind: 'operator', pendingEnrollments: 0 });
});

test('me counts pending enrollments — the thin app badge', async () => {
  // Two codeless requests sit pending: register without a code
  // (the request door), unlike registerDevice's code door.
  const deviceA = await newTestDevice();
  const deviceB = await newTestDevice();
  for (const device of [deviceA, deviceB]) {
    const queued = await SELF.fetch('https://example.com/v1/register', {
      method: 'POST',
      headers: APP_AUTH,
      body: JSON.stringify({
        deviceId: device.deviceId,
        publicKey: device.publicKeySpkiBase64,
        platform: 'test',
      }),
    });
    expect(queued.status).toBe(202);
  }

  const response = await SELF.fetch('https://example.com/v1/admin/me', {
    headers: OPERATOR_AUTH,
  });
  expect(response.status).toBe(200);
  expect(await response.json()).toMatchObject({
    kind: 'operator',
    pendingEnrollments: 2,
  });

  // Approving one drops the count; storage isolation makes the
  // other suites' rows invisible, so the baseline is these two.
  const approved = await SELF.fetch(
    `https://example.com/v1/admin/enrollments/${deviceA.deviceId}/approve`,
    { method: 'POST', headers: OPERATOR_AUTH },
  );
  expect(approved.status).toBe(204);
  const after = await SELF.fetch('https://example.com/v1/admin/me', {
    headers: OPERATOR_AUTH,
  });
  expect(await after.json()).toMatchObject({
    kind: 'operator',
    pendingEnrollments: 1,
  });
});

test('me echoes a token admin', async () => {
  const created = await SELF.fetch('https://example.com/v1/admin/admins', {
    method: 'POST',
    headers: OPERATOR_AUTH,
    body: JSON.stringify({ kind: 'token' }),
  });
  expect(created.status).toBe(201);
  const { adminId, token } = (await created.json()) as {
    adminId: string;
    token: string;
  };

  const response = await SELF.fetch('https://example.com/v1/admin/me', {
    headers: { authorization: `Bearer ${token}` },
  });
  expect(response.status).toBe(200);
  expect(await response.json()).toEqual({ kind: 'admin', adminId, pendingEnrollments: 0 });
});

test('me echoes a promoted device with its deviceId', async () => {
  const device = await newTestDevice();
  await registerDevice(device);
  const { adminId, secret } = await promoteDevice(device.deviceId);

  const response = await SELF.fetch('https://example.com/v1/admin/me', {
    headers: await deviceHeaders(
      device,
      'GET',
      '/v1/admin/me',
      new Uint8Array(0),
      undefined,
      secret,
    ),
  });
  expect(response.status).toBe(200);
  expect(await response.json()).toEqual({
    kind: 'admin',
    adminId,
    deviceId: device.deviceId,
    pendingEnrollments: 0,
  });
});

test('me refuses every non-admin credential', async () => {
  // A live promoted device and a live token admin, then each way of
  // dying — the gate must hide on all of them, not just "no auth".
  const device = await newTestDevice();
  await registerDevice(device);
  const { adminId, secret } = await promoteDevice(device.deviceId);

  const stranger = await newTestDevice();
  const strangerHeaders = await deviceHeaders(stranger, 'GET', '/v1/admin/me', new Uint8Array(0));
  // The live device's headers carry its secret, so every 401 below
  // is attributable to its named cause, not a missing second factor.
  const liveHeaders = await deviceHeaders(
    device,
    'GET',
    '/v1/admin/me',
    new Uint8Array(0),
    undefined,
    secret,
  );

  const cases: [string, RequestInit][] = [
    ['no auth', {}],
    ['wrong bearer', { headers: { authorization: 'Bearer not-an-admin' } }],
    ['app bearer', { headers: APP_AUTH }],
    ['unregistered device signature', { headers: strangerHeaders }],
  ];
  for (const [name, init] of cases) {
    const response = await SELF.fetch('https://example.com/v1/admin/me', init);
    expect(response.status, name).toBe(401);
  }

  // The device dies first (revoked) — its admins row survives, but
  // requireAdmin checks the device's own liveness.
  await env.DB.prepare('UPDATE devices SET revoked = 1 WHERE device_id = ?')
    .bind(device.deviceId)
    .run();
  const revokedDevice = await SELF.fetch('https://example.com/v1/admin/me', {
    headers: liveHeaders,
  });
  expect(revokedDevice.status).toBe(401);

  // Sticky deletion: same shape, deleted_at instead of revoked.
  await env.DB.prepare('UPDATE devices SET revoked = 0, deleted_at = ? WHERE device_id = ?')
    .bind(now(), device.deviceId)
    .run();
  const deletedDevice = await SELF.fetch('https://example.com/v1/admin/me', {
    headers: liveHeaders,
  });
  expect(deletedDevice.status).toBe(401);

  // The admins row itself dies — the token-admin path, through the
  // real revocation endpoint.
  const tokenAdmin = await SELF.fetch('https://example.com/v1/admin/admins', {
    method: 'POST',
    headers: OPERATOR_AUTH,
    body: JSON.stringify({ kind: 'token' }),
  });
  expect(tokenAdmin.status).toBe(201);
  const tokenBody = (await tokenAdmin.json()) as { adminId: string; token: string };
  const revoked = await SELF.fetch(`https://example.com/v1/admin/admins/${tokenBody.adminId}`, {
    method: 'DELETE',
    headers: OPERATOR_AUTH,
  });
  expect(revoked.status).toBe(204);
  const revokedTokenAdmin = await SELF.fetch('https://example.com/v1/admin/me', {
    headers: { authorization: `Bearer ${tokenBody.token}` },
  });
  expect(revokedTokenAdmin.status).toBe(401);

  // Sanity: the promoted device's admin row revoked (not the
  // device) also refuses — the credential is the pair.
  await env.DB.prepare('UPDATE admins SET revoked_at = ? WHERE admin_id = ?')
    .bind(now(), adminId)
    .run();
  const revokedAdminRow = await SELF.fetch('https://example.com/v1/admin/me', {
    headers: await deviceHeaders(
      device,
      'GET',
      '/v1/admin/me',
      new Uint8Array(0),
      undefined,
      secret,
    ),
  });
  expect(revokedAdminRow.status).toBe(401);
});

test('me is GET-only', async () => {
  const response = await SELF.fetch('https://example.com/v1/admin/me', {
    method: 'POST',
    headers: OPERATOR_AUTH,
    body: '{}',
  });
  expect(response.status).toBe(405);
});

test('promoting an unknown device is refused', async () => {
  const response = await SELF.fetch('https://example.com/v1/admin/admins', {
    method: 'POST',
    headers: OPERATOR_AUTH,
    body: JSON.stringify({ kind: 'device', deviceId: '0123456789abcdef0123456789abcdef' }),
  });
  expect(response.status).toBe(422);
});

test('approve: pending → approved, devices row created', async () => {
  const device = await newTestDevice();
  await seedPending(device);

  const approve = await decide(device.deviceId, 'approve');
  expect(approve.status).toBe(204);

  const deviceRow = await env.DB.prepare('SELECT * FROM devices WHERE device_id = ?')
    .bind(device.deviceId)
    .first<any>();
  expect(deviceRow.public_key).toBe(device.publicKeySpkiBase64);
  expect(deviceRow.platform).toBe('test');

  const enrollment = await env.DB.prepare(
    'SELECT status, decided_at FROM enrollments WHERE device_id = ?',
  )
    .bind(device.deviceId)
    .first<any>();
  expect(enrollment.status).toBe('approved');
  expect(enrollment.decided_at).not.toBeNull();

  // Re-approve: already decided, not pending → 409.
  const again = await decide(device.deviceId, 'approve');
  expect(again.status).toBe(409);
});

test('reject: pending → rejected, no devices row, idempotent', async () => {
  const device = await newTestDevice();
  await seedPending(device);

  const reject = await decide(device.deviceId, 'reject');
  expect(reject.status).toBe(204);

  const enrollment = await env.DB.prepare('SELECT status FROM enrollments WHERE device_id = ?')
    .bind(device.deviceId)
    .first<any>();
  expect(enrollment.status).toBe('rejected');

  const deviceRow = await env.DB.prepare('SELECT device_id FROM devices WHERE device_id = ?')
    .bind(device.deviceId)
    .first();
  expect(deviceRow).toBeNull();

  const again = await decide(device.deviceId, 'reject');
  expect(again.status).toBe(204); // re-reject is idempotent
});

test('reject: an approved enrollment is 409, not a false success', async () => {
  const device = await newTestDevice();
  await seedPending(device);
  expect((await decide(device.deviceId, 'approve')).status).toBe(204);

  const reject = await decide(device.deviceId, 'reject');
  expect(reject.status).toBe(409);
  const body = (await reject.json()) as { error: { code: string } };
  expect(body.error.code).toBe('already_decided');

  // The device is still live — reject did not revoke it.
  const row = await env.DB.prepare('SELECT revoked FROM devices WHERE device_id = ?')
    .bind(device.deviceId)
    .first<{ revoked: number }>();
  expect(row?.revoked).toBe(0);
});

test('approving a dead identity is refused — sticky deletion', async () => {
  const device = await newTestDevice();
  await registerDevice(device);
  await env.DB.prepare('UPDATE devices SET deleted_at = ? WHERE device_id = ?')
    .bind(now(), device.deviceId)
    .run();
  await seedPending(device);

  const response = await decide(device.deviceId, 'approve');
  expect(response.status).toBe(409);
  const body = (await response.json()) as { error: { code: string } };
  expect(body.error.code).toBe('identity_dead');
});

test('deciding an unknown enrollment is 404', async () => {
  const response = await decide('0123456789abcdef0123456789abcdef', 'approve');
  expect(response.status).toBe(404);
});

test('enrollments list filters by status', async () => {
  const pending = await newTestDevice();
  await seedPending(pending);
  const rejectedDevice = await newTestDevice();
  await seedPending(rejectedDevice);
  await decide(rejectedDevice.deviceId, 'reject');

  const list = await SELF.fetch('https://example.com/v1/admin/enrollments?status=pending', {
    headers: OPERATOR_AUTH,
  });
  expect(list.status).toBe(200);
  const body = (await list.json()) as { enrollments: { device_id: string }[] };
  expect(body.enrollments.map((e) => e.device_id)).toContain(pending.deviceId);
  expect(body.enrollments.map((e) => e.device_id)).not.toContain(rejectedDevice.deviceId);
});

test('the global approvals cap trips at 100/day', async () => {
  await env.DB.prepare(`INSERT INTO rate_counters (bucket, day, count) VALUES ('approvals', ?, ?)`)
    .bind(utcDay(), 100)
    .run();

  const device = await newTestDevice();
  await seedPending(device);
  const response = await decide(device.deviceId, 'approve');
  expect(response.status).toBe(429);
  expect(response.headers.get('retry-after')).not.toBeNull();

  // And the enrollment is still pending — the cap refuses before any flip.
  const enrollment = await env.DB.prepare('SELECT status FROM enrollments WHERE device_id = ?')
    .bind(device.deviceId)
    .first<any>();
  expect(enrollment.status).toBe('pending');
});

test('revoking an unused code succeeds; a used or unknown code does not', async () => {
  const { codes } = await createCodes(1);
  const hash = await codeHash(codes[0].code);

  const revoke = await SELF.fetch(`https://example.com/v1/admin/codes/${hash}`, {
    method: 'DELETE',
    headers: OPERATOR_AUTH,
  });
  expect(revoke.status).toBe(204);

  // Mark a second code used, then try to revoke it.
  const { codes: more } = await createCodes(1);
  const usedHash = await codeHash(more[0].code);
  await env.DB.prepare('UPDATE enrollment_codes SET used_at = ? WHERE code_hash = ?')
    .bind(now(), usedHash)
    .run();
  const used = await SELF.fetch(`https://example.com/v1/admin/codes/${usedHash}`, {
    method: 'DELETE',
    headers: OPERATOR_AUTH,
  });
  expect(used.status).toBe(409);

  const unknown = await SELF.fetch(`https://example.com/v1/admin/codes/${'0'.repeat(64)}`, {
    method: 'DELETE',
    headers: OPERATOR_AUTH,
  });
  expect(unknown.status).toBe(404);
});
