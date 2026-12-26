/// DELETE /v1/data — delete-my-data (#41, M3): the signed GDPR
/// right. Every prefix wiped with pagination, deleted_at stamped,
/// idempotent repeats, dead identities may still delete (the right
/// outlives revocation), sticky deletion end-to-end, and the
/// operator's device-revocation endpoint.

import { env, SELF } from 'cloudflare:test';
import { expect, test } from 'vitest';
import worker from '../src/index';
import { sha256Hex } from '../src/auth';
import { wipeDeviceData } from '../src/delete';
import type { Env } from '../src/env';
import {
  corpusKey,
  handleImagePut,
  handleRuns,
  legacyImageKey,
  quarantineKey,
  runKey,
} from '../src/runs';
import {
  APP_AUTH,
  badJson,
  cleanJpeg,
  deviceHeaders,
  newTestDevice,
  OPERATOR_AUTH,
  postRun,
  registerDevice,
} from './helpers';
import { contractRecord, recordWith } from './fixtures';

/// A record whose artifactHash matches clean JPEG bytes, plus the
/// bytes — the real image-PUT flow (quarantine/ coverage).
async function artifactFixture(device: Awaited<ReturnType<typeof newTestDevice>>, runId: string) {
  const bytes = cleanJpeg();
  const artifactHash = await sha256Hex(bytes);
  const record = recordWith({
    deviceId: device.deviceId,
    runId,
    photo: { ...contractRecord.photo, artifactHash },
  });
  return { bytes, record };
}

async function putImage(
  device: Awaited<ReturnType<typeof newTestDevice>>,
  runId: string,
  bytes: Uint8Array,
) {
  const path = `/v1/runs/${runId}/image`;
  const headers = await deviceHeaders(device, 'PUT', path, bytes);
  return SELF.fetch(`https://example.com${path}`, {
    method: 'PUT',
    headers: { ...APP_AUTH, ...headers, 'content-type': 'image/jpeg' },
    body: bytes,
  });
}

async function deleteData(device: Awaited<ReturnType<typeof newTestDevice>>) {
  const headers = await deviceHeaders(device, 'DELETE', '/v1/data', new Uint8Array(0));
  return SELF.fetch('https://example.com/v1/data', {
    method: 'DELETE',
    headers: { ...APP_AUTH, ...headers },
  });
}

/**
 * The deterministic version of the erasure race (#146): the upload
 * has already passed its auth check when the delete stamp and full
 * sweep happen, and only then does the R2 put land. The handler's
 * post-write guard is the only thing that can remove the object.
 */
function envWithDeleteAtPut(deviceId: string): Env {
  const realEnv: Env = {
    DB: env.DB,
    BUCKET: env.BUCKET,
    APP_TOKEN: 'test-app-token',
    OPERATOR_TOKEN: 'test-operator-token-0123456789abcdef0123456789abcdef',
  };
  const bucket = {
    head: (key: string) => env.BUCKET.head(key),
    get: (key: string) => env.BUCKET.get(key),
    put: async (
      key: string,
      value: ReadableStream | ArrayBuffer | ArrayBufferView | string | Blob | null,
      options?: R2PutOptions,
    ) => {
      await env.DB.prepare('UPDATE devices SET deleted_at = ? WHERE device_id = ?')
        .bind(Math.floor(Date.now() / 1000), deviceId)
        .run();
      await wipeDeviceData(realEnv, deviceId);
      return env.BUCKET.put(key, value, options);
    },
    delete: (keys: string | string[]) => env.BUCKET.delete(keys),
    list: (options?: R2ListOptions) => env.BUCKET.list(options),
  } as unknown as R2Bucket;
  return { ...realEnv, BUCKET: bucket };
}

