/// The operator surface (#36, docs/DATA_SERVICE.md "Enrollment
/// procedure" → "Admins"): enrollment codes, pending approvals, and
/// admin credentials. Three credentials open it, all revocable —
/// OPERATOR_TOKEN (the bootstrap), per-admin tokens (hashed at
/// rest), and promoted devices (their own Ed25519 signature plus a
/// promotion secret minted at promotion — two factors, the device
/// and the operator's grant; the "no secret ever transits any
/// channel" posture consciously amended 2026-12-21, when the app's
/// admin screen grew the signed door). Admins are bounded to codes
/// and pending enrollments, plus one device mutation — the
/// revocation kill switch (#41): one flag, with an audit trail,
/// and no un-revoke (undoing it is a deliberate row edit). Admin
/// credential management itself is operator-only (#119): a
/// token/promoted admin must not mint a bearer that outlives its
/// own revocation or bypasses the promotion second factor.
///
/// `GET /v1/admin/me` (#49) is the surface's one read-only probe:
/// it echoes which credential opened the door, so the app can gate
/// its admin entry on service-verified status instead of a local
/// developer-mode flag.
///
/// Code generation and hashing live in enrollment.ts (shared with
/// the register door).

import { z } from 'zod';
import { recordAudit } from './audit';
import {
  parseDeviceAuthHeaders,
  sha256Hex,
  TEXT,
  timestampWithinSkew,
  verifyDeviceSignature,
} from './auth';
import { getDevice, upsertDevice } from './devices';
import { handleOperatorPurge } from './delete';
import {
  codeHash,
  consumeApproval,
  generateEnrollmentCode,
  getEnrollmentByDevice,
  markEnrollment,
  purgeEnrollmentState,
} from './enrollment';
import type { Env } from './env';
import { ENROLLMENT_TTL_SECONDS, MAX_CODES_PER_CALL, MAX_CODE_TTL_SECONDS } from './env';
import { handleExportHead, handleExportList, handleExportObject } from './export';
import { recomputeFuseFromBucket } from './quotas';
import {
  handleReviewDecision,
  handleReviewHistory,
  handleReviewList,
  handleReviewObject,
} from './review';
import {
  codeAlreadyUsed,
  errorResponse,
  identityDead,
  jsonResponse,
  methodNotAllowed,
  notFound,
  unprocessable,
} from './http';
import { deviceIdSchema } from './record';

