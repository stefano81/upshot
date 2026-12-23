/// GET /v1/admin/export/* — M4's export half (#108): the operator's
/// corpus retrieval. The listing index (R2 lists carry no
/// customMetadata — the head/object endpoints are its source),
/// pagination, object bytes with metadata headers, shape-validated
/// keys, and the admin surface's auth (the operator bearer — the
/// other two credentials are requireAdmin's business, covered in
/// admin.test).

import { SELF } from 'cloudflare:test';
import { expect, test } from 'vitest';
import { sha256Hex } from '../src/auth';
import { corpusKey, quarantineKey } from '../src/runs';
import { contractRecord, recordWith } from './fixtures';
import {
  APP_AUTH,
  badJson,
  cleanJpeg,
  deviceHeaders,
  exifJpeg,
  newTestDevice,
  OPERATOR_AUTH,
  postRun,
  registerDevice,
  type TestDevice,
} from './helpers';

/** One seeded run: a record plus its hash-verified image, through
 *  the real upload doors (signature, zod, sanitization) — so the
 *  export tests read what production wrote, not a hand-seeded
 *  approximation. */
async function seedRun(device: TestDevice, runId: string, jpeg: () => Uint8Array = cleanJpeg) {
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

  // #122: an upload is quarantined; the export corpus only sees it
  // after the operator approves it.
  const approve = await SELF.fetch('https://example.com/v1/admin/review/approve', {
    method: 'POST',
    headers: { ...OPERATOR_AUTH, 'content-type': 'application/json' },
    body: JSON.stringify({ key: quarantineKey(device.deviceId, runId) }),
  });
  expect(approve.status).toBe(204);
  return { record, recordBytes: badJson(JSON.stringify(record)), bytes };
}

function list(store: string, extra = '') {
  return SELF.fetch(`https://example.com/v1/admin/export/list?store=${store}${extra}`, {
    headers: OPERATOR_AUTH,
  });
}

function head(key: string) {
  const url = `https://example.com/v1/admin/export/head?key=${encodeURIComponent(key)}`;
  return SELF.fetch(url, { headers: OPERATOR_AUTH });
}

function object(key: string) {
  const url = `https://example.com/v1/admin/export/object?key=${encodeURIComponent(key)}`;
  return SELF.fetch(url, { headers: OPERATOR_AUTH });
}

test('lists the store index: key, size, uploaded', async () => {
  const device = await newTestDevice();
  await registerDevice(device);
  const { record, recordBytes } = await seedRun(device, contractRecord.runId);

  const response = await list('runs');
  expect(response.status).toBe(200);
  const page = (await response.json()) as {
    objects: { key: string; size: number; uploaded: string }[];
    cursor: string | null;
  };
  const entry = page.objects.find((o) => o.key === `runs/${device.deviceId}/${record.runId}.json`);
  expect(entry).toBeDefined();
  expect(entry?.uploaded).toMatch(/^\d{4}-\d{2}-\d{2}T/);
  expect(entry?.size).toBe(recordBytes.byteLength);
});

test('the store is enum-constrained: anything else is a 400', async () => {
  expect((await list('corpus')).status).toBe(200);
  // The pre-#122 name remains a compatibility alias for the
  // approved corpus, never for the legacy imgs/ prefix.
  expect((await list('imgs')).status).toBe(200);
  expect((await list('bogus')).status).toBe(400);
  expect((await list('runs/../../etc')).status).toBe(400);
});

test('pagination round-trips through the cursor', async () => {
  const device = await newTestDevice();
  await registerDevice(device);
  const ids = [
    '11111111-2222-3333-4444-555555555555',
    '11111111-2222-3333-4444-666666666666',
    '11111111-2222-3333-4444-777777777777',
  ];
  for (const runId of ids) {
    await seedRun(device, runId);
  }

  const seen: string[] = [];
  let cursor: string | null = null;
  do {
    const response = await list('runs', cursor === null ? '&limit=2' : `&limit=2&cursor=${cursor}`);
    expect(response.status).toBe(200);
    const page = (await response.json()) as {
      objects: { key: string }[];
      cursor: string | null;
    };
    seen.push(...page.objects.map((o) => o.key));
    cursor = page.cursor;
    expect(seen.length).toBeLessThanOrEqual(ids.length);
  } while (cursor !== null);

  expect(seen).toHaveLength(ids.length);
  expect(new Set(seen).size).toBe(ids.length);
});

test('head answers the metadata the listing cannot: the customMetadata hash', async () => {
  const device = await newTestDevice();
  await registerDevice(device);
  const { record, recordBytes } = await seedRun(device, contractRecord.runId);

  const response = await head(`runs/${device.deviceId}/${record.runId}.json`);
  expect(response.status).toBe(200);
  const metadata = (await response.json()) as {
    key: string;
    size: number;
    uploaded: string;
    sha256?: string;
  };
  expect(metadata.key).toBe(`runs/${device.deviceId}/${record.runId}.json`);
  expect(metadata.sha256).toBe(await sha256Hex(recordBytes));
});

