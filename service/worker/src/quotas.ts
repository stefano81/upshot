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
import { BYTES_PER_DAY, DEFAULT_MAX_TOTAL_BYTES, RUNS_PER_DAY } from './env';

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

/** Image-PUT quota outcome — the fuse is a distinct 503 failure. */
export type ImageQuotaResult =
  | { ok: true }
  | { ok: false; kind: 'fuse' }
  | { ok: false; kind: 'daily'; retryAfterSeconds: number };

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

/** MAX_TOTAL_BYTES as a number; malformed values fall back to the default. */
export function maxTotalBytes(setting: string | undefined): number {
  const parsed = Number(setting);
  return Number.isFinite(parsed) && parsed > 0 ? parsed : DEFAULT_MAX_TOTAL_BYTES;
}

/**
 * Consumes image bytes: the budget fuse first, then the device's
 * daily byte allowance. Both are guarded upserts — check and write
 * are one atomic statement, same pattern as consumeRunQuota.
 *
 * Fuse first, fail-closed: a daily rejection rolls the fuse back
 * with a guarded decrement, so a rejected attempt nets zero —
 * replaying a valid PUT against an exhausted daily quota cannot
 * pump the fuse to a permanent trip (M2 security review). A crash
 * between the increment and the rollback leaves at most one
 * in-flight image's overcount: bounded, and it can only trip the
 * fuse earlier, never late — the safe direction for the "free tier
 * stays free" guarantee. The reverse order would charge a device's
 * daily quota for an upload the fuse rejected — punishing the
 * device for an operator condition. The fuse row is seeded to 0
 * (migration 0002), so the guarded ON CONFLICT path always applies.
 */
export async function consumeImageQuota(
  env: Env,
  deviceId: string,
  bytes: number,
  now: Date = new Date(),
): Promise<ImageQuotaResult> {
  const cap = maxTotalBytes(env.MAX_TOTAL_BYTES);

  const fuse = await env.DB.prepare(
    `INSERT INTO meta (key, value) VALUES ('total_bytes', ?)
     ON CONFLICT (key) DO UPDATE SET value = value + excluded.value
     WHERE value + excluded.value <= ?`,
  )
    .bind(bytes, cap)
    .run();
  if (fuse.meta.rows_written === 0) return { ok: false, kind: 'fuse' };

  const day = utcDay(now);
  const quota = await env.DB.prepare(
    `INSERT INTO quota_counters (device_id, day, runs, bytes)
     VALUES (?, ?, 0, ?)
     ON CONFLICT (device_id, day) DO UPDATE SET
       bytes = quota_counters.bytes + excluded.bytes
     WHERE quota_counters.bytes + excluded.bytes <= ?`,
  )
    .bind(deviceId, day, bytes, BYTES_PER_DAY)
    .run();
  if (quota.meta.rows_written === 0) {
    // A daily-rejected upload stores nothing, so its retries never
    // hit the idempotency shortcut — without this rollback each
    // one would re-add `bytes` to the fuse permanently. Guarded so
    // it can never go negative; amounts commute, so concurrent
    // requests cannot make a rollback eat another's increment.
    await env.DB.prepare(
      `UPDATE meta SET value = value - ? WHERE key = 'total_bytes' AND value >= ?`,
    )
      .bind(bytes, bytes)
      .run();
    return { ok: false, kind: 'daily', retryAfterSeconds: secondsUntilUtcMidnight(now) };
  }

  return { ok: true };
}
