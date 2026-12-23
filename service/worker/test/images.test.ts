/// PUT /v1/runs/{runId}/image — the M2 path: hash-verified artifacts
/// under device-signature auth, the budget fuse, head-first
/// idempotency (docs/DATA_SERVICE.md, "Endpoints").

import { env, SELF } from 'cloudflare:test';
import { expect, test } from 'vitest';
import worker from '../src/index';
import { sha256Hex } from '../src/auth';
import type { Env } from '../src/env';
import { BYTES_PER_DAY, MAX_IMAGE_BYTES } from '../src/env';
import { totalBytes, utcDay } from '../src/quotas';
import { corpusKey, quarantineKey } from '../src/runs';
import { contractRecord, recordWith } from './fixtures';
import {
  APP_AUTH,
  badJson,
  cleanJpeg,
  containsMarker,
  deviceHeaders,
  exifJpeg,
  newTestDevice,
  OPERATOR_AUTH,
  postRun,
  registerDevice,
  type TestDevice,
} from './helpers';

/** A clean artifact (no APP1/COM — the sanitizer's no-op case)
 * plus the record carrying its hash. */
async function artifactFixture(device: TestDevice, overrides: Record<string, unknown> = {}) {
  const bytes = cleanJpeg();
  const artifactHash = await sha256Hex(bytes);
  const record = recordWith({
    deviceId: device.deviceId,
    photo: { ...contractRecord.photo, artifactHash },
    ...overrides,
  });
  return { bytes, record };
}

async function putImage(device: TestDevice, runId: string, bytes: Uint8Array, timestamp?: string) {
  const path = `/v1/runs/${runId}/image`;
  const headers = await deviceHeaders(device, 'PUT', path, bytes, timestamp);
  return SELF.fetch(`https://example.com${path}`, {
    method: 'PUT',
    headers: { ...APP_AUTH, ...headers, 'content-type': 'image/jpeg' },
    body: bytes,
  });
}

/** The device's quota_counters row for today (null when absent). */
async function quotaRow(deviceId: string) {
  return env.DB.prepare('SELECT runs, bytes FROM quota_counters WHERE device_id = ? AND day = ?')
    .bind(deviceId, utcDay())
    .first<{ runs: number; bytes: number }>();
}

test('accepts a hash-matching image: 201, R2 object at the derived key', async () => {
  const device = await newTestDevice();
  await registerDevice(device);
  const { bytes, record } = await artifactFixture(device);
  expect((await postRun(record, device)).status).toBe(201);

  const response = await putImage(device, record.runId, bytes);
  expect(response.status).toBe(201);
  expect(await response.json()).toEqual({ runId: record.runId });

  const object = await env.BUCKET.get(quarantineKey(device.deviceId, record.runId));
  expect(object).not.toBeNull();
  expect(new Uint8Array(await object!.arrayBuffer())).toEqual(bytes);
  // The corpus boundary (#122): an upload is not exportable yet.
  expect(await env.BUCKET.head(corpusKey(device.deviceId, record.runId))).toBeNull();
});

test('a verbatim retry is free: image bytes counted once', async () => {
  const device = await newTestDevice();
  await registerDevice(device);
  const { bytes, record } = await artifactFixture(device);
  await postRun(record, device);
  const recordBytes = badJson(JSON.stringify(record)).byteLength;

  expect((await putImage(device, record.runId, bytes)).status).toBe(201);
  expect((await putImage(device, record.runId, bytes)).status).toBe(201);

  const row = await quotaRow(device.deviceId);
  expect(row?.bytes).toBe(recordBytes + bytes.byteLength);
});

test('rejects tampered bytes: 422, nothing stored, quota untouched', async () => {
  const device = await newTestDevice();
  await registerDevice(device);
  const { bytes, record } = await artifactFixture(device);
  await postRun(record, device);
  const recordBytes = badJson(JSON.stringify(record)).byteLength;

  const tampered = bytes.slice();
  tampered[0] ^= 0xff;
  const response = await putImage(device, record.runId, tampered);
  expect(response.status).toBe(422);

  expect(await env.BUCKET.head(quarantineKey(device.deviceId, record.runId))).toBeNull();
  const row = await quotaRow(device.deviceId);
  expect(row?.bytes).toBe(recordBytes);
});

