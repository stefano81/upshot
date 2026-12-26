/// Budget-fuse recovery (#150): the operator-only recompute rebases
/// the lifetime accepted-bytes counter to actual R2 occupancy, keeps
/// concurrent upload increments, and leaves an audit row.

import { env, SELF } from 'cloudflare:test';
import { beforeEach, expect, test } from 'vitest';
import type { Env } from '../src/env';
import { consumeImageQuota, recomputeFuseFromBucket } from '../src/quotas';
import { APP_AUTH, OPERATOR_AUTH } from './helpers';

function recompute(headers: Record<string, string> = OPERATOR_AUTH) {
  return SELF.fetch('https://example.com/v1/admin/fuse/recompute', {
    method: 'POST',
    headers,
  });
}

async function clearBucket(): Promise<void> {
  let cursor: string | undefined;
  do {
    const page = await env.BUCKET.list(cursor === undefined ? {} : { cursor });
    if (page.objects.length > 0) {
      await env.BUCKET.delete(page.objects.map((object) => object.key));
    }
    cursor = page.truncated ? page.cursor : undefined;
  } while (cursor !== undefined);
}

beforeEach(async () => {
  await clearBucket();
  await env.DB.prepare("UPDATE meta SET value = 0 WHERE key = 'total_bytes'").run();
  await env.DB.prepare("DELETE FROM meta WHERE key = 'fuse_recompute_lock'").run();
  await env.DB.prepare('DELETE FROM admin_audit').run();
});

test('fuse recompute is operator-only', async () => {
  expect(
    (
      await SELF.fetch('https://example.com/v1/admin/fuse/recompute', {
        method: 'POST',
      })
    ).status,
  ).toBe(401);
  expect((await recompute(APP_AUTH)).status).toBe(401);

  const minted = await SELF.fetch('https://example.com/v1/admin/admins', {
    method: 'POST',
    headers: OPERATOR_AUTH,
    body: JSON.stringify({ kind: 'token' }),
  });
  expect(minted.status).toBe(201);
  const { token } = (await minted.json()) as { token: string };
  expect((await recompute({ authorization: `Bearer ${token}` })).status).toBe(403);

  const wrongMethod = await SELF.fetch('https://example.com/v1/admin/fuse/recompute', {
    headers: OPERATOR_AUTH,
  });
  expect(wrongMethod.status).toBe(405);
});

test('recompute rebases the fuse to bucket occupancy and audits it', async () => {
  await env.BUCKET.put('runs/a/one.json', new Uint8Array(100));
  await env.BUCKET.put('quarantine/a/two.jpg', new Uint8Array(200));
  await env.BUCKET.put('corpus/a/three.jpg', new Uint8Array(300));
  await env.BUCKET.put('imgs/a/four.jpg', new Uint8Array(400));
  await env.DB.prepare("UPDATE meta SET value = 1000000 WHERE key = 'total_bytes'").run();

  const response = await recompute();
  expect(response.status).toBe(200);
  expect(await response.json()).toEqual({
    previousChargedBytes: 1000000,
    occupancyBytes: 1000,
    chargedBytes: 1000,
  });

  const row = await env.DB.prepare("SELECT value FROM meta WHERE key = 'total_bytes'").first<{
    value: number;
  }>();
  expect(row?.value).toBe(1000);

  const audit = await env.DB.prepare(
    "SELECT actor, action, target, detail FROM admin_audit WHERE action = 'fuse.recompute'",
  ).first<{ actor: string; action: string; target: string; detail: string }>();
  expect(audit).toMatchObject({
    actor: 'operator',
    action: 'fuse.recompute',
    target: 'total_bytes',
  });
  expect(JSON.parse(audit?.detail ?? '{}')).toEqual({
    previousChargedBytes: 1000000,
    occupancyBytes: 1000,
    chargedBytes: 1000,
  });
  const lock = await env.DB.prepare(
    "SELECT value FROM meta WHERE key = 'fuse_recompute_lock'",
  ).first();
  expect(lock).toBeNull();

  // The guardrail still enforces from the rebased value.
  const smallCap: Env = {
    DB: env.DB,
    BUCKET: env.BUCKET,
    APP_TOKEN: 'test-app-token',
    OPERATOR_TOKEN: 'test-operator-token-0123456789abcdef0123456789abcdef',
    MAX_TOTAL_BYTES: '1001',
  };
  expect(await consumeImageQuota(smallCap, 'a'.repeat(32), 1)).toEqual({ ok: true });
  expect(await consumeImageQuota(smallCap, 'a'.repeat(32), 1)).toEqual({
    ok: false,
    kind: 'fuse',
  });
});

test('recompute refuses to overlap another recovery', async () => {
  await env.DB.prepare("INSERT INTO meta (key, value) VALUES ('fuse_recompute_lock', ?)")
    .bind(Math.floor(Date.now() / 1000) + 60)
    .run();

  const response = await recompute();

  expect(response.status).toBe(409);
  const body = (await response.json()) as { error: { code: string } };
  expect(body.error.code).toBe('recompute_in_progress');
});

test('recompute preserves upload increments that land during the R2 listing', async () => {
  await env.BUCKET.put('runs/a/one.json', new Uint8Array(100));
  await env.DB.prepare("UPDATE meta SET value = 1000 WHERE key = 'total_bytes'").run();

  const realBucket = env.BUCKET;
  const bucket = {
    list: async (options?: R2ListOptions) => {
      const page = await realBucket.list(options);
      if (options?.cursor === undefined) {
        await env.DB.prepare("UPDATE meta SET value = value + 500 WHERE key = 'total_bytes'").run();
      }
      return page;
    },
  } as unknown as R2Bucket;
  const racingEnv: Env = {
    DB: env.DB,
    BUCKET: bucket,
    APP_TOKEN: 'test-app-token',
    OPERATOR_TOKEN: 'test-operator-token-0123456789abcdef0123456789abcdef',
  };

  const result = await recomputeFuseFromBucket(racingEnv);

  // previous=1000, occupancy=100, concurrent increment=500. The
  // atomic delta keeps the increment: 100 + 500.
  expect(result).toEqual({
    previousChargedBytes: 1000,
    occupancyBytes: 100,
    chargedBytes: 600,
  });
  const row = await env.DB.prepare("SELECT value FROM meta WHERE key = 'total_bytes'").first<{
    value: number;
  }>();
  expect(row?.value).toBe(600);
});
