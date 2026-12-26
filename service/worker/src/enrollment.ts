/// Enrollment procedure (#36, docs/DATA_SERVICE.md "Enrollment
/// procedure"): enrollment codes (generation, normalization,
/// hashing), the enrollments table (two doors, one table), the
/// per-IP attempt bucket, the global daily approvals cap, and the
/// request path's polling endpoint.
///
/// The per-IP counter keys on an HMAC-SHA256 of `<day>:<ip>` under
/// the operator secret — the day is the scope/salt, so no raw IP is
/// stored and pseudonyms do not link across days, and a D1-only
/// reader cannot enumerate the IPv4 space without the key. Both caps
/// are guarded upserts (check and write are one atomic statement,
/// the quota pattern in quotas.ts): a capped attempt increments
/// nothing and writes no registry rows.

import {
  parseDeviceAuthHeaders,
  sha256Hex,
  TEXT,
  timestampWithinSkew,
  toHex,
  verifyDeviceSignature,
} from './auth';
import { getDevice } from './devices';
import type { Env } from './env';
import {
  APPROVALS_PER_DAY,
  DECIDED_ENROLLMENT_RETENTION_SECONDS,
  ENROLLMENT_ATTEMPTS_PER_IP,
  RATE_COUNTER_RETENTION_DAYS,
} from './env';
import { jsonResponse, notFound, unauthorized } from './http';
import { secondsUntilUtcMidnight, utcDay } from './quotas';

const CODE_ALPHABET = '0123456789ABCDEFGHJKMNPQRSTVWXYZ';

/** One unbiased Crockford-base32 alphabet index (160 = 32 × 5). */
function crockfordIndex(): number {
  for (;;) {
    const byte = crypto.getRandomValues(new Uint8Array(1))[0];
    if (byte < 160) return byte % 32;
  }
}

/** A fresh enrollment code — pure transport, never stored raw. */
export function generateEnrollmentCode(): string {
  let code = '';
  for (let i = 0; i < 10; i++) code += CODE_ALPHABET[crockfordIndex()];
  return code;
}

/**
 * Canonicalize typed input: uppercase, Crockford's illegible-letter
 * mappings (I/L→1, O→0, U→V), everything non-alphanumeric dropped.
 * Generated codes are already canonical, so QR input passes through
 * unchanged; a human typing "o" for "0" still enrolls.
 */
export function normalizeEnrollmentCode(input: string): string {
  let out = '';
  for (const ch of input.toUpperCase()) {
    if (ch === 'I' || ch === 'L') out += '1';
    else if (ch === 'O') out += '0';
    else if (ch === 'U') out += 'V';
    else if (/[0-9A-Z]/.test(ch)) out += ch;
  }
  return out;
}

/** Codes are stored and compared as hex(sha256(code)). */
export async function codeHash(code: string): Promise<string> {
  return sha256Hex(TEXT.encode(code));
}

export interface EnrollmentRow {
  public_key: string;
  device_id: string;
  status: 'pending' | 'approved' | 'rejected' | 'expired';
  platform: string | null;
  app_version: string | null;
  created_at: number;
  expires_at: number;
  decided_at: number | null;
  code_hash: string | null;
}

export async function getEnrollmentByDevice(
  db: D1Database,
  deviceId: string,
): Promise<EnrollmentRow | null> {
  const row = await db
    .prepare('SELECT * FROM enrollments WHERE device_id = ?')
    .bind(deviceId)
    .first<EnrollmentRow>();
  return row ?? null;
}

/**
 * The request door: insert-or-refresh a pending enrollment. A
 * re-attempt by the same keypair (still not approved) refreshes its
 * platform/appVersion and re-arms expiry — rejection is not sticky,
 * only deletion is.
 */
