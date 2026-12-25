/// The export's pure logic (#108): key shapes, verification
/// verdicts, status rules, manifest determinism. These run under
/// workerd but touch no stack — exactly the code the operator's
/// Node script executes, which is why it lives importable from
/// both sides.

import { expect, test } from 'vitest';
import { sha256Hex } from '../src/auth';
import {
  buildManifest,
  corpusExpiry,
  expiringBy,
  joinKey,
  parseExportKey,
  parseRecordForJoin,
  runStatus,
  verifyImageJoin,
  verifyLocalRun,
  verifyStoredBytes,
  type ManifestEntry,
  type ObjectMetadata,
} from '../src/export-verify';

const DEVICE = '0123456789abcdef0123456789abcdef';
const RUN = '0f1e2d3c-4b5a-6978-8796-a5b4c3d2e1f0';

function metadata(overrides: Partial<ObjectMetadata> = {}): ObjectMetadata {
  return {
    size: 100,
    uploaded: '2026-12-20T10:00:00Z',
    sha256: 'a'.repeat(64),
    ...overrides,
  };
}

test('parseExportKey: exactly the two shapes the app can write', () => {
  expect(parseExportKey(`runs/${DEVICE}/${RUN}.json`)).toEqual({
    store: 'runs',
    deviceId: DEVICE,
    runId: RUN,
  });
  expect(parseExportKey(`corpus/${DEVICE}/${RUN}.jpg`)).toEqual({
    store: 'corpus',
    deviceId: DEVICE,
    runId: RUN,
  });
  for (const key of [
    `runs/${DEVICE}/${RUN}.jpg`, // wrong extension
    `corpus/${DEVICE}/${RUN}.json`,
    `runs/${DEVICE.slice(1)}/${RUN}.json`, // 31-hex device id
    `runs/${DEVICE.toUpperCase()}/${RUN}.json`,
    `runs/${DEVICE}/notauuid.json`,
    `runs/${RUN}.json`, // missing device segment
    `../runs/${DEVICE}/${RUN}.json`,
    `runs/${DEVICE}/${RUN}.json/../..`,
    '',
  ]) {
    expect(parseExportKey(key), key).toBeNull();
  }
});

test('verifyStoredBytes: verbatim objects must hash to customMetadata', async () => {
  const bytes = new TextEncoder().encode('record body');
  const hash = await sha256Hex(bytes);
  expect(await verifyStoredBytes(bytes, metadata({ sha256: hash }))).toBe(true);
  expect(
    await verifyStoredBytes(new TextEncoder().encode('tampered'), metadata({ sha256: hash })),
  ).toBe(false);
  // No hash recorded: nothing to verify against.
  expect(await verifyStoredBytes(bytes, metadata({ sha256: undefined }))).toBe(false);
});

test('parseRecordForJoin: the record must agree with its key', () => {
  const parts = { store: 'runs' as const, deviceId: DEVICE, runId: RUN };
  const good = parseRecordForJoin(
    { runId: RUN, deviceId: DEVICE, photo: { artifactHash: 'b'.repeat(64) } },
    parts,
  );
  expect(good.ok).toBe(true);
  if (good.ok) expect(good.record.artifactHash).toBe('b'.repeat(64));

  // runId disagreement — the object is not what its key claims.
  expect(parseRecordForJoin({ runId: '11111111-2222-3333-4444-555555555555' }, parts)).toEqual({
    ok: false,
    reason: 'record runId does not match its object key',
  });
  // deviceId disagreement, when the record carries one.
  expect(
    parseRecordForJoin({ runId: RUN, deviceId: 'ffffffffffffffffffffffffffffffff' }, parts),
  ).toEqual({ ok: false, reason: 'record deviceId does not match its object key' });
  // A record without deviceId joins fine (M2 fills it; older
  // records may lack it).
  const noDevice = parseRecordForJoin({ runId: RUN }, parts);
  expect(noDevice.ok).toBe(true);
  // artifactHash, when present, must be a string.
  expect(parseRecordForJoin({ runId: RUN, photo: { artifactHash: 42 } }, parts)).toEqual({
    ok: false,
    reason: 'record photo.artifactHash is not a string',
  });
  expect(parseRecordForJoin(null, parts)).toEqual({
    ok: false,
    reason: 'record is not a JSON object',
  });
});

test('verifyImageJoin: the received-bytes hash the record describes', () => {
  const record = { runId: RUN, artifactHash: 'c'.repeat(64) };
  expect(verifyImageJoin(metadata({ sha256: 'c'.repeat(64) }), record)).toBe(true);
  expect(verifyImageJoin(metadata({ sha256: 'd'.repeat(64) }), record)).toBe(false);
  // Nothing to join on.
  expect(verifyImageJoin(metadata({ sha256: undefined }), record)).toBe(false);
  expect(verifyImageJoin(metadata({ sha256: 'c'.repeat(64) }), { runId: RUN })).toBe(false);
});