test('delete-my-data wipes every prefix and stamps the row', async () => {
  const device = await newTestDevice();
  await registerDevice(device);

  // Two runs/ records, one carrying an artifact hash, and the real
  // image PUT for it — both halves of the wipe get coverage
  // (three objects in total).
  const record = recordWith(
    { deviceId: device.deviceId, runId: '11111111-2222-3333-4444-555555555555' },
    contractRecord,
  );
  expect((await postRun(record, device)).status).toBe(201);
  const { bytes, record: withArtifact } = await artifactFixture(
    device,
    '66666666-7777-8888-9999-000000000000',
  );
  expect((await postRun(withArtifact, device)).status).toBe(201);
  expect((await putImage(device, '66666666-7777-8888-9999-000000000000', bytes)).status).toBe(201);

  const response = await deleteData(device);
  expect(response.status).toBe(200);
  const body = (await response.json()) as { objectsDeleted: number };
  expect(body.objectsDeleted).toBe(3);

  // Both halves are gone.
  expect(
    await env.BUCKET.get(runKey(device.deviceId, '11111111-2222-3333-4444-555555555555')),
  ).toBeNull();
  expect(
    await env.BUCKET.get(quarantineKey(device.deviceId, '66666666-7777-8888-9999-000000000000')),
  ).toBeNull();

  // The row is stamped — and still carries its key (sticky: the
  // signature keeps verifying, the identity never revives).
  const row = await env.DB.prepare('SELECT deleted_at, public_key FROM devices WHERE device_id = ?')
    .bind(device.deviceId)
    .first<any>();
  expect(row.deleted_at).not.toBeNull();
  expect(row.public_key).toBe(device.publicKeySpkiBase64);
});

test('delete-my-data wipes quarantine, corpus, legacy, and the review audit', async () => {
  const device = await newTestDevice();
  await registerDevice(device);
  const runId = '77777777-8888-9999-aaaa-bbbbbbbbbbbb';
  const { bytes, record } = await artifactFixture(device, runId);
  expect((await postRun(record, device)).status).toBe(201);
  expect((await putImage(device, runId, bytes)).status).toBe(201);

  // Approve the upload so the corpus prefix and the review audit
  // both hold data, and seed a legacy object for the same device.
  const approve = await SELF.fetch('https://example.com/v1/admin/review/approve', {
    method: 'POST',
    headers: { ...OPERATOR_AUTH, 'content-type': 'application/json' },
    body: JSON.stringify({ key: quarantineKey(device.deviceId, runId) }),
  });
  expect(approve.status).toBe(204);
  await env.BUCKET.put(legacyImageKey(device.deviceId, runId), bytes, {
    customMetadata: { sha256: await sha256Hex(bytes) },
  });
  expect(
    await env.DB.prepare('SELECT COUNT(*) AS count FROM image_reviews WHERE device_id = ?')
      .bind(device.deviceId)
      .first<{ count: number }>(),
  ).toMatchObject({ count: 1 });

  const response = await deleteData(device);
  expect(response.status).toBe(200);
  // run record + approved corpus object + legacy object.
  expect(((await response.json()) as { objectsDeleted: number }).objectsDeleted).toBe(3);

  for (const prefix of ['runs/', 'quarantine/', 'corpus/', 'imgs/']) {
    expect(await env.BUCKET.list({ prefix: `${prefix}${device.deviceId}/` })).toEqual(
      expect.objectContaining({ objects: [] }),
    );
  }
  expect(
    await env.DB.prepare('SELECT COUNT(*) AS count FROM image_reviews WHERE device_id = ?')
      .bind(device.deviceId)
      .first<{ count: number }>(),
  ).toMatchObject({ count: 0 });
});

test('a repeated delete is idempotent', async () => {
  const device = await newTestDevice();
  await registerDevice(device);
  const record = recordWith(
    { deviceId: device.deviceId, runId: '11111111-2222-3333-4444-555555555555' },
    contractRecord,
  );
  expect((await postRun(record, device)).status).toBe(201);

  expect((await deleteData(device)).status).toBe(200);
  const again = await deleteData(device);
  expect(again.status).toBe(200);
  expect(((await again.json()) as { objectsDeleted: number }).objectsDeleted).toBe(0);
});

