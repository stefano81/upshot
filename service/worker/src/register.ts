/// POST /v1/register — the two enrollment doors (docs/DATA_SERVICE.md
/// "Enrollment procedure"), behind the app bearer token.
///
/// Code path (synchronous): a valid single-use enrollment code → the
/// enrollment is born approved, the devices row is upserted, 204 —
/// the receipt. Request path (asynchronous): no code → the enrollment
/// is born pending, 202 {status:'pending'}; the device polls
/// GET /v1/enrollment/status until an operator decides.
///
/// Identity is the keypair: a live registered device re-registers
/// idempotently (204, metadata refresh) — a surviving keypair needs
/// no new permission. A dead identity (revoked or deleted deviceId)
/// is refused in every path — sticky deletion; a fresh keypair is the
/// only way back in. Per-IP daily attempts and the global daily
/// approvals cap bound brute force and flooding (enrollment.ts);
/// capped or failed attempts write no registry rows. A redeemed
/// code refunds its attempt (2026-12-19 review, W2): an
/// authorization is not a flood, and a shared-IP club enrollment
/// evening must not lock out at the cap.

import { z } from 'zod';
import { base64Decode, deviceIdFromSpki } from './auth';
import { getDevice, upsertDevice } from './devices';
import {
  codeHash,
  consumeApproval,
  consumeAttempt,
  getEnrollmentByDevice,
  normalizeEnrollmentCode,
  refundAttempt,
  upsertPendingEnrollment,
} from './enrollment';
import type { Env } from './env';
import { ENROLLMENT_TTL_SECONDS, MAX_PENDING_ENROLLMENTS, MAX_REGISTER_BYTES } from './env';
import {
  enrollmentCapReached,
  errorResponse,
  forbidden,
  invalidEnrollmentCode,
  ipRateLimited,
  jsonResponse,
  readJsonBody,
  unprocessable,
} from './http';
import { deviceIdSchema } from './record';

/** A bare Ed25519 SPKI is always 44 bytes with this 12-byte prefix. */
const ED25519_SPKI_PREFIX = [
  0x30, 0x2a, 0x30, 0x05, 0x06, 0x03, 0x2b, 0x65, 0x70, 0x03, 0x21, 0x00,
];

const registerBodySchema = z.object({
  deviceId: deviceIdSchema,
  /** base64 SPKI */
  publicKey: z.string().min(1),
  platform: z.string().max(64).optional(),
  appVersion: z.string().min(1).max(64).optional(),
  /** The code door; absent = the request door. */
  enrollmentCode: z.string().min(1).max(64).optional(),
});