test('runStatus: the export statuses, by rule', () => {
  expect(
    runStatus({
      recordVerified: true,
      imagePresent: true,
      imageBytesVerified: true,
      joinVerified: true,
    }),
  ).toBe('complete');
  // No image object: records-only (lifecycle or never uploaded).
  expect(
    runStatus({
      recordVerified: true,
      imagePresent: false,
      imageBytesVerified: true,
      joinVerified: true,
    }),
  ).toBe('records-only');
  // Image bytes or join failed: quarantined.
  expect(
    runStatus({
      recordVerified: true,
      imagePresent: true,
      imageBytesVerified: false,
      joinVerified: true,
    }),
  ).toBe('quarantined');
  expect(
    runStatus({
      recordVerified: true,
      imagePresent: true,
      imageBytesVerified: true,
      joinVerified: false,
    }),
  ).toBe('quarantined');
  // The record itself failed: quarantined regardless of the image.
  expect(
    runStatus({
      recordVerified: false,
      imagePresent: true,
      imageBytesVerified: true,
      joinVerified: true,
    }),
  ).toBe('quarantined');
});

function entry(deviceId: string, runId: string): ManifestEntry {
  return {
    deviceId,
    runId,
    status: 'complete',
    record: `records/${deviceId}/${runId}.json`,
    recordSha256: 'a'.repeat(64),
    recordUploaded: '2026-12-20T10:00:00Z',
    image: `images/${deviceId}/${runId}.jpg`,
    imageSha256: 'b'.repeat(64),
    imageStoredSha256: 'b'.repeat(64),
    imageStripped: false,
    imageUploaded: '2026-12-20T10:00:01Z',
  };
}

test('buildManifest: deterministic ordering, stable for diffs', () => {
  const manifest = buildManifest(
    '2026-12-23T08:00:00Z',
    'https://example.com',
    [
      entry(DEVICE, '11111111-2222-3333-4444-555555555555'),
      entry('ffffffffffffffffffffffffffffffff', '00000000-0000-0000-0000-000000000000'),
      entry(DEVICE, '00000000-0000-0000-0000-000000000000'),
    ],
    [
      { key: 'corpus/b/key.jpg', uploaded: '2026-12-20T10:00:00Z', note: 'no record object' },
      { key: 'corpus/a/key.jpg', uploaded: '2026-12-20T10:00:00Z', note: 'no record object' },
    ],
  );
  expect(manifest.runs.map((r) => `${r.deviceId}/${r.runId}`)).toEqual([
    `${DEVICE}/00000000-0000-0000-0000-000000000000`,
    `${DEVICE}/11111111-2222-3333-4444-555555555555`,
    'ffffffffffffffffffffffffffffffff/00000000-0000-0000-0000-000000000000',
  ]);
  expect(manifest.orphanedImages.map((o) => o.key)).toEqual([
    'corpus/a/key.jpg',
    'corpus/b/key.jpg',
  ]);
  expect(manifest.endpoint).toBe('https://example.com');

  // joinKey is the pair the manifest sorts by.
  expect(joinKey(DEVICE, RUN)).toBe(`${DEVICE}/${RUN}`);
});

test('corpusExpiry/expiringBy: the 90-day corpus lifecycle clock', () => {
  expect(corpusExpiry('2026-01-01T00:00:00.000Z').toISOString()).toBe('2026-04-01T00:00:00.000Z');
  const images = [
    { uploaded: '2026-01-01T00:00:00.000Z' },
    { uploaded: '2026-02-01T00:00:00.000Z' },
  ];
  // The boundary is inclusive: an export on the expiry date races
  // the lifecycle sweep and counts as too late.
  expect(expiringBy(images, new Date('2026-04-01T00:00:00.000Z'))).toBe(1);
  expect(expiringBy(images, new Date('2026-03-31T23:59:59.000Z'))).toBe(0);
  expect(expiringBy(images, new Date('2026-05-02T00:00:00.000Z'))).toBe(2);
  // A malformed timestamp is skipped, never silently expired.
  expect(expiringBy([{ uploaded: 'not-a-date' }], new Date('2027-01-01T00:00:00Z'))).toBe(0);
});