test('an in-flight run write is removed when deletion lands at the put', async () => {
  const device = await newTestDevice();
  await registerDevice(device);
  const runId = 'aaaaaaaa-bbbb-cccc-dddd-eeeeeeeeeeee';
  const record = recordWith({ deviceId: device.deviceId, runId }, contractRecord);
  const body = badJson(JSON.stringify(record));
  const headers = await deviceHeaders(device, 'POST', '/v1/runs', body);
  const request = new Request('https://example.com/v1/runs', {
    method: 'POST',
    headers: { ...APP_AUTH, ...headers, 'content-type': 'application/json' },
    body,
  });

  const response = await handleRuns(request, envWithDeleteAtPut(device.deviceId));

  expect(response.status).toBe(403);
  expect(await env.BUCKET.head(runKey(device.deviceId, runId))).toBeNull();
});

test('an in-flight image write is removed when deletion lands at the put', async () => {
  const device = await newTestDevice();
  await registerDevice(device);
  const runId = 'bbbbbbbb-cccc-dddd-eeee-ffffffffffff';
  const { bytes, record } = await artifactFixture(device, runId);
  expect((await postRun(record, device)).status).toBe(201);
  const path = `/v1/runs/${runId}/image`;
  const headers = await deviceHeaders(device, 'PUT', path, bytes);
  const request = new Request(`https://example.com${path}`, {
    method: 'PUT',
    headers: { ...APP_AUTH, ...headers, 'content-type': 'image/jpeg' },
    body: bytes,
  });

  const response = await handleImagePut(request, envWithDeleteAtPut(device.deviceId), runId);

  expect(response.status).toBe(403);
  expect(await env.BUCKET.head(quarantineKey(device.deviceId, runId))).toBeNull();
});

test('a revoked device may still delete — the right outlives revocation', async () => {
  const device = await newTestDevice();
  await registerDevice(device);
  await env.DB.prepare('UPDATE devices SET revoked = 1 WHERE device_id = ?')
    .bind(device.deviceId)
    .run();

  const response = await deleteData(device);
  expect(response.status).toBe(200);
});

test('delete requires a valid signature and a known device', async () => {
  const device = await newTestDevice();
  await registerDevice(device);
  const headers = await deviceHeaders(device, 'DELETE', '/v1/data', new Uint8Array(0));
  const badSignature = await SELF.fetch('https://example.com/v1/data', {
    method: 'DELETE',
    headers: { ...APP_AUTH, ...headers, 'x-signature': 'AAAA' },
  });
  expect(badSignature.status).toBe(401);

  const unknown = await newTestDevice(); // never registered
  expect((await deleteData(unknown)).status).toBe(401);

  // The app bearer token is still required.
  const noBearer = await SELF.fetch('https://example.com/v1/data', {
    method: 'DELETE',
    headers: await deviceHeaders(device, 'DELETE', '/v1/data', new Uint8Array(0)),
  });
  expect(noBearer.status).toBe(401);
});

test('sticky deletion end-to-end: no way back after delete', async () => {
  const device = await newTestDevice();
  await registerDevice(device);
  expect((await deleteData(device)).status).toBe(200);

  // A fresh code cannot revive the dead identity...
  const minted = await SELF.fetch('https://example.com/v1/admin/codes', {
    method: 'POST',
    headers: OPERATOR_AUTH,
    body: badJson(JSON.stringify({ count: 1 })),
  });
  const { codes } = (await minted.json()) as { codes: { code: string }[] };
  const revive = await SELF.fetch('https://example.com/v1/register', {
    method: 'POST',
    headers: APP_AUTH,
    body: JSON.stringify({
      deviceId: device.deviceId,
      publicKey: device.publicKeySpkiBase64,
      enrollmentCode: codes[0].code,
    }),
  });
  expect(revive.status).toBe(403);

  // ...and its uploads are refused (403 forbidden — the row exists
  // but is dead; 401 is for unknown devices).
  const record = recordWith(
    { deviceId: device.deviceId, runId: '11111111-2222-3333-4444-555555555555' },
    contractRecord,
  );
  expect((await postRun(record, device)).status).toBe(403);
});