test('rejects an image for a missing run record: 404', async () => {
  const device = await newTestDevice();
  await registerDevice(device);
  const { bytes, record } = await artifactFixture(device);
  // No postRun: the record must exist before its image.

  expect((await putImage(device, record.runId, bytes)).status).toBe(404);
});

test('rejects an image when the record carries no artifactHash: 422', async () => {
  const device = await newTestDevice();
  await registerDevice(device);
  const { bytes } = await artifactFixture(device);
  const record = recordWith({
    deviceId: device.deviceId,
    photo: { ...contractRecord.photo, artifactHash: undefined },
  });
  expect((await postRun(record, device)).status).toBe(201);

  expect((await putImage(device, record.runId, bytes)).status).toBe(422);
});

test('rejects oversized bodies with 413', async () => {
  const device = await newTestDevice();
  await registerDevice(device);
  const bytes = new Uint8Array(MAX_IMAGE_BYTES + 1);

  expect((await putImage(device, contractRecord.runId, bytes)).status).toBe(413);
});

test('the budget fuse: 503, daily quota untouched, records still flow', async () => {
  const device = await newTestDevice();
  await registerDevice(device);
  const { bytes, record } = await artifactFixture(device);
  expect((await postRun(record, device)).status).toBe(201);
  const recordBytes = badJson(JSON.stringify(record)).byteLength;

  // A fuse below any image: every image PUT 503s. Direct
  // worker.fetch with a custom Env, mirroring the DISABLED test.
  const fusedEnv: Env = {
    DB: env.DB,
    BUCKET: env.BUCKET,
    APP_TOKEN: 'test-app-token',
    OPERATOR_TOKEN: 'test-operator-token-0123456789abcdef0123456789abcdef',
    MAX_TOTAL_BYTES: '1',
  };
  const path = `/v1/runs/${record.runId}/image`;
  const headers = await deviceHeaders(device, 'PUT', path, bytes);
  const request = new Request(`https://example.com${path}`, {
    method: 'PUT',
    headers: { ...APP_AUTH, ...headers },
    body: bytes,
  });
  expect((await worker.fetch(request, fusedEnv, {} as ExecutionContext)).status).toBe(503);

  // Fuse-first: the device's daily bytes were not consumed.
  const row = await quotaRow(device.deviceId);
  expect(row?.bytes).toBe(recordBytes);

  // Records are KBs and never fuse-gated: a second record still
  // lands under the same fused env.
  const second = recordWith({
    deviceId: device.deviceId,
    runId: '11111111-2222-4333-8444-555555555555',
  });
  const secondBody = badJson(JSON.stringify(second));
  const secondHeaders = await deviceHeaders(device, 'POST', '/v1/runs', secondBody);
  const secondRequest = new Request('https://example.com/v1/runs', {
    method: 'POST',
    headers: { ...APP_AUTH, ...secondHeaders, 'content-type': 'application/json' },
    body: secondBody,
  });
  expect((await worker.fetch(secondRequest, fusedEnv, {} as ExecutionContext)).status).toBe(201);
});

test('daily byte quota exhausted: 429 with Retry-After', async () => {
  const device = await newTestDevice();
  await registerDevice(device);
  const { bytes, record } = await artifactFixture(device);
  await postRun(record, device);

  await env.DB.prepare(
    `INSERT INTO quota_counters (device_id, day, runs, bytes) VALUES (?, ?, 0, ?)
     ON CONFLICT (device_id, day) DO UPDATE SET bytes = excluded.bytes`,
  )
    .bind(device.deviceId, utcDay(), BYTES_PER_DAY)
    .run();

  const response = await putImage(device, record.runId, bytes);
  expect(response.status).toBe(429);
  const retryAfter = Number(response.headers.get('retry-after'));
  expect(retryAfter).toBeGreaterThan(0);
  expect(retryAfter).toBeLessThanOrEqual(24 * 60 * 60);
});

