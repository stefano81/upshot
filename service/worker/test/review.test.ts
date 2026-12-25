/// #122 — the corpus boundary: direct uploads land in quarantine,
/// export reads only approved corpus/ objects, and the operator-only
/// review surface promotes, rejects, and takes down artifacts with an
/// auditable decision trail.

import { env, SELF } from 'cloudflare:test';
import { expect, test } from 'vitest';
import { sha256Hex } from '../src/auth';
import { corpusKey, legacyImageKey, quarantineKey } from '../src/runs';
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

async function seedUpload(device: TestDevice, runId: string, jpeg: () => Uint8Array = cleanJpeg) {
  const bytes = jpeg();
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
  return { bytes, record, artifactHash };
}

function reviewList(source: 'quarantine' | 'legacy', auth: Record<string, string> = OPERATOR_AUTH) {
  return SELF.fetch(`https://example.com/v1/admin/review/list?source=${source}`, {
    headers: auth,
  });
}

function reviewObject(key: string) {
  return SELF.fetch(`https://example.com/v1/admin/review/object?key=${encodeURIComponent(key)}`, {
    headers: OPERATOR_AUTH,
  });
}

function decide(
  action: 'approve' | 'reject',
  key: string,
  reason?: string,
  auth: Record<string, string> = OPERATOR_AUTH,
) {
  return SELF.fetch(`https://example.com/v1/admin/review/${action}`, {
    method: 'POST',
    headers: { ...auth, 'content-type': 'application/json' },
    body: JSON.stringify({ key, ...(reason === undefined ? {} : { reason }) }),
  });
}

function exportList(store = 'corpus') {
  return SELF.fetch(`https://example.com/v1/admin/export/list?store=${store}`, {
    headers: OPERATOR_AUTH,
  });
}

function exportObject(key: string) {
  return SELF.fetch(`https://example.com/v1/admin/export/object?key=${encodeURIComponent(key)}`, {
    headers: OPERATOR_AUTH,
  });
}

async function reviewRows(deviceId: string, runId: string) {
  const { results } = await env.DB.prepare(
    `SELECT decision, source, reason, artifact_sha256 FROM image_reviews
     WHERE device_id = ? AND run_id = ? ORDER BY decided_at, rowid`,
  )
    .bind(deviceId, runId)
    .run();
  return results;
}

test('a direct upload lands in quarantine and is absent from export', async () => {
  const device = await newTestDevice();
  await registerDevice(device);
  const runId = '11111111-2222-3333-4444-555555555555';
  await seedUpload(device, runId);

  expect(await env.BUCKET.head(quarantineKey(device.deviceId, runId))).not.toBeNull();
  expect(await env.BUCKET.head(corpusKey(device.deviceId, runId))).toBeNull();

  const page = (await (await exportList()).json()) as { objects: { key: string }[] };
  expect(page.objects.map((object) => object.key)).not.toContain(corpusKey(device.deviceId, runId));
  expect((await exportObject(corpusKey(device.deviceId, runId))).status).toBe(404);
});

test('the review surface is operator-only', async () => {
  const device = await newTestDevice();
  await registerDevice(device);
  const runId = '11111111-2222-3333-4444-666666666666';
  await seedUpload(device, runId);

  expect((await reviewList('quarantine', {})).status).toBe(401);
  expect((await reviewList('quarantine', APP_AUTH)).status).toBe(401);

  const minted = await SELF.fetch('https://example.com/v1/admin/admins', {
    method: 'POST',
    headers: OPERATOR_AUTH,
    body: JSON.stringify({ kind: 'token' }),
  });
  expect(minted.status).toBe(201);
  const adminToken = ((await minted.json()) as { token: string }).token;
  expect((await reviewList('quarantine', { authorization: `Bearer ${adminToken}` })).status).toBe(
    403,
  );

  const response = await reviewList('quarantine');
  expect(response.status).toBe(200);
  const page = (await response.json()) as { objects: { key: string }[] };
  expect(page.objects.map((object) => object.key)).toContain(quarantineKey(device.deviceId, runId));
});

test('review object serves the pending bytes and rejects foreign key shapes', async () => {
  const device = await newTestDevice();
  await registerDevice(device);
  const runId = '11111111-2222-3333-4444-777777777777';
  const { bytes } = await seedUpload(device, runId);

  const response = await reviewObject(quarantineKey(device.deviceId, runId));
  expect(response.status).toBe(200);
  expect(response.headers.get('content-type')).toBe('image/jpeg');
  expect(new Uint8Array(await response.arrayBuffer())).toEqual(bytes);

  expect((await reviewObject(`imgs/${device.deviceId}/${runId}.jpg`)).status).toBe(404);
  expect((await reviewObject('../etc/passwd')).status).toBe(400);
});

