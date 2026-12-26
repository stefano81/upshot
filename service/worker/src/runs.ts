/// POST /v1/runs, PUT /v1/runs/{runId}/image — bearer + device
/// signature (docs/DATA_SERVICE.md).
///
/// Run flow: read body (≤ 64 KiB) → device lookup → timestamp skew →
/// Ed25519 verify → zod validation → head-first idempotency →
/// quota (atomic guarded increment) → R2 put → 201 {runId}.
///
/// Image flow (M2, quarantine since #122): read body (≤ 512 KiB) →
/// same auth → head-first idempotency → fetch the record, verify
/// sha256(body) against its photo.artifactHash → sanitize (APP1/COM
/// marker drop, 422 when unparseable) → quota (fuse first, then daily
/// bytes, on the sanitized length) → R2 put into `quarantine/` → 201
/// {runId}. The artifact is not corpus until an operator promotes it
/// into `corpus/` (review.ts); export reads only that prefix.
///
/// Idempotency: the R2 key is `runs/<deviceId>/<runId>.json`, so a
/// retried upload overwrites the same object. The put carries the
/// body's sha256 as custom metadata; when the key already exists
/// with the same hash, the retry is a free 201 — quota untouched.
///
/// The budget fuse counts stored bytes; its 503 enforcement point
/// is the image PUT, not the record POST (records are KBs).

import {
  parseDeviceAuthHeaders,
  sha256Hex,
  timestampWithinSkew,
  verifyDeviceSignature,
} from './auth';
import { getDevice } from './devices';
import type { Env } from './env';
import { MAX_IMAGE_BYTES, MAX_RUN_BYTES } from './env';
import { stripJpegMetadata } from './jpeg';
import {
  badRequest,
  budgetExceeded,
  contentLengthExceeds,
  forbidden,
  imageUploadsDisabled,
  quotaExceeded,
  runNotFound,
  tooLarge,
  unauthorized,
  unprocessable,
  jsonResponse,
} from './http';
import { consumeImageQuota, consumeRunQuota } from './quotas';
import { runRecordSchema, type RunRecord } from './record';

export function runKey(deviceId: string, runId: string): string {
  return `runs/${deviceId}/${runId}.json`;
}

/**
 * The write-side half of the erasure race (#146). The handler's
 * auth check is a point-in-time read; a delete can stamp the device
 * and finish its sweep before this write lands. Re-read after the
 * put and remove the object when the device is no longer active.
 *
 * Ordering proof: if the post-check sees an active device, the
 * delete stamp must come later, and the delete sweep (which starts
 * after the stamp) will see this object. If the stamp came first,
 * the post-check sees it and removes the object here. A missing row
 * or a D1 read failure fails closed — the client can retry.
 */
async function discardWriteIfDeviceInactive(
  env: Env,
  deviceId: string,
  key: string,
): Promise<boolean> {
  let active: boolean;
  try {
    const device = await getDevice(env.DB, deviceId);
    active = device !== null && device.revoked === 0 && device.deleted_at === null;
  } catch {
    active = false;
  }
  if (active) return false;
  await env.BUCKET.delete(key);
  return true;
}

export async function handleRuns(request: Request, env: Env): Promise<Response> {
  if (contentLengthExceeds(request, MAX_RUN_BYTES)) return tooLarge(MAX_RUN_BYTES);
  const body = new Uint8Array(await request.arrayBuffer());
  if (body.byteLength > MAX_RUN_BYTES) return tooLarge(MAX_RUN_BYTES);

  const headers = parseDeviceAuthHeaders(request);
  if (headers === null) return unauthorized();

  const device = await getDevice(env.DB, headers.deviceId);
  if (device === null) return unauthorized();
  if (device.revoked === 1 || device.deleted_at !== null) return forbidden();

  if (!timestampWithinSkew(headers.timestamp)) return unauthorized();

  const url = new URL(request.url);
  const validSignature = await verifyDeviceSignature({
    method: request.method,
    path: url.pathname,
    body,
    timestamp: headers.timestamp,
    signatureBase64: headers.signature,
    publicKeySpkiBase64: device.public_key,
  });
  if (!validSignature) return unauthorized();

  let value: unknown;
  try {
    value = JSON.parse(new TextDecoder().decode(body));
  } catch {
    return badRequest('body is not valid JSON');
  }

  const parsed = runRecordSchema.safeParse(value);
  if (!parsed.success) {
    return unprocessable('run record failed schema validation', parsed.error.issues);
  }
  const record = parsed.data;

  // The record may carry a deviceId (M2 fills it); if present it
  // must agree with the authenticated device.
  if (record.deviceId !== undefined && record.deviceId !== headers.deviceId) {
    return unprocessable('record deviceId does not match the authenticated device');
  }

  // The schema already pinned runId to a strict UUID, so the key
  // below is traversal-proof: only the server derives the full path.
  const key = runKey(headers.deviceId, record.runId);
  const bodyHash = await sha256Hex(body);

  const existing = await env.BUCKET.head(key);
  if (existing?.customMetadata?.sha256 === bodyHash) {
    // A verbatim retry: same key, same bytes. Free, quota untouched.
    return jsonResponse({ runId: record.runId }, 201);
  }

  const quota = await consumeRunQuota(env, headers.deviceId, body.byteLength);
  if (!quota.ok) return quotaExceeded(quota.retryAfterSeconds);

  await env.BUCKET.put(key, body, { customMetadata: { sha256: bodyHash } });
  if (await discardWriteIfDeviceInactive(env, headers.deviceId, key)) {
    return forbidden();
  }
  return jsonResponse({ runId: record.runId }, 201);
}

