/// POST /v1/runs — bearer + device signature (docs/WORKER_DESIGN.md).
///
/// Flow: read body (≤ 64 KiB) → device lookup → timestamp skew →
/// Ed25519 verify → zod validation → head-first idempotency →
/// quota (atomic guarded increment) → R2 put → 201 {runId}.
///
/// Idempotency: the R2 key is `runs/<deviceId>/<runId>.json`, so a
/// retried upload overwrites the same object. The put carries the
/// body's sha256 as custom metadata; when the key already exists
/// with the same hash, the retry is a free 201 — quota untouched.
///
/// The budget fuse counts stored bytes; its 503 enforcement point
/// is the M2 image PUT, not this endpoint (records are KBs).

import {
  parseDeviceAuthHeaders,
  sha256Hex,
  timestampWithinSkew,
  verifyDeviceSignature,
} from './auth';
import { getDevice } from './devices';
import type { Env } from './env';
import { MAX_RUN_BYTES } from './env';
import {
  badRequest,
  forbidden,
  quotaExceeded,
  tooLarge,
  unauthorized,
  unprocessable,
  jsonResponse,
} from './http';
import { consumeRunQuota } from './quotas';
import { runRecordSchema } from './record';

export function runKey(deviceId: string, runId: string): string {
  return `runs/${deviceId}/${runId}.json`;
}

export async function handleRuns(request: Request, env: Env): Promise<Response> {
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
  return jsonResponse({ runId: record.runId }, 201);
}
