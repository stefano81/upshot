/// The admin/data-plane audit trail (#119 SEC-119-05): export reads,
/// review reads, and the operator purge tombstone. The trail is
/// distinct from image_reviews — user erasure removes those rows,
/// but the audit survives it.

import { env, SELF } from 'cloudflare:test';
import { expect, test } from 'vitest';
import { sha256Hex } from '../src/auth';
import { quarantineKey } from '../src/runs';
import { contractRecord, recordWith } from './fixtures';
import {
  APP_AUTH,
  badJson,
  cleanJpeg,
  deviceHeaders,
  newTestDevice,
  OPERATOR_AUTH,
  postRun,
  registerDevice,
  type TestDevice,
} from './helpers';

async function seedRun(device: TestDevice, runId: string) {
  const bytes = cleanJpeg();
  const artifactHash = await sha256Hex(bytes);
  const record = recordWith({
    runId,
    deviceId: device.deviceId,
    photo: { ...contractRecord.photo, artifactHash },
  });
  expect((await postRun(record, device)).status).toBe(201);

  const path = `/v1/runs/${runId}/image`;
  const headers = await deviceHeaders(device, 'PUT', path, bytes);
  const response = await SELF.fetch(`https://example.com${path}`, {
    method: 'PUT',
    headers: { ...APP_AUTH, ...headers, 'content-type': 'image/jpeg' },
    body: bytes,
  });
  expect(response.status).toBe(201);
  return { record, bytes };
}

async function auditRows() {
  const { results } = await env.DB.prepare(
    'SELECT actor, action, target, detail FROM admin_audit ORDER BY id',
  ).all();
  return results as {
    actor: string;
    action: string;
    target: string | null;
    detail: string | null;
  }[];
}

test('export reads are audited with actor, action, and key', async () => {
  const device = await newTestDevice();
  await registerDevice(device);
  const runId = contractRecord.runId;
  await postRun(recordWith({ runId, deviceId: device.deviceId }), device);

  const list = await SELF.fetch('https://example.com/v1/admin/export/list?store=runs', {
    headers: OPERATOR_AUTH,
  });
  expect(list.status).toBe(200);
  const key = `runs/${device.deviceId}/${runId}.json`;
  const head = await SELF.fetch(
    `https://example.com/v1/admin/export/head?key=${encodeURIComponent(key)}`,
    { headers: OPERATOR_AUTH },
  );
  expect(head.status).toBe(200);
  const object = await SELF.fetch(
    `https://example.com/v1/admin/export/object?key=${encodeURIComponent(key)}`,
    { headers: OPERATOR_AUTH },
  );
  expect(object.status).toBe(200);

  expect(await auditRows()).toEqual([
    {
      actor: 'operator',
      action: 'export.list',
      target: 'runs',
      detail: '{"objects":1,"truncated":false}',
    },
    { actor: 'operator', action: 'export.head', target: key, detail: null },
    { actor: 'operator', action: 'export.object', target: key, detail: null },
  ]);
});

test('review reads are audited; a non-operator gets 403 and writes nothing', async () => {
  const minted = await SELF.fetch('https://example.com/v1/admin/admins', {
    method: 'POST',
    headers: OPERATOR_AUTH,
    body: JSON.stringify({ kind: 'token' }),
  });
  expect(minted.status).toBe(201);
  const { token } = (await minted.json()) as { token: string };

  const forbidden = await SELF.fetch('https://example.com/v1/admin/export/list?store=runs', {
    headers: { authorization: `Bearer ${token}` },
  });
  expect(forbidden.status).toBe(403);
  expect(await auditRows()).toEqual([]);

  const list = await SELF.fetch('https://example.com/v1/admin/review/list?source=quarantine', {
    headers: OPERATOR_AUTH,
  });
  expect(list.status).toBe(200);
  const history = await SELF.fetch('https://example.com/v1/admin/review/history', {
    headers: OPERATOR_AUTH,
  });
  expect(history.status).toBe(200);

  expect(await auditRows()).toEqual([
    {
      actor: 'operator',
      action: 'review.list',
      target: 'quarantine',
      detail: '{"objects":0,"truncated":false}',
    },
    { actor: 'operator', action: 'review.history', target: null, detail: null },
  ]);
});

test('operator purge writes a tombstone before the wipe, and it survives user erasure', async () => {
  const device = await newTestDevice();
  await registerDevice(device);
  const runId = '11111111-2222-3333-4444-555555555555';
  await seedRun(device, runId);

  // Approve through the real review path so image_reviews has a row.
  const approve = await SELF.fetch('https://example.com/v1/admin/review/approve', {
    method: 'POST',
    headers: { ...OPERATOR_AUTH, 'content-type': 'application/json' },
    body: JSON.stringify({ key: quarantineKey(device.deviceId, runId) }),
  });
  expect(approve.status).toBe(204);

  const purge = await SELF.fetch(`https://example.com/v1/admin/devices/${device.deviceId}/data`, {
    method: 'DELETE',
    headers: OPERATOR_AUTH,
  });
  expect(purge.status).toBe(200);

  const reviews = await env.DB.prepare(
    'SELECT COUNT(*) AS count FROM image_reviews WHERE device_id = ?',
  )
    .bind(device.deviceId)
    .first<{ count: number }>();
  expect(reviews?.count).toBe(0);

  const purgeRows = (await auditRows()).filter((row) => row.action === 'device.purge');
  expect(purgeRows.map((row) => JSON.parse(row.detail ?? '{}'))).toEqual([
    { phase: 'started' },
    { phase: 'completed', objectsDeleted: 2 },
  ]);
  for (const row of purgeRows) {
    expect(row.actor).toBe('operator');
    expect(row.target).toBe(device.deviceId);
  }

  // The device's own erasure removes image_reviews but not the
  // operator audit trail.
  const headers = await deviceHeaders(device, 'DELETE', '/v1/data', new Uint8Array());
  const erased = await SELF.fetch('https://example.com/v1/data', {
    method: 'DELETE',
    headers: { ...APP_AUTH, ...headers },
  });
  expect(erased.status).toBe(200);
  expect((await auditRows()).filter((row) => row.action === 'device.purge')).toHaveLength(2);
});
