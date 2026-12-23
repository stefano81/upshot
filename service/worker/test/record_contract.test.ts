/// The contract: src/record.ts (canonical) must stay in lockstep
/// with the checked-in service/schema/run-record.v1.json, and must
/// accept what the Dart side produces (M0 shape) and the doc's
/// example (M2 shape).

import { expect, inject, test } from 'vitest';
import { z } from 'zod';
import { runRecordSchema } from '../src/record';
import { contractRecord, recordWith } from './fixtures';

test('the doc example record validates against the zod schema', () => {
  const parsed = runRecordSchema.safeParse(contractRecord);
  expect(parsed.success).toBe(true);
});

test('an M0-shaped sidecar record validates (no deviceId, no artifact, pending outcome)', () => {
  const m0 = recordWith({
    deviceId: undefined,
    appVersion: undefined,
  });
  delete m0.deviceId;
  delete m0.appVersion;
  delete m0.photo.artifactHash;
  delete m0.photo.artifactWidth;
  delete m0.photo.artifactHeight;
  delete m0.photo.artifactBytes;
  m0.candidates[3].outcome = 'pending';
  m0.recordedAt = '2026-12-16T18:03:11.123456Z'; // Dart toIso8601String()

  const parsed = runRecordSchema.safeParse(m0);
  expect(parsed.success).toBe(true);
});

test('free-practice context accepts null or absent arrowsPerEnd', () => {
  const nullCount = recordWith({});
  nullCount.context.arrowsPerEnd = null;
  expect(runRecordSchema.safeParse(nullCount).success).toBe(true);

  const absent = recordWith({});
  delete absent.context.arrowsPerEnd;
  expect(runRecordSchema.safeParse(absent).success).toBe(true);
});

test('manual calibration with four taps validates', () => {
  const record = recordWith({
    calibration: {
      mode: 'manual',
      taps: [
        [512.0, 40.5],
        [980.0, 512.0],
        [512.0, 984.5],
        [44.0, 512.0],
      ],
      homography: [1, 0, 0, 0, 1, 0, 0, 0, 1],
      autoAttempted: true,
      autoFailed: true,
      failureReason: 'edges not found',
      redone: true,
    },
  });
  expect(runRecordSchema.safeParse(record).success).toBe(true);
});

test('rejects unknown schema versions, bad hashes, non-UUID run ids', () => {
  expect(runRecordSchema.safeParse(recordWith({ schemaVersion: 2 })).success).toBe(false);
  expect(runRecordSchema.safeParse(recordWith({ runId: '../../etc/passwd' })).success).toBe(false);
  expect(
    runRecordSchema.safeParse(
      recordWith({
        photo: { ...contractRecord.photo, contentHash: 'sha256 of the stored photo (sidecar key)' },
      }),
    ).success,
  ).toBe(false);
  expect(
    runRecordSchema.safeParse(
      recordWith({ candidates: [{ x: 0, y: 0, spot: 0, confidence: 1.5, outcome: 'known' }] }),
    ).success,
  ).toBe(false);
  expect(
    runRecordSchema.safeParse(
      recordWith({ calibration: { ...contractRecord.calibration, homography: [1, 0, 0] } }),
    ).success,
  ).toBe(false);
});

test('rejects unknown layout-check verdicts, out-of-range shares', () => {
  expect(
    runRecordSchema.safeParse(
      recordWith({
        layoutChecks: [
          { spot: 0, verdict: 'vibes', reason: 'r', unclassifiableShare: 0, measured: {} },
        ],
      }),
    ).success,
  ).toBe(false);
  expect(
    runRecordSchema.safeParse(
      recordWith({
        layoutChecks: [
          { spot: 0, verdict: 'pass', reason: 'r', unclassifiableShare: 1.5, measured: {} },
        ],
      }),
    ).success,
  ).toBe(false);
});

test('calibration estimator and spot provenance round-trip; unknown provenance rejects', () => {
  const parsed = runRecordSchema.safeParse(contractRecord);
  expect(parsed.success).toBe(true);
  if (parsed.success) {
    expect(parsed.data.calibration.estimator).toBe('rimContour');
    expect(parsed.data.calibration.spotProvenance).toEqual(['seenRefined', 'seen', 'derived']);
  }
  // 'derived' is load-bearing (the label gate rejects it) — the
  // vocabulary is closed, and an unknown value must not slip in.
  expect(
    runRecordSchema.safeParse(
      recordWith({
        calibration: { ...contractRecord.calibration, spotProvenance: ['seen', 'guessed'] },
      }),
    ).success,
  ).toBe(false);
});

test('the target selection round-trips; out-of-range scores and picks reject', () => {
  const parsed = runRecordSchema.safeParse(contractRecord);
  expect(parsed.success).toBe(true);
  if (parsed.success) {
    const selection = parsed.data.selection!;
    expect(selection.candidates).toHaveLength(2);
    expect(selection.winner).toBe(1);
    expect(selection.candidates[1]!.typeScore).toBe(1);
    expect(selection.relaxed).toBe(false);
    expect(selection.userPick).toBeUndefined();
  }
  expect(
    runRecordSchema.safeParse(
      recordWith({
        selection: {
          ...contractRecord.selection!,
          candidates: [{ ...contractRecord.selection!.candidates[0]!, typeScore: 1.5 }],
        },
      }),
    ).success,
  ).toBe(false);
  expect(
    runRecordSchema.safeParse(
      recordWith({
        selection: { ...contractRecord.selection!, userPick: -1 },
      }),
    ).success,
  ).toBe(false);
});

test('the checked-in JSON Schema matches src/record.ts (run `npm run schema` after edits)', () => {
  const generated = z.toJSONSchema(runRecordSchema, { target: 'draft-2020-12' });
  expect(generated).toEqual(inject('CHECKED_IN_SCHEMA'));
});