test('a daily-quota rejection does not grow the fuse (no pump)', async () => {
  const device = await newTestDevice();
  await registerDevice(device);
  const { bytes, record } = await artifactFixture(device);
  await postRun(record, device);

  // Sit the device at the daily byte limit, then hammer: a rejected
  // upload stores nothing, so without the rollback every retry
  // would re-add `bytes` to the global fuse (M2 security review).
  await env.DB.prepare(
    `INSERT INTO quota_counters (device_id, day, runs, bytes) VALUES (?, ?, 0, ?)
     ON CONFLICT (device_id, day) DO UPDATE SET bytes = excluded.bytes`,
  )
    .bind(device.deviceId, utcDay(), BYTES_PER_DAY)
    .run();

  const fuseBefore = await totalBytes(env);
  for (let i = 0; i < 5; i++) {
    expect((await putImage(device, record.runId, bytes)).status).toBe(429);
  }
  expect(await totalBytes(env)).toBe(fuseBefore);
});

test('strips EXIF/COM before storing; quota counts the sanitized length', async () => {
  const device = await newTestDevice();
  await registerDevice(device);
  const bytes = exifJpeg();
  const artifactHash = await sha256Hex(bytes);
  const record = recordWith({
    deviceId: device.deviceId,
    photo: { ...contractRecord.photo, artifactHash },
  });
  await postRun(record, device);
  const recordBytes = badJson(JSON.stringify(record)).byteLength;

  const response = await putImage(device, record.runId, bytes);
  expect(response.status).toBe(201);

  const object = await env.BUCKET.get(quarantineKey(device.deviceId, record.runId));
  expect(object).not.toBeNull();
  const stored = new Uint8Array(await object!.arrayBuffer());
  expect(stored.length).toBeLessThan(bytes.byteLength);
  expect(containsMarker(stored, 0xe1)).toBe(false); // APP1 (EXIF/XMP) gone
  expect(containsMarker(stored, 0xfe)).toBe(false); // COM gone
  expect(containsMarker(stored, 0xe0)).toBe(true); // JFIF kept
  // The received-bytes hash is preserved; the divergence is flagged.
  expect(object!.customMetadata?.sha256).toBe(artifactHash);
  expect(object!.customMetadata?.stripped).toBe('true');

  // The fuse and the daily quota count stored bytes, not received.
  const row = await quotaRow(device.deviceId);
  expect(row?.bytes).toBe(recordBytes + stored.byteLength);
});

test('rejects hash-valid but unparseable bytes with 422 (out of contract)', async () => {
  const device = await newTestDevice();
  await registerDevice(device);
  const bytes = new Uint8Array(2048);
  crypto.getRandomValues(bytes);
  const artifactHash = await sha256Hex(bytes);
  const record = recordWith({
    deviceId: device.deviceId,
    photo: { ...contractRecord.photo, artifactHash },
  });
  await postRun(record, device);

  const response = await putImage(device, record.runId, bytes);
  expect(response.status).toBe(422);
  expect(await env.BUCKET.head(quarantineKey(device.deviceId, record.runId))).toBeNull();
  const row = await quotaRow(device.deviceId);
  expect(row?.bytes).toBe(badJson(JSON.stringify(record)).byteLength);
});

test('rejects a forged signature and a stale timestamp: 401', async () => {
  const device = await newTestDevice();
  await registerDevice(device);
  const { bytes, record } = await artifactFixture(device);
  await postRun(record, device);
  const path = `/v1/runs/${record.runId}/image`;

  // Claims device A's identity, signed by device B's key.
  const other = await newTestDevice();
  await registerDevice(other);
  const forged = await deviceHeaders(other, 'PUT', path, bytes);
  forged['x-device-id'] = device.deviceId;
  const response = await SELF.fetch(`https://example.com${path}`, {
    method: 'PUT',
    headers: { ...APP_AUTH, ...forged },
    body: bytes,
  });
  expect(response.status).toBe(401);

  // Stale timestamp (outside the 5-minute window).
  const stale = new Date(Date.now() - 6 * 60 * 1000).toISOString();
  expect((await putImage(device, record.runId, bytes, stale)).status).toBe(401);
});