/** The approved corpus image key — written only by the operator
 *  review path (review.ts), read by export. */
export function corpusKey(deviceId: string, runId: string): string {
  return `corpus/${deviceId}/${runId}.jpg`;
}

/** The ingress key: every uploaded artifact waits here for review. */
export function quarantineKey(deviceId: string, runId: string): string {
  return `quarantine/${deviceId}/${runId}.jpg`;
}

/** The pre-quarantine corpus prefix. Objects here are legacy and
 *  unreviewed; export no longer reads them, and the review surface
 *  can promote or reject them. */
export function legacyImageKey(deviceId: string, runId: string): string {
  return `imgs/${deviceId}/${runId}.jpg`;
}

/** Backwards-compatible name for the approved corpus key. */
export const imageKey = corpusKey;

/**
 * PUT /v1/runs/{runId}/image — raw artifact bytes, verified against
 * the record's photo.artifactHash before storage: the stored image
 * is provably the one the record describes (end-to-end integrity).
 * The record must already exist — the app writes it first, so
 * orphaned images cannot (design: "R2 layout & lifecycle").
 */
export async function handleImagePut(request: Request, env: Env, runId: string): Promise<Response> {
  // #123: the image-only incident brake. Records, review, export,
  // and deletion stay available; only new image bytes are refused.
  if (env.IMAGE_UPLOADS_DISABLED === 'true' || env.IMAGE_UPLOADS_DISABLED === '1') {
    return imageUploadsDisabled();
  }

  if (contentLengthExceeds(request, MAX_IMAGE_BYTES)) return tooLarge(MAX_IMAGE_BYTES);
  const body = new Uint8Array(await request.arrayBuffer());
  if (body.byteLength > MAX_IMAGE_BYTES) return tooLarge(MAX_IMAGE_BYTES);

  const headers = parseDeviceAuthHeaders(request);
  if (headers === null) return unauthorized();

  const device = await getDevice(env.DB, headers.deviceId);
  if (device === null) return unauthorized();
  if (device.revoked === 1 || device.deleted_at !== null) return forbidden();

  if (!timestampWithinSkew(headers.timestamp)) return unauthorized();

  const url = new URL(request.url);
  const validSignature = await verifyDeviceSignature({
    method: request.method,
    path: url.pathname,
    body,
    timestamp: headers.timestamp,
    signatureBase64: headers.signature,
    publicKeySpkiBase64: device.public_key,
  });
  if (!validSignature) return unauthorized();

  const bodyHash = await sha256Hex(body);
  const key = quarantineKey(headers.deviceId, runId);

  // Head-first idempotency, mirroring handleRuns: bytes already
  // stored under any image prefix passed artifact-hash verification
  // on the way in, so a verbatim retry is a free 201 — quota
  // untouched. The corpus/legacy checks keep a retry from recreating
  // a quarantine object after promotion (or after the pre-quarantine
  // era's upload).
  for (const candidate of [
    key,
    corpusKey(headers.deviceId, runId),
    legacyImageKey(headers.deviceId, runId),
  ]) {
    const existing = await env.BUCKET.head(candidate);
    if (existing?.customMetadata?.sha256 === bodyHash) {
      return jsonResponse({ runId }, 201);
    }
  }

  // The record, keyed under the *authenticated* device — a foreign
  // runId simply 404s. Only the server derives the full path.
  const stored = await env.BUCKET.get(runKey(headers.deviceId, runId));
  if (stored === null) return runNotFound();

  let record: RunRecord;
  try {
    record = runRecordSchema.parse(JSON.parse(await stored.text()));
  } catch {
    // Stored records are schema-validated on ingress; unreachable,
    // defensive.
    return runNotFound();
  }

  const artifactHash = record.photo.artifactHash;
  if (artifactHash === undefined) {
    return unprocessable('record carries no photo.artifactHash to verify the image against');
  }
  if (bodyHash !== artifactHash) {
    return unprocessable('image sha256 does not match the record photo.artifactHash');
  }

  // Sanitize before storage (decided 2026-12-18): the artifactHash
  // above binds the RECEIVED bytes, and the strip is a no-op for
  // app-re-encoded artifacts — so stored === artifactHash bytes for
  // every legit client. Unparseable = out of contract (422), the
  // loud canary if the app's encoder ever regresses.
  const sanitized = stripJpegMetadata(body);
  if (!sanitized.ok) {
    return unprocessable('image is not a parseable JPEG');
  }

  const quota = await consumeImageQuota(env, headers.deviceId, sanitized.bytes.byteLength);
  if (!quota.ok) {
    return quota.kind === 'fuse' ? budgetExceeded() : quotaExceeded(quota.retryAfterSeconds);
  }

  await env.BUCKET.put(key, sanitized.bytes, {
    customMetadata: sanitized.stripped
      ? { sha256: bodyHash, stripped: 'true' }
      : { sha256: bodyHash },
  });
  if (await discardWriteIfDeviceInactive(env, headers.deviceId, key)) {
    return forbidden();
  }
  return jsonResponse({ runId }, 201);
}
