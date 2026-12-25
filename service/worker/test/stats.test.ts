/// GET /v1/stats — the operator's budget-fuse readout (#120). D1
/// reads only, operator-only: the app bearer is not a credential,
/// token admins and promoted devices get 403, and the daily
/// counters cover the current UTC day only.

import { env, SELF } from 'cloudflare:test';
import { expect, test } from 'vitest';
import { DEFAULT_MAX_TOTAL_BYTES } from '../src/env';
import { utcDay } from '../src/quotas';
import { APP_AUTH, OPERATOR_AUTH } from './helpers';

type StatsBody = {
  version: string;
  devices: number;
  today: { day: string; runs: number; bytes: number };
  fuse: { chargedBytes: number; maxBytes: number; remainingBytes: number };
  switches: { disabled: boolean; imageUploadsDisabled: boolean };
};

function stats(headers: Record<string, string> = OPERATOR_AUTH) {
  return SELF.fetch('https://example.com/v1/stats', { headers });
}

test('stats is operator-only', async () => {
  expect((await SELF.fetch('https://example.com/v1/stats')).status).toBe(401);
  expect((await stats(APP_AUTH)).status).toBe(401);

  // A token admin is an admin, not the operator.
  const minted = await SELF.fetch('https://example.com/v1/admin/admins', {
    method: 'POST',
    headers: OPERATOR_AUTH,
    body: JSON.stringify({ kind: 'token' }),
  });
  expect(minted.status).toBe(201);
  const { token } = (await minted.json()) as { token: string };
  expect((await stats({ authorization: `Bearer ${token}` })).status).toBe(403);
});

test('stats reads the device count, today counters, and the fuse', async () => {
  const emptyResponse = await stats();
  expect(emptyResponse.status).toBe(200);
  const empty = (await emptyResponse.json()) as StatsBody;
  expect(empty.devices).toBe(0);
  expect(empty.today).toEqual({ day: utcDay(), runs: 0, bytes: 0 });
  expect(empty.fuse).toEqual({
    chargedBytes: 0,
    maxBytes: DEFAULT_MAX_TOTAL_BYTES,
    remainingBytes: DEFAULT_MAX_TOTAL_BYTES,
  });
  expect(empty.switches).toEqual({ disabled: false, imageUploadsDisabled: false });

  await env.DB.prepare(
    `INSERT INTO devices (device_id, public_key, first_seen, last_seen) VALUES (?, 'pk', 0, 0)`,
  )
    .bind('a'.repeat(32))
    .run();
  await env.DB.prepare(
    `INSERT INTO quota_counters (device_id, day, runs, bytes)
     VALUES (?, ?, 3, 1000), (?, ?, 2, 500)`,
  )
    .bind('a'.repeat(32), utcDay(), 'b'.repeat(32), '2000-01-01')
    .run();
  await env.DB.prepare(`UPDATE meta SET value = 4096 WHERE key = 'total_bytes'`).run();

  const body = (await (await stats()).json()) as StatsBody;
  expect(body.devices).toBe(1);
  // Yesterday's row is not today's usage.
  expect(body.today).toEqual({ day: utcDay(), runs: 3, bytes: 1000 });
  expect(body.fuse).toEqual({
    chargedBytes: 4096,
    maxBytes: DEFAULT_MAX_TOTAL_BYTES,
    remainingBytes: DEFAULT_MAX_TOTAL_BYTES - 4096,
  });
});

test('stats is GET-only', async () => {
  const response = await SELF.fetch('https://example.com/v1/stats', {
    method: 'POST',
    headers: OPERATOR_AUTH,
  });
  expect(response.status).toBe(405);
});