async function localRun(overrides: Partial<ManifestEntry> = {}) {
  const imageBytes = new TextEncoder().encode('stored image bytes');
  const imageSha256 = await sha256Hex(imageBytes);
  const recordBytes = new TextEncoder().encode(
    JSON.stringify({ runId: RUN, deviceId: DEVICE, photo: { artifactHash: imageSha256 } }),
  );
  const entry: ManifestEntry = {
    deviceId: DEVICE,
    runId: RUN,
    status: 'complete',
    record: `records/${DEVICE}/${RUN}.json`,
    recordSha256: await sha256Hex(recordBytes),
    recordUploaded: '2026-12-20T10:00:00Z',
    image: `images/${DEVICE}/${RUN}.jpg`,
    imageSha256,
    imageStoredSha256: imageSha256,
    imageStripped: false,
    imageUploaded: '2026-12-20T10:00:01Z',
    ...overrides,
  };
  return { entry, recordBytes, imageBytes };
}

test('verifyLocalRun: a complete run re-verifies from local bytes alone', async () => {
  const { entry, recordBytes, imageBytes } = await localRun();
  const check = await verifyLocalRun(entry, recordBytes, imageBytes);
  expect(check).toMatchObject({
    recordPresent: true,
    recordHashOk: true,
    recordJoinOk: true,
    imageExpected: true,
    imagePresent: true,
    imageHashOk: true,
    imageBytesVerified: true,
    joinVerified: true,
    status: 'complete',
    statusMatches: true,
  });
});

test('verifyLocalRun: altered record bytes are caught', async () => {
  const { entry, imageBytes } = await localRun();
  const tampered = new TextEncoder().encode('{"runId":"tampered"}');
  const check = await verifyLocalRun(entry, tampered, imageBytes);
  expect(check.recordHashOk).toBe(false);
  expect(check.status).toBe('quarantined');
  expect(check.statusMatches).toBe(false);
});

test('verifyLocalRun: a missing image is caught', async () => {
  const { entry, recordBytes } = await localRun();
  const check = await verifyLocalRun(entry, recordBytes, null);
  expect(check.imageExpected).toBe(true);
  expect(check.imagePresent).toBe(false);
  expect(check.imageHashOk).toBe(false);
  expect(check.status).toBe('quarantined');
  expect(check.statusMatches).toBe(false);
});

test('verifyLocalRun: non-stripped image bytes must hash to their record', async () => {
  const { entry, recordBytes } = await localRun();
  const tampered = new TextEncoder().encode('different image bytes');
  const check = await verifyLocalRun(entry, recordBytes, tampered);
  expect(check.imageHashOk).toBe(false);
  expect(check.imageBytesVerified).toBe(false);
  expect(check.status).toBe('quarantined');
  expect(check.statusMatches).toBe(false);
});

test('verifyLocalRun: a stripped image verifies by join, not stored bytes', async () => {
  // The stored bytes were rewritten server-side, so their hash is
  // not the received-bytes hash the record describes — expected.
  const stored = new TextEncoder().encode('stripped image bytes');
  const receivedHash = 'e'.repeat(64);
  const recordBytes = new TextEncoder().encode(
    JSON.stringify({ runId: RUN, deviceId: DEVICE, photo: { artifactHash: receivedHash } }),
  );
  const { entry } = await localRun({
    recordSha256: await sha256Hex(recordBytes),
    imageSha256: receivedHash,
    imageStoredSha256: await sha256Hex(stored),
    imageStripped: true,
  });
  const check = await verifyLocalRun(entry, recordBytes, stored);
  expect(check.imageBytesVerified).toBe(true);
  expect(check.joinVerified).toBe(true);
  expect(check.imageHashOk).toBe(true);
  expect(check.status).toBe('complete');
  expect(check.statusMatches).toBe(true);
});

test('verifyLocalRun: an image that does not join its record is caught', async () => {
  const { entry, recordBytes, imageBytes } = await localRun({
    imageSha256: 'f'.repeat(64),
  });
  const check = await verifyLocalRun(entry, recordBytes, imageBytes);
  expect(check.joinVerified).toBe(false);
  expect(check.status).toBe('quarantined');
  expect(check.statusMatches).toBe(false);
});

test('verifyLocalRun: a records-only entry re-verifies with no image file', async () => {
  const recordBytes = new TextEncoder().encode(JSON.stringify({ runId: RUN, deviceId: DEVICE }));
  const { entry } = await localRun({
    status: 'records-only',
    recordSha256: await sha256Hex(recordBytes),
    image: null,
    imageSha256: null,
    imageStoredSha256: null,
    imageUploaded: null,
  });
  const check = await verifyLocalRun(entry, recordBytes, null);
  expect(check.imageExpected).toBe(false);
  expect(check.status).toBe('records-only');
  expect(check.statusMatches).toBe(true);
});