test('the operator can revoke a device, and it stops uploading', async () => {
  const device = await newTestDevice();
  await registerDevice(device);

  const revoke = await SELF.fetch(
    `https://example.com/v1/admin/devices/${device.deviceId}/revoke`,
    {
      method: 'POST',
      headers: OPERATOR_AUTH,
    },
  );
  expect(revoke.status).toBe(204);

  // The audit trail: who (the operator) and when.
  const row = await env.DB.prepare(
    'SELECT revoked, revoked_at, revoked_by FROM devices WHERE device_id = ?',
  )
    .bind(device.deviceId)
    .first<any>();
  expect(row.revoked).toBe(1);
  expect(row.revoked_at).not.toBeNull();
  expect(row.revoked_by).toBe('operator');

  // Idempotent re-revoke; unknown device 404s; wrong method 405s.
  expect(
    (
      await SELF.fetch(`https://example.com/v1/admin/devices/${device.deviceId}/revoke`, {
        method: 'POST',
        headers: OPERATOR_AUTH,
      })
    ).status,
  ).toBe(204);
  expect(
    (
      await SELF.fetch(
        'https://example.com/v1/admin/devices/0123456789abcdef0123456789abcdef/revoke',
        {
          method: 'POST',
          headers: OPERATOR_AUTH,
        },
      )
    ).status,
  ).toBe(404);
  expect(
    (
      await SELF.fetch(`https://example.com/v1/admin/devices/${device.deviceId}/revoke`, {
        method: 'DELETE',
        headers: OPERATOR_AUTH,
      })
    ).status,
  ).toBe(405);

  // The revoked device cannot upload...
  const record = recordWith(
    { deviceId: device.deviceId, runId: '11111111-2222-3333-4444-555555555555' },
    contractRecord,
  );
  expect((await postRun(record, device)).status).toBe(403);

  // ...but it can still delete its data (the pairing test above).
  expect((await deleteData(device)).status).toBe(200);
});

test('a multi-page wipe empties every prefix exactly', async () => {
  const device = await newTestDevice();
  await registerDevice(device);

  // 1001 legacy imgs/ objects — one past R2's list page size, so
  // the cursor branch must run — plus a runs/ record.
  const bytes = cleanJpeg();
  for (let i = 0; i < 1001; i++) {
    await env.BUCKET.put(legacyImageKey(device.deviceId, `page-${i}`), bytes);
  }
  const record = recordWith(
    { deviceId: device.deviceId, runId: '11111111-2222-3333-4444-555555555555' },
    contractRecord,
  );
  expect((await postRun(record, device)).status).toBe(201);

  const response = await deleteData(device);
  expect(response.status).toBe(200);
  expect(((await response.json()) as { objectsDeleted: number }).objectsDeleted).toBe(1002);

  // The confirmation sweep left nothing behind.
  expect(await env.BUCKET.list({ prefix: `quarantine/${device.deviceId}/` })).toEqual(
    expect.objectContaining({ objects: [] }),
  );
  expect(await env.BUCKET.list({ prefix: `corpus/${device.deviceId}/` })).toEqual(
    expect.objectContaining({ objects: [] }),
  );
  expect(await env.BUCKET.list({ prefix: `imgs/${device.deviceId}/` })).toEqual(
    expect.objectContaining({ objects: [] }),
  );
  expect(await env.BUCKET.list({ prefix: `runs/${device.deviceId}/` })).toEqual(
    expect.objectContaining({ objects: [] }),
  );
});

