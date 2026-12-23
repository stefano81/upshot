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
  // auth gate (runs/image PUTs refuse dead identities), so the set
  // of objects that can still appear is finite — whatever was
  // already in flight. The wipe sweeps until every prefix lists
  // empty, so an in-flight put landing between pages cannot
  // survive a reported-complete erasure (the 200 must mean gone).
  // Idempotent: an already-stamped row re-stamps; the objects are
  // already gone either way.
  await env.DB.prepare(
    `UPDATE devices SET deleted_at = ? WHERE device_id = ? AND deleted_at IS NULL`,
  )
    .bind(Math.floor(Date.now() / 1000), headers.deviceId)
    .run();

  // Wipe every prefix, label records and images alike — the right
  // covers everything the device contributed: run records, pending
  // quarantine, the approved corpus, and the legacy pre-quarantine
  // images. R2 list pages at 1000 objects; delete accepts exactly
  // that many keys per call.
  let deleted = 0;
  for (;;) {
    let found = 0;
    for (const prefix of [
      `runs/${headers.deviceId}/`,
      `quarantine/${headers.deviceId}/`,
      `corpus/${headers.deviceId}/`,
      `imgs/${headers.deviceId}/`,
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
      // empty, so this is the final step before the 200.
      await env.DB.prepare('DELETE FROM image_reviews WHERE device_id = ?')
        .bind(headers.deviceId)
        .run();
      return jsonResponse({ objectsDeleted: deleted });
    }
    deleted += found;
  }
}
