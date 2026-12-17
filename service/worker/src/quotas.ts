/// Quota counters + budget fuse (docs/WORKER_DESIGN.md).
///
/// The daily check-and-increment is one guarded upsert: the WHERE
/// clause makes the increment a no-op (rows_written = 0) when it
/// would cross a limit, so the check and the write are the same
/// atomic statement — no read-then-write race. The fuse increment
/// runs only after the quota write succeeded (a rejected upload
/// must not grow the fuse), as a second statement — not worth
/// contorting one batch for; a crash between the two undercounts
/// the fuse by kilobytes, which the 8 GiB budget does not feel.

import type { Env } from './env';
import { BYTES_PER_DAY, RUNS_PER_DAY } from './env';

/** 'YYYY-MM-DD' for the UTC day of `date`. */
export function utcDay(date: Date = new Date()): string {
  return date.toISOString().slice(0, 10);
}

/** Seconds until the next UTC midnight — the Retry-After value. */
export function secondsUntilUtcMidnight(now: Date = new Date()): number {
  const next = Date.UTC(now.getUTCFullYear(), now.getUTCMonth(), now.getUTCDate() + 1);
  return Math.max(1, Math.ceil((next - now.getTime()) / 1000));
}

export type QuotaResult = { ok: true } | { ok: false; retryAfterSeconds: number };

/**
 * Consumes one run upload (`bytes` = the stored JSON's size) against
 * the device's daily quota, and adds the bytes to the fuse.
 */
export async function consumeRunQuota(
  env: Env,
  deviceId: string,
  bytes: number,
  now: Date = new Date(),
): Promise<QuotaResult> {
  const day = utcDay(now);
  const quota = await env.DB.prepare(
    `INSERT INTO quota_counters (device_id, day, runs, bytes)
     VALUES (?, ?, 1, ?)
     ON CONFLICT (device_id, day) DO UPDATE SET
       runs  = quota_counters.runs + 1,
       bytes = quota_counters.bytes + excluded.bytes
     WHERE quota_counters.runs + 1 <= ?
       AND quota_counters.bytes + excluded.bytes <= ?`,
  )
    .bind(deviceId, day, bytes, RUNS_PER_DAY, BYTES_PER_DAY)
    .run();

  if (quota.meta.rows_written === 0) {
    return { ok: false, retryAfterSeconds: secondsUntilUtcMidnight(now) };
  }

  await env.DB.prepare(
    `INSERT INTO meta (key, value) VALUES ('total_bytes', ?)
     ON CONFLICT (key) DO UPDATE SET value = value + excluded.value`,
  )
    .bind(bytes)
    .run();

  return { ok: true };
}

/** Reads the fuse (total stored bytes recorded to date). */
export async function totalBytes(env: Env): Promise<number> {
  const row = await env.DB.prepare(`SELECT value FROM meta WHERE key = 'total_bytes'`).first<{
    value: number;
  }>();
  return row?.value ?? 0;
}
