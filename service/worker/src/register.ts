/// POST /v1/register — bearer auth only (docs/WORKER_DESIGN.md).
///
/// Idempotent upsert. The client sends deviceId and publicKey both,
/// but the worker does not trust the pairing: deviceId must equal
/// hex(sha256(SPKI))[0:32] or the registration is refused.

import { z } from 'zod';
import { deviceIdFromSpki, base64Decode } from './auth';
import { deviceIdSchema } from './record';
import type { Env } from './env';
import { MAX_REGISTER_BYTES } from './env';
import { errorResponse, jsonResponse, readJsonBody, unprocessable } from './http';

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
});

export async function handleRegister(request: Request, env: Env): Promise<Response> {
  const body = await readJsonBody(request, MAX_REGISTER_BYTES);
  if (!body.ok)
    return body.status === 413
      ? errorResponse(413, 'payload_too_large', 'body exceeds 8 KiB')
      : unprocessable('body is not valid JSON');

  const parsed = registerBodySchema.safeParse(body.value);
  if (!parsed.success) {
    return unprocessable('registration body failed validation', parsed.error.issues);
  }

  const spki = base64Decode(parsed.data.publicKey);
  const looksLikeEd25519Spki =
    spki.byteLength === 44 && ED25519_SPKI_PREFIX.every((b, i) => spki[i] === b);
  if (!looksLikeEd25519Spki) {
    return unprocessable('publicKey must be base64 of a 44-byte Ed25519 SPKI');
  }

  // The pairing check: deviceId is derived, never trusted.
  const derived = await deviceIdFromSpki(spki);
  if (derived !== parsed.data.deviceId) {
    return unprocessable('deviceId does not match hex(sha256(publicKey))[0:32]');
  }

  const now = Math.floor(Date.now() / 1000);
  await env.DB.prepare(
    `INSERT INTO devices (device_id, public_key, platform, app_version, first_seen, last_seen)
     VALUES (?, ?, ?, ?, ?, ?)
     ON CONFLICT (device_id) DO UPDATE SET
       public_key  = excluded.public_key,
       platform    = excluded.platform,
       app_version = excluded.app_version,
       last_seen   = excluded.last_seen,
       deleted_at  = NULL`,
  )
    .bind(
      parsed.data.deviceId,
      parsed.data.publicKey,
      parsed.data.platform ?? null,
      parsed.data.appVersion ?? null,
      now,
      now,
    )
    .run();

  return new Response(null, { status: 204 });
}