test('approval promotes the exact bytes into the corpus and audits once', async () => {
  const device = await newTestDevice();
  await registerDevice(device);
  const runId = '11111111-2222-3333-4444-888888888888';
  const { bytes, artifactHash } = await seedUpload(device, runId);
  const key = quarantineKey(device.deviceId, runId);

  expect((await decide('approve', key)).status).toBe(204);
  expect(await env.BUCKET.head(key)).toBeNull();
  const corpus = await env.BUCKET.get(corpusKey(device.deviceId, runId));
  expect(corpus).not.toBeNull();
  expect(new Uint8Array(await corpus!.arrayBuffer())).toEqual(bytes);
  expect(corpus!.customMetadata?.sha256).toBe(artifactHash);

  const page = (await (await exportList()).json()) as { objects: { key: string }[] };
  expect(page.objects.map((object) => object.key)).toContain(corpusKey(device.deviceId, runId));
  expect(
    new Uint8Array(await (await exportObject(corpusKey(device.deviceId, runId))).arrayBuffer()),
  ).toEqual(bytes);

  // A retry is idempotent and does not duplicate the audit row.
  expect((await decide('approve', key)).status).toBe(204);
  const rows = await reviewRows(device.deviceId, runId);
  expect(rows).toHaveLength(1);
  expect(rows[0]).toMatchObject({ decision: 'approved', source: 'quarantine' });
});

test('approval refuses bytes that no longer match the record hash', async () => {
  const device = await newTestDevice();
  await registerDevice(device);
  const runId = '11111111-2222-3333-4444-999999999999';
  const { artifactHash } = await seedUpload(device, runId);
  const key = quarantineKey(device.deviceId, runId);

  // Bucket drift: the metadata still claims the record's hash, but
  // the bytes are not the artifact the record describes.
  await env.BUCKET.put(key, new Uint8Array([1, 2, 3]), {
    customMetadata: { sha256: artifactHash },
  });
  expect((await decide('approve', key)).status).toBe(409);
  expect(await env.BUCKET.head(corpusKey(device.deviceId, runId))).toBeNull();
  expect(await reviewRows(device.deviceId, runId)).toHaveLength(0);
});

test('rejection deletes the pending artifact and records the reason', async () => {
  const device = await newTestDevice();
  await registerDevice(device);
  const runId = '22222222-3333-4444-5555-666666666666';
  await seedUpload(device, runId);
  const key = quarantineKey(device.deviceId, runId);

  expect((await decide('reject', key, 'not a target')).status).toBe(204);
  expect(await env.BUCKET.head(key)).toBeNull();
  expect((await decide('reject', key, 'not a target')).status).toBe(204);

  const rows = await reviewRows(device.deviceId, runId);
  expect(rows).toHaveLength(1);
  expect(rows[0]).toMatchObject({
    decision: 'rejected',
    source: 'quarantine',
    reason: 'not a target',
  });
});

test('rejection refuses a source whose metadata hash disagrees with the record', async () => {
  const device = await newTestDevice();
  await registerDevice(device);
  const runId = '44444444-5555-6666-7777-888888888888';
  await seedUpload(device, runId);

  // The record is replaced after the image upload; the source bytes
  // are still the artifact the original record described.
  const record = recordWith({
    runId,
    deviceId: device.deviceId,
    photo: { ...contractRecord.photo, artifactHash: 'f'.repeat(64) },
  });
  expect((await postRun(record, device)).status).toBe(201);

  const key = quarantineKey(device.deviceId, runId);
  const response = await decide('reject', key, 'mismatch');
  expect(response.status).toBe(409);
  expect(await env.BUCKET.head(key)).not.toBeNull(); // not deleted
  expect(await reviewRows(device.deviceId, runId)).toHaveLength(0);
});