test('the kill switch refuses DELETE like every other route', async () => {
  const device = await newTestDevice();
  await registerDevice(device);
  // SELF.fetch runs the deployed bindings; the switch is an env
  // value, so call the worker directly with a switched Env — the
  // same pattern as the budget-fuse test in images.test.ts.
  const headers = await deviceHeaders(device, 'DELETE', '/v1/data', new Uint8Array(0));
  const request = new Request('https://example.com/v1/data', {
    method: 'DELETE',
    headers: { ...APP_AUTH, ...headers },
  });
  const switchedEnv: Env = {
    DB: env.DB,
    BUCKET: env.BUCKET,
    APP_TOKEN: 'test-app-token',
    OPERATOR_TOKEN: 'test-operator-token-0123456789abcdef0123456789abcdef',
    DISABLED: 'true',
  };
  const response = await worker.fetch(request, switchedEnv, {} as ExecutionContext);
  expect(response.status).toBe(503);
});

test('operator purge wipes every prefix and the review audit', async () => {
  const device = await newTestDevice();
  await registerDevice(device);
  const runId = '88888888-9999-aaaa-bbbb-cccccccccccc';
  const { bytes, record } = await artifactFixture(device, runId);
  expect((await postRun(record, device)).status).toBe(201);
  expect((await putImage(device, runId, bytes)).status).toBe(201);

  // Approve the first artifact: corpus bytes plus a review event.
  const approve = await SELF.fetch('https://example.com/v1/admin/review/approve', {
    method: 'POST',
    headers: { ...OPERATOR_AUTH, 'content-type': 'application/json' },
    body: JSON.stringify({ key: quarantineKey(device.deviceId, runId) }),
  });
  expect(approve.status).toBe(204);
  expect(await env.BUCKET.head(corpusKey(device.deviceId, runId))).not.toBeNull();

  // A legacy object and a second, still-quarantined upload.
  await env.BUCKET.put(legacyImageKey(device.deviceId, runId), bytes, {
    customMetadata: { sha256: await sha256Hex(bytes) },
  });
  const secondRun = '99999999-aaaa-bbbb-cccc-dddddddddddd';
  const second = await artifactFixture(device, secondRun);
  expect((await postRun(second.record, device)).status).toBe(201);
  expect((await putImage(device, secondRun, second.bytes)).status).toBe(201);

  const response = await SELF.fetch(
    `https://example.com/v1/admin/devices/${device.deviceId}/data`,
    { method: 'DELETE', headers: OPERATOR_AUTH },
  );
  expect(response.status).toBe(200);
  // Two run records, one corpus object, one legacy object, one
  // quarantined object.
  expect(((await response.json()) as { objectsDeleted: number }).objectsDeleted).toBe(5);

  for (const prefix of ['runs/', 'quarantine/', 'corpus/', 'imgs/']) {
    expect(await env.BUCKET.list({ prefix: `${prefix}${device.deviceId}/` })).toEqual(
      expect.objectContaining({ objects: [] }),
    );
  }
  expect(
    await env.DB.prepare('SELECT COUNT(*) AS count FROM image_reviews WHERE device_id = ?')
      .bind(device.deviceId)
      .first<{ count: number }>(),
  ).toMatchObject({ count: 0 });
});

test('operator purge is operator-only', async () => {
  const device = await newTestDevice();
  await registerDevice(device);
  const path = `https://example.com/v1/admin/devices/${device.deviceId}/data`;

  expect((await SELF.fetch(path, { method: 'DELETE' })).status).toBe(401);

  const minted = await SELF.fetch('https://example.com/v1/admin/admins', {
    method: 'POST',
    headers: OPERATOR_AUTH,
    body: JSON.stringify({ kind: 'token' }),
  });
  expect(minted.status).toBe(201);
  const adminToken = ((await minted.json()) as { token: string }).token;
  expect(
    (
      await SELF.fetch(path, {
        method: 'DELETE',
        headers: { authorization: `Bearer ${adminToken}` },
      })
    ).status,
  ).toBe(403);
});
