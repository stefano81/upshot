/// DELETE /v1/data — delete-my-data (docs/DATA_SERVICE.md
/// "Endpoints"; the GDPR right). Bearer + device signature: the
/// strong proof-of-key request — the same key that uploaded the
/// data asks for its erasure.
///
/// Unlike /v1/runs, a dead identity (revoked, or already deleted)
/// may still delete, deliberately: the right applies after
/// revocation, and the idempotent repeat needs the signature to
/// verify after the first deletion stamped the row. Sticky deletion
/// is unchanged: the row keeps its key and deleted_at, and register
/// refuses dead identities — a fresh keypair is the only way back
/// in.

import { recordAudit } from './audit';
import { parseDeviceAuthHeaders, timestampWithinSkew, verifyDeviceSignature } from './auth';
import { getDevice } from './devices';
import type { Env } from './env';
import { jsonResponse, unauthorized } from './http';

export async function handleDeleteData(request: Request, env: Env): Promise<Response> {
  const headers = parseDeviceAuthHeaders(request);
  if (headers === null) return unauthorized();

  // The row must exist — the signature needs its public key — but
  // revoked/deleted are not refused here (see the module doc).
  const device = await getDevice(env.DB, headers.deviceId);
  if (device === null) return unauthorized();

  if (!timestampWithinSkew(headers.timestamp)) return unauthorized();

  const validSignature = await verifyDeviceSignature({
    method: request.method,
    path: new URL(request.url).pathname,
    body: new Uint8Array(0), // DELETE carries no body
    timestamp: headers.timestamp,
    signatureBase64: headers.signature,
    publicKeySpkiBase64: device.public_key,
  });
  if (!validSignature) return unauthorized();

  // Stamp the row BEFORE wiping: no new upload can then pass the
  // auth gate (runs/image PUTs refuse dead identities). Writes that
  // already passed the gate are covered by the upload handlers'
  // post-write guard (runs.ts): if the stamp lands before their R2
  // put, the guard removes the object. The sweep handles everything
  // already written; the guard handles the in-flight tail. Together
  // they make the 200 mean gone. Idempotent: an already-stamped row
  // re-stamps; the objects are already gone either way.
  await env.DB.prepare(
    `UPDATE devices SET deleted_at = ? WHERE device_id = ? AND deleted_at IS NULL`,
  )
    .bind(Math.floor(Date.now() / 1000), headers.deviceId)
    .run();

  const objectsDeleted = await wipeDeviceData(env, headers.deviceId);
  return jsonResponse({ objectsDeleted });
}

/// Erases every object a device contributed — run records, pending
/// quarantine, the approved corpus, legacy pre-quarantine images —
/// plus its review-audit rows. Shared by the device-signed
/// delete-my-data path and the operator-only incident purge (#123).
///
/// R2 list pages at 1000 objects; delete accepts exactly that many
/// keys per call. The sweep repeats until every prefix lists empty.
/// A write that already passed the upload auth check but lands after
/// the final listing is removed by the upload handler's post-write
/// guard (runs.ts), which re-reads the device after its R2 put.
export async function wipeDeviceData(env: Env, deviceId: string): Promise<number> {
  let deleted = 0;
  for (;;) {
    let found = 0;
    for (const prefix of [
      `runs/${deviceId}/`,
      `quarantine/${deviceId}/`,
      `corpus/${deviceId}/`,
      `imgs/${deviceId}/`,
    ]) {
      let cursor: string | undefined;
      do {
        const page = await env.BUCKET.list({ prefix, cursor });
        if (page.objects.length > 0) {
          await env.BUCKET.delete(page.objects.map((object) => object.key));
          found += page.objects.length;
        }
        cursor = page.truncated ? page.cursor : undefined;
      } while (cursor !== undefined);
    }
    if (found === 0) {
      // The review audit is personal data too (device/run/artifact
      // identifiers); the erasure right covers it. R2 is already
      // empty, so this is the final step before the caller answers.
      await env.DB.prepare('DELETE FROM image_reviews WHERE device_id = ?').bind(deviceId).run();
      return deleted;
    }
    deleted += found;
  }
}

/// Operator-only incident purge (#123): the same complete wipe as
/// delete-my-data, without the device signature — the operator is
/// responding to abuse, not exercising the contributor's GDPR right.
/// Revocation is a separate, deliberately explicit step.
export async function handleOperatorPurge(
  env: Env,
  deviceId: string,
  actor: string,
): Promise<Response> {
  // Tombstone first: even a purge that fails mid-sweep leaves the
  // record that it was attempted, distinct from the image_reviews
  // rows the wipe removes (#119 SEC-119-05).
  await recordAudit(env, actor, 'device.purge', deviceId, { phase: 'started' });
  const objectsDeleted = await wipeDeviceData(env, deviceId);
  await recordAudit(env, actor, 'device.purge', deviceId, {
    phase: 'completed',
    objectsDeleted,
  });
  return jsonResponse({ objectsDeleted });
}