/** A fresh admin token — base64url(32 bytes), shown exactly once. */
export function generateAdminToken(): string {
  const bytes = new Uint8Array(32);
  crypto.getRandomValues(bytes);
  let binary = '';
  for (const b of bytes) binary += String.fromCharCode(b);
  return btoa(binary).replace(/\+/g, '-').replace(/\//g, '_').replace(/=+$/, '');
}

// ---- auth ----

export type AdminActor =
  { kind: 'operator' } | { kind: 'admin'; adminId: string; label: string; deviceId?: string };

async function timingSafeEqual(a: string, b: string): Promise<boolean> {
  const ab = TEXT.encode(a);
  const bb = TEXT.encode(b);
  if (ab.byteLength !== bb.byteLength) return false;
  return crypto.subtle.timingSafeEqual(ab, bb);
}

/**
 * The three-door admin gate. Bearer first (operator, then
 * token-admin by hash), then the promoted-device path: an Ed25519
 * signature verified against the device's *registered* key — a
 * promoted admin that is revoked, deleted, or unregistered fails —
 * plus, when the admins row carries one, the promotion secret
 * (X-Admin-Secret, hashed at rest). The signature check runs
 * FIRST, on purpose: an attacker without the private key never
 * reaches the secret comparison, so the second factor adds no
 * brute-force oracle. Rows promoted before the secret existed
 * (secret_hash NULL) stay signature-only — the operator upgrades
 * them by re-promoting. `body` is the already-read request body
 * (Workers bodies read once); GET/DELETE pass an empty array.
 */
export async function requireAdmin(
  request: Request,
  env: Env,
  body: Uint8Array,
): Promise<AdminActor | null> {
  const header = request.headers.get('authorization');
  if (header !== null && header.startsWith('Bearer ')) {
    const token = header.slice('Bearer '.length);
    if (await timingSafeEqual(token, env.OPERATOR_TOKEN)) return { kind: 'operator' };
    const hash = await sha256Hex(TEXT.encode(token));
    const row = await env.DB.prepare(
      `SELECT admin_id FROM admins
       WHERE kind = 'token' AND token_hash = ? AND revoked_at IS NULL`,
    )
      .bind(hash)
      .first<{ admin_id: string }>();
    if (row === null) return null;
    return { kind: 'admin', adminId: row.admin_id, label: `admin:${row.admin_id}` };
  }

  const headers = parseDeviceAuthHeaders(request);
  if (headers === null) return null;
  const row = await env.DB.prepare(
    `SELECT admin_id, secret_hash FROM admins
     WHERE kind = 'device' AND device_id = ? AND revoked_at IS NULL`,
  )
    .bind(headers.deviceId)
    .first<{ admin_id: string; secret_hash: string | null }>();
  if (row === null) return null;

  const device = await getDevice(env.DB, headers.deviceId);
  if (device === null || device.revoked === 1 || device.deleted_at !== null) return null;
  if (!timestampWithinSkew(headers.timestamp)) return null;

  const validSignature = await verifyDeviceSignature({
    method: request.method,
    path: new URL(request.url).pathname,
    body,
    timestamp: headers.timestamp,
    signatureBase64: headers.signature,
    publicKeySpkiBase64: device.public_key,
  });
  if (!validSignature) return null;

  if (row.secret_hash !== null) {
    // The operator's grant, delivered as a dedicated header — never
    // a bearer, which would route through the token doors above and
    // skip the signature entirely.
    const presented = await sha256Hex(TEXT.encode(request.headers.get('x-admin-secret') ?? ''));
    if (!(await timingSafeEqual(presented, row.secret_hash))) return null;
  }
  return {
    kind: 'admin',
    adminId: row.admin_id,
    label: `admin:${row.admin_id}`,
    deviceId: headers.deviceId,
  };
}

// ---- request schemas ----

const createCodesSchema = z.object({
  count: z.number().int().min(1).max(MAX_CODES_PER_CALL).default(1),
  ttlSeconds: z.number().int().min(60).max(MAX_CODE_TTL_SECONDS).default(ENROLLMENT_TTL_SECONDS),
});

const createAdminSchema = z.discriminatedUnion('kind', [
  z.object({ kind: z.literal('token') }),
  z.object({ kind: z.literal('device'), deviceId: deviceIdSchema }),
]);

// ---- routing ----

const CODES_PATH = /^\/v1\/admin\/codes\/([0-9a-f]{64})$/;
const ENROLLMENT_ACTION_PATH = /^\/v1\/admin\/enrollments\/([0-9a-f]{32})\/(approve|reject)$/;
const DEVICE_REVOKE_PATH = /^\/v1\/admin\/devices\/([0-9a-f]{32})\/revoke$/;
const DEVICE_DATA_PATH = /^\/v1\/admin\/devices\/([0-9a-f]{32})\/data$/;
const ADMIN_PATH = /^\/v1\/admin\/admins\/([0-9a-f-]{36})$/;

/** Dispatch under /v1/admin/* — the router has already authed. */
export async function handleAdmin(
  request: Request,
  env: Env,
  path: string,
  body: Uint8Array,
  actor: AdminActor,
): Promise<Response> {
  const method = request.method;
  const actorLabel = actor.kind === 'operator' ? 'operator' : actor.label;

  if (path === '/v1/admin/me') {
    if (method !== 'GET') return methodNotAllowed();
    return me(env, actor);
  }

  if (path === '/v1/admin/codes') {
    if (method === 'POST') return createCodes(env, body, actorLabel);
    if (method === 'GET') return listCodes(env);
    return methodNotAllowed();
  }

  const codeMatch = CODES_PATH.exec(path);
  if (codeMatch) {
    if (method !== 'DELETE') return methodNotAllowed();
    return revokeCode(env, codeMatch[1]);
  }

  if (path === '/v1/admin/enrollments') {
    if (method !== 'GET') return methodNotAllowed();
    return listEnrollments(env, new URL(request.url).searchParams.get('status') ?? 'pending');
  }

  if (path === '/v1/admin/enrollments/purge') {
    if (method !== 'POST') return methodNotAllowed();
    if (actor.kind !== 'operator') {
      return errorResponse(403, 'forbidden', 'enrollment purge is operator-only');
    }
    const counts = await purgeEnrollmentState(env);
    await recordAudit(env, actorLabel, 'enrollments.purge', null, { ...counts });
    return jsonResponse(counts);
  }

  // Budget-fuse recovery (#150): rebase the lifetime accepted-bytes
  // counter to actual R2 occupancy after deletes/expiry. Operator-
  // only — it changes the service's availability guardrail.
  if (path === '/v1/admin/fuse/recompute') {
    if (method !== 'POST') return methodNotAllowed();
    if (actor.kind !== 'operator') {
      return errorResponse(403, 'forbidden', 'fuse recovery is operator-only');
    }
    const result = await recomputeFuseFromBucket(env);
    if (result === null) {
      return errorResponse(
        409,
        'recompute_in_progress',
        'another fuse recompute is already running',
      );
    }
    await recordAudit(env, actorLabel, 'fuse.recompute', 'total_bytes', { ...result });
    return jsonResponse(result);
  }

  // Image review (#122): the corpus boundary. Operator-only for the
  // same reason as export — reviewing means reading every
  // contributor's photos, a broader remit than enrollment admins.
  if (path.startsWith('/v1/admin/review/')) {
    if (actor.kind !== 'operator') {
      return errorResponse(403, 'forbidden', 'the review surface is operator-only');
    }
    if (path === '/v1/admin/review/list') {
      if (method !== 'GET') return methodNotAllowed();
      return handleReviewList(request, env, actorLabel);
    }
    if (path === '/v1/admin/review/object') {
      if (method !== 'GET') return methodNotAllowed();
      return handleReviewObject(request, env, actorLabel);
    }
    if (path === '/v1/admin/review/history') {
      if (method !== 'GET') return methodNotAllowed();
      return handleReviewHistory(request, env, actorLabel);
    }
    if (path === '/v1/admin/review/approve') {
      if (method !== 'POST') return methodNotAllowed();
      return handleReviewDecision(env, body, 'approved');
    }
    if (path === '/v1/admin/review/reject') {
      if (method !== 'POST') return methodNotAllowed();
      return handleReviewDecision(env, body, 'rejected');
    }
    return notFound();
  }

  // M4's export half (#108): read-only corpus retrieval for the
  // operator script — the listing index, per-object metadata (the
  // resume check), and object bytes. Operator-only: the corpus is
  // the data program's whole holding (every device's photos and
  // records) — a broader read than the enrollment-bounded admin
  // remit, so the operator credential alone opens it.
  if (
    path === '/v1/admin/export/list' ||
    path === '/v1/admin/export/head' ||
    path === '/v1/admin/export/object'
  ) {
    if (method !== 'GET') return methodNotAllowed();
    if (actor.kind !== 'operator') {
      return errorResponse(403, 'forbidden', 'the export surface is operator-only');
    }
    if (path === '/v1/admin/export/list') return handleExportList(request, env, actorLabel);
    if (path === '/v1/admin/export/head') return handleExportHead(request, env, actorLabel);
    return handleExportObject(request, env, actorLabel);
  }

  const enrollmentMatch = ENROLLMENT_ACTION_PATH.exec(path);
  if (enrollmentMatch) {
    if (method !== 'POST') return methodNotAllowed();
    return decideEnrollment(env, enrollmentMatch[1], enrollmentMatch[2] as 'approve' | 'reject');
  }

  if (path === '/v1/admin/admins') {
    // #119: minting or listing admin credentials is the operator's
    // alone. A token/promoted admin that could mint a bearer token
    // would bypass the promotion second factor and survive its own
    // revocation — persistence outside the operator's grant.
    if (actor.kind !== 'operator') {
      return errorResponse(403, 'forbidden', 'admin credential management is operator-only');
    }
    if (method === 'POST') return createAdmin(env, body, actorLabel);
    if (method === 'GET') return listAdmins(env);
    return methodNotAllowed();
  }

  const deviceDataMatch = DEVICE_DATA_PATH.exec(path);
  if (deviceDataMatch) {
    if (method !== 'DELETE') return methodNotAllowed();
    // Incident purge is operator-only: it erases every device's
    // contributed bytes, a broader mutation than the
    // enrollment-bounded admin remit.
    if (actor.kind !== 'operator') {
      return errorResponse(403, 'forbidden', 'device data purge is operator-only');
    }
    return handleOperatorPurge(env, deviceDataMatch[1], actorLabel);
  }

  const deviceMatch = DEVICE_REVOKE_PATH.exec(path);
  if (deviceMatch) {
    if (method !== 'POST') return methodNotAllowed();
    return revokeDevice(env, deviceMatch[1], actorLabel);
  }

  const adminMatch = ADMIN_PATH.exec(path);
  if (adminMatch) {
    if (method !== 'DELETE') return methodNotAllowed();
    if (actor.kind !== 'operator') {
      return errorResponse(403, 'forbidden', 'admin credential management is operator-only');
    }
    return revokeAdmin(env, adminMatch[1], actorLabel);
  }

  return notFound();
}

// ---- handlers ----

/// GET /v1/admin/me — the actor echo (#49): which credential opened
/// the door. The app's verified-admin gate polls this when its
/// settings screen opens; a 401 from the router (requireAdmin
/// refused) is the "no". Side-effect free, quota free. Carries
/// `pendingEnrollments` — the count the thin app shows on its
/// admin tile ("N requests waiting"), mirroring the pending
/// list's own filter (expired-but-unlazily-marked rows included,
/// exactly what the list would display).
async function me(env: Env, actor: AdminActor): Promise<Response> {
  const counted = await env.DB.prepare(
    `SELECT COUNT(*) AS count FROM enrollments WHERE status = 'pending'`,
  ).first<{ count: number }>();
  const pendingEnrollments = counted?.count ?? 0;
  if (actor.kind === 'operator') {
    return jsonResponse({ kind: 'operator', pendingEnrollments });
  }
  const body: {
    kind: 'admin';
    adminId: string;
    deviceId?: string;
    pendingEnrollments: number;
  } = { kind: 'admin', adminId: actor.adminId, pendingEnrollments };
  if (actor.deviceId !== undefined) body.deviceId = actor.deviceId;
  return jsonResponse(body);
}

async function createCodes(env: Env, body: Uint8Array, actorLabel: string): Promise<Response> {
  let value: unknown;
  try {
    value = JSON.parse(new TextDecoder().decode(body));
  } catch {
    return unprocessable('body is not valid JSON');
  }
  const parsed = createCodesSchema.safeParse(value);
  if (!parsed.success) {
    return unprocessable('code generation body failed validation', parsed.error.issues);
  }

  const now = Math.floor(Date.now() / 1000);
  const expiresAt = now + parsed.data.ttlSeconds;
  const codes: { code: string; expiresAt: number }[] = [];
  for (let i = 0; i < parsed.data.count; i++) {
    const code = generateEnrollmentCode();
    await env.DB.prepare(
      `INSERT INTO enrollment_codes (code_hash, created_at, expires_at, created_by)
       VALUES (?, ?, ?, ?)`,
    )
      .bind(await codeHash(code), now, expiresAt, actorLabel)
      .run();
    codes.push({ code, expiresAt });
  }
  return jsonResponse({ codes }, 201);
}

async function listCodes(env: Env): Promise<Response> {
  const { results } = await env.DB.prepare(
    `SELECT code_hash, created_at, expires_at, used_by, used_at, revoked, created_by
     FROM enrollment_codes ORDER BY created_at DESC LIMIT 500`,
  ).run();
  return jsonResponse({ codes: results });
}

async function revokeCode(env: Env, hash: string): Promise<Response> {
  const res = await env.DB.prepare(
    `UPDATE enrollment_codes SET revoked = 1
     WHERE code_hash = ? AND used_at IS NULL AND revoked = 0`,
  )
    .bind(hash)
    .run();
  if (res.meta.rows_written === 0) {
    // Unknown, already revoked — or already redeemed, which must not
    // silently succeed: a used code did enroll someone.
    const row = await env.DB.prepare('SELECT used_at FROM enrollment_codes WHERE code_hash = ?')
      .bind(hash)
      .first<{ used_at: number | null }>();
    if (row === null) return notFound();
    if (row.used_at !== null) return codeAlreadyUsed();
    return new Response(null, { status: 204 }); // idempotent re-revoke
  }
  return new Response(null, { status: 204 });
}

async function listEnrollments(env: Env, status: string): Promise<Response> {
  if (!['pending', 'approved', 'rejected', 'expired', 'all'].includes(status)) {
    return unprocessable('status must be pending|approved|rejected|expired|all');
  }
  const filter = status === 'all' ? '' : 'WHERE status = ?';
  const stmt = env.DB.prepare(
    `SELECT device_id, public_key, status, platform, app_version,
            created_at, expires_at, decided_at, code_hash
     FROM enrollments ${filter} ORDER BY created_at DESC LIMIT 500`,
  );
  const { results } = status === 'all' ? await stmt.bind().run() : await stmt.bind(status).run();
  return jsonResponse({ enrollments: results });
}

async function decideEnrollment(
  env: Env,
  deviceId: string,
  action: 'approve' | 'reject',
): Promise<Response> {
  const enrollment = await getEnrollmentByDevice(env.DB, deviceId);
  if (enrollment === null) return notFound();

  if (enrollment.status !== 'pending') {
    // Re-rejecting a rejected row stays idempotent; every other
    // non-pending state is a false success waiting to happen — an
    // approved enrollment is a live device, and reject does not
    // revoke it (#119 SEC-119-15).
    if (action === 'reject' && enrollment.status === 'rejected') {
      return new Response(null, { status: 204 });
    }
    return errorResponse(409, 'already_decided', `enrollment is ${enrollment.status}, not pending`);
  }

  if (action === 'reject') {
    const now = Math.floor(Date.now() / 1000);
    await markEnrollment(env.DB, enrollment.public_key, 'pending', 'rejected', now);
    return new Response(null, { status: 204 });
  }

  // Sticky deletion: approving a dead identity would revive it.
  const device = await getDevice(env.DB, deviceId);
  if (device !== null && (device.revoked === 1 || device.deleted_at !== null)) {
    return identityDead();
  }

  const cap = await consumeApproval(env);
  if (!cap.ok) {
    return errorResponse(
      429,
      'enrollment_cap_reached',
      'global daily enrollment cap reached; retries at next UTC midnight',
      {},
      { 'retry-after': String(cap.retryAfterSeconds) },
    );
  }

  const now = Math.floor(Date.now() / 1000);
  const flipped = await markEnrollment(env.DB, enrollment.public_key, 'pending', 'approved', now);
  if (flipped) {
    await upsertDevice(
      env.DB,
      {
        deviceId: enrollment.device_id,
        publicKey: enrollment.public_key,
        platform: enrollment.platform,
        appVersion: enrollment.app_version,
      },
      now,
    );
  }
  // rows_written === 0: a concurrent decision won the flip — the
  // outcome (an approved enrollment + devices row) already holds.
  return new Response(null, { status: 204 });
}

async function createAdmin(env: Env, body: Uint8Array, actorLabel: string): Promise<Response> {
  let value: unknown;
  try {
    value = JSON.parse(new TextDecoder().decode(body));
  } catch {
    return unprocessable('body is not valid JSON');
  }
  const parsed = createAdminSchema.safeParse(value);
  if (!parsed.success) {
    return unprocessable('admin creation body failed validation', parsed.error.issues);
  }

  const now = Math.floor(Date.now() / 1000);
  const adminId = crypto.randomUUID();

  if (parsed.data.kind === 'token') {
    const token = generateAdminToken();
    await env.DB.prepare(
      `INSERT INTO admins (admin_id, kind, token_hash, created_at, created_by)
       VALUES (?, 'token', ?, ?, ?)`,
    )
      .bind(adminId, await sha256Hex(TEXT.encode(token)), now, actorLabel)
      .run();
    // The token is shown exactly once — only its hash is stored.
    return jsonResponse({ adminId, token }, 201);
  }

  const device = await getDevice(env.DB, parsed.data.deviceId);
  if (device === null || device.revoked === 1 || device.deleted_at !== null) {
    return unprocessable('deviceId is not a live registered device');
  }

  // Promote-and-mint: the row plus the secret are the grant's two
  // halves, so a misdirected promotion stays inert until the
  // operator hands the secret over. A live row that already holds a
  // secret is refused — rotation is revoke-admin + re-promote (the
  // no-un-revoke culture; a live secret must never be silently
  // replaced). A secretless live row (promoted before 2026-12-21)
  // is upgraded in place: same admin_id, same history, one secret.
  const existing = await env.DB.prepare(
    `SELECT admin_id, secret_hash FROM admins
     WHERE kind = 'device' AND device_id = ? AND revoked_at IS NULL`,
  )
    .bind(parsed.data.deviceId)
    .first<{ admin_id: string; secret_hash: string | null }>();
  if (existing !== null && existing.secret_hash !== null) {
    return errorResponse(
      409,
      'admin_already_promoted',
      'this device already holds a live promotion secret; revoke the admin row to rotate it',
    );
  }
  const secret = generateAdminToken();
  const secretHash = await sha256Hex(TEXT.encode(secret));
  if (existing === null) {
    await env.DB.prepare(
      `INSERT INTO admins (admin_id, kind, device_id, secret_hash, created_at, created_by)
       VALUES (?, 'device', ?, ?, ?, ?)`,
    )
      .bind(adminId, parsed.data.deviceId, secretHash, now, actorLabel)
      .run();
    // The secret is shown exactly once — only its hash is stored.
    return jsonResponse({ adminId, secret }, 201);
  }
  await env.DB.prepare(
    `UPDATE admins SET secret_hash = ?, created_by = COALESCE(created_by, ?) WHERE admin_id = ?`,
  )
    .bind(secretHash, actorLabel, existing.admin_id)
    .run();
  return jsonResponse({ adminId: existing.admin_id, secret }, 200);
}

async function listAdmins(env: Env): Promise<Response> {
  const { results } = await env.DB.prepare(
    `SELECT admin_id, kind, device_id, created_at, created_by, revoked_at, revoked_by
     FROM admins ORDER BY created_at DESC LIMIT 500`,
  ).run();
  return jsonResponse({ admins: results });
}

/// POST /v1/admin/devices/{deviceId}/revoke — the operator's kill
/// switch for one device (M3): the devices.revoked flag exists but
/// nothing set it until now. Bounded like every admin action — it
/// flips one flag; the auth checks on /v1/runs and the image PUT
/// do the refusing. Idempotent; revoking a deleted device is
/// allowed (both flags set, harmless). No un-revoke: revocation is
/// the emergency brake, and undoing it is a deliberate row edit if
/// it is ever truly needed.
async function revokeDevice(env: Env, deviceId: string, actorLabel: string): Promise<Response> {
  const device = await getDevice(env.DB, deviceId);
  if (device === null) return notFound();
  // The audit trail every other admin mutation carries (codes have
  // created_by, admins and enrollments their timestamps): who
  // flipped the switch, when.
  await env.DB.prepare(
    `UPDATE devices SET revoked = 1, revoked_at = ?, revoked_by = ? WHERE device_id = ?`,
  )
    .bind(Math.floor(Date.now() / 1000), actorLabel, deviceId)
    .run();
  return new Response(null, { status: 204 });
}

async function revokeAdmin(env: Env, adminId: string, actorLabel: string): Promise<Response> {
  const res = await env.DB.prepare(
    `UPDATE admins SET revoked_at = ?, revoked_by = ?
     WHERE admin_id = ? AND revoked_at IS NULL`,
  )
    .bind(Math.floor(Date.now() / 1000), actorLabel, adminId)
    .run();
  if (res.meta.rows_written === 0) {
    const row = await env.DB.prepare('SELECT admin_id FROM admins WHERE admin_id = ?')
      .bind(adminId)
      .first();
    if (row === null) return notFound();
    return new Response(null, { status: 204 }); // idempotent re-revoke
  }
  return new Response(null, { status: 204 });
}
