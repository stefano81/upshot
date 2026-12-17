/// POST /v1/runs — the full M1 path: device signature, schema
/// validation, head-first idempotency, quotas, R2 layout.

import { env, SELF } from 'cloudflare:test';
import { expect, test } from 'vitest';
import worker from '../src/index';
import type { Env } from '../src/env';
import { runKey } from '../src/runs';
import { utcDay } from '../src/quotas';
import { contractRecord, recordWith } from './fixtures';
import { APP_AUTH, badJson, deviceHeaders, newTestDevice, type TestDevice } from './helpers';

async function registerDevice(device: TestDevice): Promise<void> {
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
async function postRun(record: unknown, device: TestDevice, timestamp?: string) {
  const body = badJson(JSON.stringify(record));
  const headers = await deviceHeaders(device, 'POST', '/v1/runs', body, timestamp);
  return SELF.fetch('https://example.com/v1/runs', {
    method: 'POST',
    headers: { ...APP_AUTH, ...headers, 'content-type': 'application/json' },
    body,
  });
}

test('accepts a signed record: 201, R2 object at the derived key', async () => {
  const device = await newTestDevice();
  await registerDevice(device);

  const record = recordWith(
    { deviceId: device.deviceId },
    { ...contractRecord, deviceId: undefined },
  );
  const response = await postRun(record, device);
  expect(response.status).toBe(201);
  expect(await response.json()).toEqual({ runId: record.runId });

  const object = await env.BUCKET.get(runKey(device.deviceId, record.runId));
  expect(object).not.toBeNull();
  expect(JSON.parse(await object!.text())).toEqual(record);
});

test('a verbatim retry is free: 201 without a second quota unit', async () => {
  const device = await newTestDevice();
  await registerDevice(device);
  const record = recordWith({ deviceId: device.deviceId });

  expect((await postRun(record, device)).status).toBe(201);
  expect((await postRun(record, device)).status).toBe(201);

  const counter = await env.DB.prepare(
    'SELECT runs FROM quota_counters WHERE device_id = ? AND day = ?',
  )
    .bind(device.deviceId, utcDay())
    .first<any>();
  expect(counter.runs).toBe(1);
});

test('rejects a bad signature, a stale timestamp, and a foreign device id', async () => {
  const device = await newTestDevice();
  await registerDevice(device);
  const record = recordWith({ deviceId: device.deviceId });

  // Wrong key: register a second device, sign with it.
  const other = await newTestDevice();
  const body = badJson(JSON.stringify(record));
  const signedByOther = await deviceHeaders(other, 'POST', '/v1/runs', body);
  const response = await SELF.fetch('https://example.com/v1/runs', {
    method: 'POST',
    headers: { ...APP_AUTH, ...signedByOther },
    body,
  });
  expect(response.status).toBe(401);

  // Stale timestamp (outside the 5-minute window).
  const stale = new Date(Date.now() - 6 * 60 * 1000).toISOString();
  expect((await postRun(record, device, stale)).status).toBe(401);

  // Unregistered device id.
  const unknown = await newTestDevice();
  expect((await postRun(recordWith({ deviceId: unknown.deviceId }), unknown)).status).toBe(401);
});

test('rejects a record whose deviceId disagrees with the signature', async () => {
  const device = await newTestDevice();
  await registerDevice(device);
  const other = await newTestDevice();

  const response = await postRun(recordWith({ deviceId: other.deviceId }), device);
  expect(response.status).toBe(422);
});

test('rejects schema violations with 422', async () => {
  const device = await newTestDevice();
  await registerDevice(device);

  const badVersion = recordWith({ schemaVersion: 2 });
  expect((await postRun(badVersion, device)).status).toBe(422);

  const badRunId = recordWith({ runId: '../../escape/attempts' });
  expect((await postRun(badRunId, device)).status).toBe(422);
});

test('rejects malformed JSON with 400 and oversized bodies with 413', async () => {
  const device = await newTestDevice();
  await registerDevice(device);

  const body = badJson('{not json');
  const headers = await deviceHeaders(device, 'POST', '/v1/runs', body);
  const response = await SELF.fetch('https://example.com/v1/runs', {
    method: 'POST',
    headers: { ...APP_AUTH, ...headers },
    body,
  });
  expect(response.status).toBe(400);

  const big = recordWith({
    context: { ...contractRecord.context, sessionId: 'x'.repeat(70_000) },
  });
  expect((await postRun(big, device)).status).toBe(413);
});

test('a revoked device is forbidden', async () => {
  const device = await newTestDevice();
  await registerDevice(device);
  await env.DB.prepare('UPDATE devices SET revoked = 1 WHERE device_id = ?')
    .bind(device.deviceId)
    .run();

  expect((await postRun(recordWith({ deviceId: device.deviceId }), device)).status).toBe(403);
});

test('exhausted daily quota: 429 with Retry-After', async () => {
  const device = await newTestDevice();
  await registerDevice(device);
  // Sit the device at the run limit for today.
  await env.DB.prepare(
    'INSERT INTO quota_counters (device_id, day, runs, bytes) VALUES (?, ?, 100, 0)',
  )
    .bind(device.deviceId, utcDay())
    .run();

  const response = await postRun(recordWith({ deviceId: device.deviceId }), device);
  expect(response.status).toBe(429);
  const retryAfter = Number(response.headers.get('retry-after'));
  expect(retryAfter).toBeGreaterThan(0);
  expect(retryAfter).toBeLessThanOrEqual(24 * 60 * 60);
});

test('requires the app bearer token', async () => {
  const device = await newTestDevice();
  await registerDevice(device);
  const body = badJson(JSON.stringify(recordWith({ deviceId: device.deviceId })));
  const headers = await deviceHeaders(device, 'POST', '/v1/runs', body);
  const response = await SELF.fetch('https://example.com/v1/runs', {
    method: 'POST',
    headers: { ...headers, authorization: 'Bearer wrong' },
    body,
  });
  expect(response.status).toBe(401);
});

test('the DISABLED kill switch 503s everything but health', async () => {
  const device = await newTestDevice();
  await registerDevice(device);
  const body = badJson(JSON.stringify(recordWith({ deviceId: device.deviceId })));
  const headers = await deviceHeaders(device, 'POST', '/v1/runs', body);

  const disabledEnv: Env = {
    DB: env.DB,
    BUCKET: env.BUCKET,
    APP_TOKEN: 'test-app-token',
    OPERATOR_TOKEN: 'test-operator-token',
    DISABLED: 'true',
  };
  const request = new Request('https://example.com/v1/runs', {
    method: 'POST',
    headers: { ...APP_AUTH, ...headers },
    body,
  });
  const response = await worker.fetch(request, disabledEnv, {} as ExecutionContext);
  expect(response.status).toBe(503);

  const health = await worker.fetch(
    new Request('https://example.com/v1/health'),
    disabledEnv,
    {} as ExecutionContext,
  );
  expect(health.status).toBe(200);
});