test('legacy approval sanitizes JPEG metadata before it becomes corpus', async () => {
  const device = await newTestDevice();
  await registerDevice(device);
  const runId = '55555555-6666-7777-8888-999999999999';
  const bytes = exifJpeg();
  expect(containsMarker(bytes, 0xe1)).toBe(true); // the fixture carries APP1
  const artifactHash = await sha256Hex(bytes);
  const record = recordWith({
    runId,
    deviceId: device.deviceId,
    photo: { ...contractRecord.photo, artifactHash },
  });
  expect((await postRun(record, device)).status).toBe(201);

  const legacy = legacyImageKey(device.deviceId, runId);
  await env.BUCKET.put(legacy, bytes, { customMetadata: { sha256: artifactHash } });
  expect((await decide('approve', legacy)).status).toBe(204);

  const corpus = await env.BUCKET.get(corpusKey(device.deviceId, runId));
  expect(corpus).not.toBeNull();
  const stored = new Uint8Array(await (corpus as R2ObjectBody).arrayBuffer());
  expect(containsMarker(stored, 0xe1)).toBe(false); // EXIF/GPS gone
  expect(corpus?.customMetadata?.stripped).toBe('true');
  expect(corpus?.customMetadata?.sha256).toBe(artifactHash); // join intact
});

test('rejecting the corpus key is the takedown path', async () => {
  const device = await newTestDevice();
  await registerDevice(device);
  const runId = '33333333-4444-5555-6666-777777777777';
  await seedUpload(device, runId);
  const quarantine = quarantineKey(device.deviceId, runId);
  const corpus = corpusKey(device.deviceId, runId);
  expect((await decide('approve', quarantine)).status).toBe(204);

  expect((await decide('reject', corpus, 'non-target content')).status).toBe(204);
  expect(await env.BUCKET.head(corpus)).toBeNull();
  expect((await exportObject(corpus)).status).toBe(404);

  const rows = await reviewRows(device.deviceId, runId);
  expect(rows.map((row) => row.decision)).toEqual(['approved', 'rejected']);
  expect(rows[1]).toMatchObject({ source: 'corpus', reason: 'non-target content' });

  // A later re-upload and re-approval appends a new event rather
  // than being swallowed by the earlier approval.
  await seedUpload(device, runId);
  expect((await decide('approve', quarantine)).status).toBe(204);
  const after = await reviewRows(device.deviceId, runId);
  expect(after.map((row) => row.decision)).toEqual(['approved', 'rejected', 'approved']);
});

test('legacy imgs/ objects are reviewable but never exported directly', async () => {
  const device = await newTestDevice();
  await registerDevice(device);
  const runId = '44444444-5555-6666-7777-888888888888';
  const bytes = cleanJpeg();
  const artifactHash = await sha256Hex(bytes);
  const record = recordWith({
    runId,
    deviceId: device.deviceId,
    photo: { ...contractRecord.photo, artifactHash },
  });
  expect((await postRun(record, device)).status).toBe(201);
  const legacy = legacyImageKey(device.deviceId, runId);
  await env.BUCKET.put(legacy, bytes, { customMetadata: { sha256: artifactHash } });

  // The legacy prefix is not the corpus.
  const before = (await (await exportList()).json()) as { objects: { key: string }[] };
  expect(before.objects.map((object) => object.key)).not.toContain(legacy);
  expect((await exportObject(legacy)).status).toBe(400);

  const page = (await (await reviewList('legacy')).json()) as { objects: { key: string }[] };
  expect(page.objects.map((object) => object.key)).toContain(legacy);

  expect((await decide('approve', legacy)).status).toBe(204);
  expect(await env.BUCKET.head(legacy)).toBeNull();
  expect(await env.BUCKET.head(corpusKey(device.deviceId, runId))).not.toBeNull();
  const rows = await reviewRows(device.deviceId, runId);
  expect(rows[0]).toMatchObject({ decision: 'approved', source: 'legacy' });
});

test('review history filters by device and run', async () => {
  const device = await newTestDevice();
  await registerDevice(device);
  const runId = '55555555-6666-7777-8888-999999999999';
  await seedUpload(device, runId);
  expect((await decide('approve', quarantineKey(device.deviceId, runId))).status).toBe(204);

  const response = await SELF.fetch(
    `https://example.com/v1/admin/review/history?deviceId=${device.deviceId}&runId=${runId}`,
    { headers: OPERATOR_AUTH },
  );
  expect(response.status).toBe(200);
  const history = (await response.json()) as { reviews: { decision: string }[] };
  expect(history.reviews).toHaveLength(1);
  expect(history.reviews[0].decision).toBe('approved');

  const bad = await SELF.fetch('https://example.com/v1/admin/review/history?deviceId=not-hex', {
    headers: OPERATOR_AUTH,
  });
  expect(bad.status).toBe(400);
});