test('a revoked device is forbidden: 403', async () => {
  const device = await newTestDevice();
  await registerDevice(device);
  const { bytes, record } = await artifactFixture(device);
  await postRun(record, device);
  await env.DB.prepare('UPDATE devices SET revoked = 1 WHERE device_id = ?')
    .bind(device.deviceId)
    .run();

  expect((await putImage(device, record.runId, bytes)).status).toBe(403);
});

test("a foreign device's PUT for another device's run: 404", async () => {
  const device = await newTestDevice();
  await registerDevice(device);
  const { bytes, record } = await artifactFixture(device);
  await postRun(record, device);

  const other = await newTestDevice();
  await registerDevice(other);
  // Validly signed by `other`; the record lives under device's
  // prefix, so the lookup under other's id misses.
  expect((await putImage(other, record.runId, bytes)).status).toBe(404);
});

test('requires the app bearer token: 401', async () => {
  const device = await newTestDevice();
  await registerDevice(device);
  const { bytes, record } = await artifactFixture(device);
  await postRun(record, device);

  const path = `/v1/runs/${record.runId}/image`;
  const headers = await deviceHeaders(device, 'PUT', path, bytes);
  const response = await SELF.fetch(`https://example.com${path}`, {
    method: 'PUT',
    headers: { ...headers, authorization: 'Bearer wrong' },
    body: bytes,
  });
  expect(response.status).toBe(401);
});

test('wrong method on the image path: 405; malformed runId: 404', async () => {
  const path = `/v1/runs/${contractRecord.runId}/image`;
  const response = await SELF.fetch(`https://example.com${path}`, {
    method: 'POST',
    headers: APP_AUTH,
    body: '{}',
  });
  expect(response.status).toBe(405);

  const malformed = await SELF.fetch('https://example.com/v1/runs/not-a-uuid/image', {
    method: 'PUT',
    headers: APP_AUTH,
  });
  expect(malformed.status).toBe(404);
});

test('the image-only kill switch pauses image writes, not records or operator reads', async () => {
  const device = await newTestDevice();
  await registerDevice(device);
  const { bytes, record } = await artifactFixture(device);
  expect((await postRun(record, device)).status).toBe(201);
  const path = `/v1/runs/${record.runId}/image`;
  const headers = await deviceHeaders(device, 'PUT', path, bytes);

  for (const flag of ['true', '1']) {
    const pausedEnv: Env = {
      DB: env.DB,
      BUCKET: env.BUCKET,
      APP_TOKEN: 'test-app-token',
      OPERATOR_TOKEN: 'test-operator-token-0123456789abcdef0123456789abcdef',
      IMAGE_UPLOADS_DISABLED: flag,
    };
    const response = await worker.fetch(
      new Request(`https://example.com${path}`, {
        method: 'PUT',
        headers: { ...APP_AUTH, ...headers },
        body: bytes,
      }),
      pausedEnv,
      {} as ExecutionContext,
    );
    expect(response.status).toBe(503);
    expect(((await response.json()) as { error: { code: string } }).error.code).toBe(
      'image_uploads_disabled',
    );

    // The rest of the service stays up: health, a record POST, and
    // the operator review queue.
    const health = await worker.fetch(
      new Request('https://example.com/v1/health'),
      pausedEnv,
      {} as ExecutionContext,
    );
    expect(health.status).toBe(200);

    const second = recordWith({
      deviceId: device.deviceId,
      runId: '11111111-2222-4333-8444-555555555555',
    });
    const secondBody = badJson(JSON.stringify(second));
    const secondHeaders = await deviceHeaders(device, 'POST', '/v1/runs', secondBody);
    const recordResponse = await worker.fetch(
      new Request('https://example.com/v1/runs', {
        method: 'POST',
        headers: { ...APP_AUTH, ...secondHeaders, 'content-type': 'application/json' },
        body: secondBody,
      }),
      pausedEnv,
      {} as ExecutionContext,
    );
    expect(recordResponse.status).toBe(201);

    const review = await worker.fetch(
      new Request('https://example.com/v1/admin/review/list', { headers: OPERATOR_AUTH }),
      pausedEnv,
      {} as ExecutionContext,
    );
    expect(review.status).toBe(200);
  }

  expect(await env.BUCKET.head(quarantineKey(device.deviceId, record.runId))).toBeNull();
});