export async function upsertPendingEnrollment(
  db: D1Database,
  row: {
    publicKey: string;
    deviceId: string;
    platform: string | null;
    appVersion: string | null;
    expiresAt: number;
  },
  now: number,
): Promise<void> {
  await db
    .prepare(
      `INSERT INTO enrollments
         (public_key, device_id, status, platform, app_version, created_at, expires_at)
       VALUES (?, ?, 'pending', ?, ?, ?, ?)
       ON CONFLICT (public_key) DO UPDATE SET
         status      = 'pending',
         decided_at  = NULL,
         platform    = excluded.platform,
         app_version = excluded.app_version,
         expires_at  = excluded.expires_at
       WHERE enrollments.status != 'approved'`,
    )
    .bind(row.publicKey, row.deviceId, row.platform, row.appVersion, now, row.expiresAt)
    .run();
}

/**
 * Guarded status flip: `rows_written === 0` means the row was not in
 * `from` (already decided, or absent) — the caller treats that as
 * idempotent success or not-found by context.
 */
export async function markEnrollment(
  db: D1Database,
  publicKey: string,
  from: EnrollmentRow['status'],
  to: EnrollmentRow['status'],
  now: number,
): Promise<boolean> {
  const res = await db
    .prepare(
      `UPDATE enrollments SET status = ?, decided_at = ?
       WHERE public_key = ? AND status = ?`,
    )
    .bind(to, now, publicKey, from)
    .run();
  return res.meta.rows_written > 0;
}

/** Global daily cap on successful enrollments (both doors). */
export async function consumeApproval(
  env: Env,
  now: Date = new Date(),
): Promise<{ ok: true } | { ok: false; retryAfterSeconds: number }> {
  const res = await env.DB.prepare(
    `INSERT INTO rate_counters (bucket, day, count) VALUES ('approvals', ?, 1)
     ON CONFLICT (bucket, day) DO UPDATE SET count = count + 1
     WHERE count + 1 <= ?`,
  )
    .bind(utcDay(now), APPROVALS_PER_DAY)
    .run();
  if (res.meta.rows_written === 0) {
    return { ok: false, retryAfterSeconds: secondsUntilUtcMidnight(now) };
  }
  return { ok: true };
}

/** HMAC-SHA256 under the operator secret. A D1-only leak cannot
 * enumerate the IPv4 space; the app token is extractable, so it must
 * not key this. Rotating the operator token re-keys the buckets and
 * effectively resets the day's counters — acceptable for a rate
 * limit, and documented in DATA_SERVICE.md. */
async function hmacSha256Hex(key: string, value: string): Promise<string> {
  const cryptoKey = await crypto.subtle.importKey(
    'raw',
    TEXT.encode(key),
    { name: 'HMAC', hash: 'SHA-256' },
    false,
    ['sign'],
  );
  const signature = await crypto.subtle.sign('HMAC', cryptoKey, TEXT.encode(value));
  return toHex(new Uint8Array(signature));
}

/** Day-scoped, operator-keyed pseudonym for the connecting IP. */
export async function attemptBucket(env: Env, ip: string, now: Date = new Date()): Promise<string> {
  const digest = await hmacSha256Hex(env.OPERATOR_TOKEN, `${utcDay(now)}:${ip}`);
  return `ip:${digest}`;
}

/** Per-IP daily register attempts; capped attempts increment nothing. */
export async function consumeAttempt(
  env: Env,
  ip: string,
  now: Date = new Date(),
): Promise<{ ok: true } | { ok: false; retryAfterSeconds: number }> {
  const bucket = await attemptBucket(env, ip, now);
  const res = await env.DB.prepare(
    `INSERT INTO rate_counters (bucket, day, count) VALUES (?, ?, 1)
     ON CONFLICT (bucket, day) DO UPDATE SET count = count + 1
     WHERE count + 1 <= ?`,
  )
    .bind(bucket, utcDay(now), ENROLLMENT_ATTEMPTS_PER_IP)
    .run();
  if (res.meta.rows_written === 0) {
    return { ok: false, retryAfterSeconds: secondsUntilUtcMidnight(now) };
  }
  return { ok: true };
}