test('serves record bytes with the metadata headers', async () => {
  const device = await newTestDevice();
  await registerDevice(device);
  const { record, recordBytes } = await seedRun(device, contractRecord.runId);

  const response = await object(`runs/${device.deviceId}/${record.runId}.json`);
  expect(response.status).toBe(200);
  expect(response.headers.get('content-type')).toBe('application/json');
  expect(response.headers.get('x-r2-sha256')).toBe(await sha256Hex(recordBytes));
  expect(response.headers.get('x-r2-uploaded')).toMatch(/^\d{4}-\d{2}-\d{2}T/);
  expect(new Uint8Array(await response.arrayBuffer())).toEqual(recordBytes);
});

test('serves image bytes; EXIF-stripped objects say so', async () => {
  const device = await newTestDevice();
  await registerDevice(device);
  // A clean JPEG: the sanitizer is a no-op, stored === received.
  const clean = await seedRun(device, contractRecord.runId, cleanJpeg);
  const cleanResponse = await object(corpusKey(device.deviceId, contractRecord.runId));
  expect(cleanResponse.status).toBe(200);
  expect(cleanResponse.headers.get('content-type')).toBe('image/jpeg');
  expect(cleanResponse.headers.get('x-r2-stripped')).toBeNull();
  expect(new Uint8Array(await cleanResponse.arrayBuffer())).toEqual(clean.bytes);

  // An EXIF-carrying JPEG: ingress stripped it server-side, so the
  // stored bytes differ from what the record hashed — the header
  // carries the received-bytes hash, and `stripped` explains the
  // difference. Exactly the case #108's verifier expects.
  const runId = '11111111-2222-3333-4444-888888888888';
  const exif = await seedRun(device, runId, exifJpeg);
  const exifResponse = await object(corpusKey(device.deviceId, runId));
  expect(exifResponse.status).toBe(200);
  expect(exifResponse.headers.get('x-r2-stripped')).toBe('true');
  expect(exifResponse.headers.get('x-r2-sha256')).toBe(await sha256Hex(exif.bytes));
  const stored = new Uint8Array(await exifResponse.arrayBuffer());
  expect(stored.byteLength).toBeGreaterThan(0);
  // Stripped stored bytes cannot equal the received bytes (the
  // APP1 segment is gone) — the one legitimate stored ≠ hash case.
  expect(stored).not.toEqual(exif.bytes);
});

test('object and head keys are shape-validated: only what the app can write', async () => {
  for (const key of [
    'runs/short/0f1e2d3c-4b5a-6978-8796-a5b4c3d2e1f0.json',
    'corpus/0123456789abcdef0123456789abcdef/notauuid.jpg',
    'imgs/0123456789abcdef0123456789abcdef/0f1e2d3c-4b5a-6978-8796-a5b4c3d2e1f0.jpg', // legacy is not exportable
    'runs/0123456789abcdef0123456789abcdef/0f1e2d3c-4b5a-6978-8796-a5b4c3d2e1f0.jpg',
    '../etc/passwd',
    'other/0123456789abcdef0123456789abcdef/0f1e2d3c-4b5a-6978-8796-a5b4c3d2e1f0.json',
  ]) {
    expect((await object(key)).status, key).toBe(400);
    expect((await head(key)).status, key).toBe(400);
  }
  const absent = 'runs/0123456789abcdef0123456789abcdef/0f1e2d3c-4b5a-6978-8796-a5b4c3d2e1f0.json';
  expect((await object(absent)).status).toBe(404);
  expect((await head(absent)).status).toBe(404);
});

test('the export surface is admin-only', async () => {
  const noAuth = await SELF.fetch('https://example.com/v1/admin/export/list?store=runs');
  expect(noAuth.status).toBe(401);
  const appToken = await SELF.fetch('https://example.com/v1/admin/export/list?store=runs', {
    headers: APP_AUTH,
  });
  expect(appToken.status).toBe(401);
});

test('the export surface is operator-only: admins and promoted devices get 403', async () => {
  const device = await newTestDevice();
  await registerDevice(device);

  // A token admin, minted through the real door.
  const minted = await SELF.fetch('https://example.com/v1/admin/admins', {
    method: 'POST',
    headers: OPERATOR_AUTH,
    body: JSON.stringify({ kind: 'token' }),
  });
  expect(minted.status).toBe(201);
  const adminToken = ((await minted.json()) as { token: string }).token;
  const tokenAdmin = await SELF.fetch('https://example.com/v1/admin/export/list?store=runs', {
    headers: { authorization: `Bearer ${adminToken}` },
  });
  expect(tokenAdmin.status).toBe(403);

  // A promoted device — signature plus promotion secret, the full
  // two factors — passes requireAdmin and still cannot read the
  // corpus: the export is the operator's alone (the corpus is every
  // device's photos and records, a broader read than the
  // enrollment-bounded admin remit).
  const promoted = await SELF.fetch('https://example.com/v1/admin/admins', {
    method: 'POST',
    headers: OPERATOR_AUTH,
    body: JSON.stringify({ kind: 'device', deviceId: device.deviceId }),
  });
  expect(promoted.status).toBe(201);
  const { secret } = (await promoted.json()) as { adminId: string; secret: string };
  // The signature covers the pathname; the query stays unsigned.
  const headers = await deviceHeaders(
    device,
    'GET',
    '/v1/admin/export/list',
    new Uint8Array(0),
    undefined,
    secret,
  );
  const deviceAdmin = await SELF.fetch('https://example.com/v1/admin/export/list?store=runs', {
    headers,
  });
  expect(deviceAdmin.status).toBe(403);

  // The operator reads it fine.
  expect((await list('runs')).status).toBe(200);
});