export async function handleRegister(request: Request, env: Env): Promise<Response> {
  // Every attempt past the bearer gate counts against the per-IP
  // daily cap — before validation, so flooding never reaches a
  // registry write. A capped attempt increments nothing. The one
  // exemption: a redeemed code refunds its attempt (below) — an
  // authorization is not a flood.
  const ip = request.headers.get('cf-connecting-ip') ?? 'unknown';
  const attempt = await consumeAttempt(env, ip);
  if (!attempt.ok) return ipRateLimited(attempt.retryAfterSeconds);

  const body = await readJsonBody(request, MAX_REGISTER_BYTES);
  if (!body.ok)
    return body.status === 413
      ? errorResponse(413, 'payload_too_large', 'body exceeds 8 KiB')
      : unprocessable('body is not valid JSON');

  const parsed = registerBodySchema.safeParse(body.value);
  if (!parsed.success) {
    return unprocessable('registration body failed validation', parsed.error.issues);
  }
  const data = parsed.data;

  let spki: Uint8Array;
  try {
    spki = base64Decode(data.publicKey);
  } catch {
    // atob throws on malformed base64; that is a client error, not
    // an unhandled 500 (#119 SEC-119-30).
    return unprocessable('publicKey must be base64 of a 44-byte Ed25519 SPKI');
  }
  const looksLikeEd25519Spki =
    spki.byteLength === 44 && ED25519_SPKI_PREFIX.every((b, i) => spki[i] === b);
  if (!looksLikeEd25519Spki) {
    return unprocessable('publicKey must be base64 of a 44-byte Ed25519 SPKI');
  }

  // The pairing check: deviceId is derived, never trusted.
  const derived = await deviceIdFromSpki(spki);
  if (derived !== data.deviceId) {
    return unprocessable('deviceId does not match hex(sha256(publicKey))[0:32]');
  }

  const now = Math.floor(Date.now() / 1000);
  const reg = {
    deviceId: data.deviceId,
    publicKey: data.publicKey,
    platform: data.platform ?? null,
    appVersion: data.appVersion ?? null,
  };

  // Identity is the keypair: a live device re-registers idempotently
  // (app reinstall with the keypair intact). A dead identity is
  // refused before any code is consumed — sticky deletion.
  const existing = await getDevice(env.DB, reg.deviceId);
  if (existing !== null) {
    if (existing.revoked === 1 || existing.deleted_at !== null) return forbidden();
    await upsertDevice(env.DB, reg, now);
    return new Response(null, { status: 204 });
  }

  if (data.enrollmentCode === undefined) {
    // The request door: born pending, decided by an operator later.
    // Rejection is not sticky — a re-attempt re-arms the row. A new
    // pending row is bounded globally (#119 SEC-119-10); an existing
    // pending row is an update, not a new row, so it stays allowed.
    const existing = await getEnrollmentByDevice(env.DB, reg.deviceId);
    if (existing?.status !== 'pending') {
      const pending = await env.DB.prepare(
        `SELECT COUNT(*) AS count FROM enrollments WHERE status = 'pending'`,
      ).first<{ count: number }>();
      if ((pending?.count ?? 0) >= MAX_PENDING_ENROLLMENTS) {
        return errorResponse(
          429,
          'enrollment_cap_reached',
          'too many pending enrollment requests; try again later',
          {},
          { 'retry-after': '3600' },
        );
      }
    }
    await upsertPendingEnrollment(
      env.DB,
      {
        publicKey: reg.publicKey,
        deviceId: reg.deviceId,
        platform: reg.platform,
        appVersion: reg.appVersion,
        expiresAt: now + ENROLLMENT_TTL_SECONDS,
      },
      now,
    );
    return jsonResponse({ status: 'pending' }, 202);
  }

  // The code door. Validate by read first (a typo burns no cap),
  // then consume the approvals cap and the code itself, then write.
  const normalized = normalizeEnrollmentCode(data.enrollmentCode);
  if (normalized.length !== 10) return invalidEnrollmentCode();
  const hash = await codeHash(normalized);

  const codeRow = await env.DB.prepare(
    `SELECT code_hash FROM enrollment_codes
     WHERE code_hash = ? AND used_at IS NULL AND revoked = 0 AND expires_at > ?`,
  )
    .bind(hash, now)
    .first();
  if (codeRow === null) return invalidEnrollmentCode();

  const cap = await consumeApproval(env);
  if (!cap.ok) return enrollmentCapReached(cap.retryAfterSeconds);

  const consumed = await env.DB.prepare(
    `UPDATE enrollment_codes SET used_by = ?, used_at = ?
     WHERE code_hash = ? AND used_at IS NULL AND revoked = 0 AND expires_at > ?`,
  )
    .bind(reg.deviceId, now, hash, now)
    .run();
  if (consumed.meta.rows_written === 0) {
    // Lost a race for the same code; the cap overcounts by one —
    // the safe direction for a fuse.
    return invalidEnrollmentCode();
  }

  // The W2 exemption (2026-12-19 review): a redeemed code is an
  // authorization, not a flood — give the shared-IP attempt back,
  // so a club enrollment evening on one NAT never locks out. Only
  // this path refunds: wrong codes, codeless requests, and the
  // idempotent re-registration below all still spend the bucket.
  await refundAttempt(env, ip);

  // Born approved: insert or flip the enrollment row (a pending or
  // rejected row redeems a code), then the shared devices upsert.
  await env.DB.prepare(
    `INSERT INTO enrollments
       (public_key, device_id, status, platform, app_version,
        created_at, expires_at, decided_at, code_hash)
     VALUES (?, ?, 'approved', ?, ?, ?, ?, ?, ?)
     ON CONFLICT (public_key) DO UPDATE SET
       status      = 'approved',
       platform    = excluded.platform,
       app_version = excluded.app_version,
       decided_at  = excluded.decided_at,
       code_hash   = excluded.code_hash`,
  )
    .bind(
      reg.publicKey,
      reg.deviceId,
      reg.platform,
      reg.appVersion,
      now,
      now + ENROLLMENT_TTL_SECONDS,
      now,
      hash,
    )
    .run();

  await upsertDevice(env.DB, reg, now);
  return new Response(null, { status: 204 });
}