/**
 * Refunds one attempt — the valid-code exemption (2026-12-19
 * security review, W2): a code-door success proves possession of
 * an operator-issued single-use code, an authorization rather than
 * a flood, so it must not spend the shared-IP bucket (the club
 * enrollment evening must not lock out at the cap). Guarded like
 * every counter write: it can never go below zero, and amounts
 * commute, so concurrent requests cannot make a refund eat
 * another request's attempt. A crash between the consume and the
 * refund overcounts by one — bounded, the same accepted failure
 * mode as the fuse rollback (quotas.ts).
 */
export async function refundAttempt(env: Env, ip: string, now: Date = new Date()): Promise<void> {
  const bucket = await attemptBucket(env, ip, now);
  await env.DB.prepare(
    `UPDATE rate_counters SET count = count - 1
     WHERE bucket = ? AND day = ? AND count > 0`,
  )
    .bind(bucket, utcDay(now))
    .run();
}

/**
 * GET /v1/enrollment/status — the request path's polling endpoint.
 * Signed with the *pending* key: the same Ed25519 header scheme as
 * /v1/runs, but the key is looked up against `enrollments` — an
 * unapproved identity has no devices row yet, and this is exactly
 * how it learns whether it now has one. Pending rows past their
 * expires_at report (and become) 'expired', lazily.
 */
export interface EnrollmentPurgeCounts {
  expiredPending: number;
  decided: number;
  rateCounters: number;
}

/** Deletes expired pending rows, old decided rows, and old rate
 *  counters (#119 SEC-119-10) — the request door has no natural
 *  reaper, so the operator runs one. */
export async function purgeEnrollmentState(
  env: Env,
  now: Date = new Date(),
): Promise<EnrollmentPurgeCounts> {
  const nowSeconds = Math.floor(now.getTime() / 1000);
  const decidedCutoff = nowSeconds - DECIDED_ENROLLMENT_RETENTION_SECONDS;
  const dayCutoff = utcDay(new Date(now.getTime() - RATE_COUNTER_RETENTION_DAYS * 86400_000));

  const expired = await env.DB.prepare(
    `DELETE FROM enrollments WHERE status = 'pending' AND expires_at <= ?`,
  )
    .bind(nowSeconds)
    .run();
  const decided = await env.DB.prepare(
    `DELETE FROM enrollments
     WHERE status IN ('rejected', 'expired') AND decided_at IS NOT NULL AND decided_at <= ?`,
  )
    .bind(decidedCutoff)
    .run();
  const counters = await env.DB.prepare(`DELETE FROM rate_counters WHERE day < ?`)
    .bind(dayCutoff)
    .run();

  return {
    expiredPending: expired.meta.rows_written,
    decided: decided.meta.rows_written,
    rateCounters: counters.meta.rows_written,
  };
}

export async function handleEnrollmentStatus(request: Request, env: Env): Promise<Response> {
  const headers = parseDeviceAuthHeaders(request);
  if (headers === null) return unauthorized();

  const enrollment = await getEnrollmentByDevice(env.DB, headers.deviceId);
  if (enrollment === null) return notFound();

  if (!timestampWithinSkew(headers.timestamp)) return unauthorized();

  const validSignature = await verifyDeviceSignature({
    method: request.method,
    path: new URL(request.url).pathname,
    body: new Uint8Array(0),
    timestamp: headers.timestamp,
    signatureBase64: headers.signature,
    publicKeySpkiBase64: enrollment.public_key,
  });
  if (!validSignature) return unauthorized();

  let status: string = enrollment.status;
  // The enrollment row outlives the device's access: revocation and
  // delete-my-data stamp `devices`, not `enrollments`. Report the
  // effective state so the app does not show a dead identity as
  // enrolled (#119 SEC-119-18).
  const device = await getDevice(env.DB, enrollment.device_id);
  if (device !== null && device.deleted_at !== null) {
    status = 'deleted';
  } else if (device !== null && device.revoked === 1) {
    status = 'revoked';
  } else if (status === 'pending' && enrollment.expires_at <= Math.floor(Date.now() / 1000)) {
    const now = Math.floor(Date.now() / 1000);
    if (await markEnrollment(env.DB, enrollment.public_key, 'pending', 'expired', now)) {
      status = 'expired';
    }
  }
  return jsonResponse({ status, deviceId: enrollment.device_id });
}
