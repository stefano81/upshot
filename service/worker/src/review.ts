/// Operator-only image review (#122): the boundary between an
/// uploaded artifact and the training corpus.
///
/// New image PUTs land in `quarantine/`; export reads only `corpus/`.
/// Approval copies the exact bytes into `corpus/` after re-verifying
/// their hash against the run record, then removes the source. Legacy
/// `imgs/` objects predate the quarantine and are reviewable too —
/// they are never exported directly. Rejection deletes the source and
/// records the decision. Every decision is audited in D1 without any
/// image-derived personal data.
///
/// The whole surface is operator-only: reviewing means looking at
/// every contributor's photos, a broader read than the
/// enrollment-bounded admin remit.

import { z } from 'zod';
import { recordAudit } from './audit';
import { sha256Hex } from './auth';
import type { Env } from './env';
import { badRequest, errorResponse, jsonResponse, notFound, unprocessable } from './http';
import { stripJpegMetadata } from './jpeg';
import { deviceIdSchema, runIdSchema, runRecordSchema } from './record';
import { corpusKey, legacyImageKey, quarantineKey, runKey } from './runs';

const MAX_PAGE = 1000;

const REVIEW_KEY =
  /^(quarantine|imgs|corpus)\/([0-9a-f]{32})\/([0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12})\.jpg$/;

export type ReviewSource = 'quarantine' | 'legacy' | 'corpus';

export interface ReviewKeyParts {
  source: ReviewSource;
  deviceId: string;
  runId: string;
  key: string;
}

/** Parses a reviewable image key: new quarantine, legacy `imgs/`, or
 *  the approved corpus (the last for takedown/re-review). */
export function parseReviewKey(key: string): ReviewKeyParts | null {
  const match = REVIEW_KEY.exec(key);
  if (match === null) return null;
  const source: ReviewSource =
    match[1] === 'quarantine' ? 'quarantine' : match[1] === 'imgs' ? 'legacy' : 'corpus';
  return { source, deviceId: match[2], runId: match[3], key };
}

function sourcePrefix(source: 'quarantine' | 'legacy'): string {
  return source === 'quarantine' ? 'quarantine/' : 'imgs/';
}

function pageLimit(raw: string | null): number | null {
  if (raw === null) return MAX_PAGE;
  const limit = Number(raw);
  if (!Number.isInteger(limit) || limit < 1 || limit > MAX_PAGE) return null;
  return limit;
}

/** GET /v1/admin/review/list?source=quarantine|legacy&cursor=&limit= —
 *  one page of artifacts awaiting review. `quarantine` is the normal
 *  queue; `legacy` exposes pre-quarantine `imgs/` objects so the
 *  existing corpus can be reviewed rather than silently trusted. */
export async function handleReviewList(
  request: Request,
  env: Env,
  actor: string,
): Promise<Response> {
  const params = new URL(request.url).searchParams;
  const source = params.get('source') ?? 'quarantine';
  if (source !== 'quarantine' && source !== 'legacy') {
    return badRequest("source must be 'quarantine' or 'legacy'");
  }
  const limit = pageLimit(params.get('limit'));
  if (limit === null) return badRequest(`limit must be an integer in [1, ${MAX_PAGE}]`);

  let listed;
  try {
    listed = await env.BUCKET.list({
      prefix: sourcePrefix(source),
      cursor: params.get('cursor') ?? undefined,
      limit,
    });
  } catch {
    return badRequest('invalid cursor');
  }

  await recordAudit(env, actor, 'review.list', source, {
    objects: listed.objects.length,
    truncated: listed.truncated,
  });
  return jsonResponse({
    objects: listed.objects.map((object) => {
      const parts = parseReviewKey(object.key);
      return {
        key: object.key,
        source,
        deviceId: parts?.deviceId,
        runId: parts?.runId,
        size: object.size,
        uploaded: object.uploaded.toISOString(),
      };
    }),
    cursor: listed.truncated ? (listed.cursor ?? null) : null,
  });
}

/** GET /v1/admin/review/object?key=… — the bytes awaiting review.
 *  Shape-validated to the three image prefixes; the operator-only
 *  route is the authorization boundary. */
export async function handleReviewObject(
  request: Request,
  env: Env,
  actor: string,
): Promise<Response> {
  const key = new URL(request.url).searchParams.get('key');
  const parts = key === null ? null : parseReviewKey(key);
  if (parts === null) {
    return badRequest(
      'key must be quarantine/<deviceId>/<runId>.jpg, imgs/<deviceId>/<runId>.jpg, or corpus/<deviceId>/<runId>.jpg',
    );
  }
  const object = await env.BUCKET.get(parts.key);
  if (object === null) return notFound();

  await recordAudit(env, actor, 'review.object', parts.key);
  const metadata = object.customMetadata ?? {};
  const headers = new Headers({
    'content-type': 'image/jpeg',
    'x-r2-sha256': metadata.sha256 ?? '',
    'x-r2-uploaded': object.uploaded.toISOString(),
    'x-r2-source': parts.source,
  });
  if (metadata.stripped !== undefined) headers.set('x-r2-stripped', metadata.stripped);
  return new Response(object.body, { headers });
}

const decisionSchema = z.object({
  key: z.string().min(1).max(256),
  reason: z.string().trim().min(1).max(500).optional(),
});

/** POST /v1/admin/review/approve|reject — one artifact's decision. */
export async function handleReviewDecision(
  env: Env,
  body: Uint8Array,
  decision: 'approved' | 'rejected',
): Promise<Response> {
  let value: unknown;
  try {
    value = JSON.parse(new TextDecoder().decode(body));
  } catch {
    return badRequest('body is not valid JSON');
  }
  const parsed = decisionSchema.safeParse(value);
  if (!parsed.success)
    return unprocessable('review decision failed validation', parsed.error.issues);

  const source = parseReviewKey(parsed.data.key);
  if (source === null) {
    return badRequest(
      'key must be quarantine/<deviceId>/<runId>.jpg, imgs/<deviceId>/<runId>.jpg, or corpus/<deviceId>/<runId>.jpg',
    );
  }

  const recordObject = await env.BUCKET.get(runKey(source.deviceId, source.runId));
  if (recordObject === null) return notFound();
  let record;
  try {
    const recordJson = runRecordSchema.safeParse(JSON.parse(await recordObject.text()));
    if (!recordJson.success) return unprocessable('stored run record failed validation');
    record = recordJson.data;
  } catch {
    return unprocessable('stored run record is not valid JSON');
  }
  const artifactHash = record.photo.artifactHash;
  if (artifactHash === undefined) {
    return unprocessable('run record carries no photo.artifactHash');
  }

  if (decision === 'approved') {
    return approve(env, source, artifactHash);
  }
  return reject(env, source, artifactHash, parsed.data.reason);
}

async function approve(env: Env, source: ReviewKeyParts, artifactHash: string): Promise<Response> {
  const destination = corpusKey(source.deviceId, source.runId);
  const object = await env.BUCKET.get(source.key);

  if (object === null) {
    // Idempotent retry after a completed promotion: the source is
    // gone and the corpus object is the proof. Reconcile the audit
    // row rather than failing the repeat.
    const corpus = await env.BUCKET.head(destination);
    if (corpus?.customMetadata?.sha256 === artifactHash) {
      await recordDecision(env, source, artifactHash, 'approved');
      return new Response(null, { status: 204 });
    }
    return notFound();
  }

  let metadata = object.customMetadata ?? {};
  if (metadata.sha256 !== artifactHash) {
    return errorResponse(
      409,
      'artifact_mismatch',
      'image customMetadata sha256 does not match the run record artifactHash',
    );
  }
  let bytes: Uint8Array = new Uint8Array(await object.arrayBuffer());
  if (metadata.stripped !== 'true' && (await sha256Hex(bytes)) !== artifactHash) {
    return errorResponse(409, 'artifact_mismatch', 'image bytes do not hash to artifactHash');
  }

  // Legacy `imgs/` objects predate ingress sanitization (#122), so
  // approval is their one chance to drop APP1/EXIF/GPS before the
  // bytes become corpus (#119 SEC-119-12). The received-bytes hash
  // stays in customMetadata — it is the record's artifactHash — and
  // `stripped` records that stored bytes intentionally differ.
  if (source.source === 'legacy' && metadata.stripped !== 'true') {
    const sanitized = stripJpegMetadata(bytes);
    if (!sanitized.ok) {
      return unprocessable('legacy image is not a parseable JPEG');
    }
    if (sanitized.stripped) {
      bytes = sanitized.bytes;
      metadata = { ...metadata, stripped: 'true' };
    }
  }

  if (source.source !== 'corpus') {
    await env.BUCKET.put(destination, bytes, { customMetadata: metadata });
  }
  await recordDecision(env, source, artifactHash, 'approved');
  if (source.source !== 'corpus') {
    await env.BUCKET.delete(source.key);
  }
  return new Response(null, { status: 204 });
}

async function reject(
  env: Env,
  source: ReviewKeyParts,
  artifactHash: string,
  reason: string | undefined,
): Promise<Response> {
  const destination = corpusKey(source.deviceId, source.runId);
  if (source.source !== 'corpus') {
    const corpus = await env.BUCKET.head(destination);
    if (corpus !== null) {
      return errorResponse(
        409,
        'already_approved',
        'this run has an approved corpus image; reject that corpus key to remove it',
      );
    }
  }

  // The audit must name the artifact actually reviewed, not whatever
  // the record says now: a device can overwrite its run record after
  // uploading image A, and rejecting A must not be attributed to the
  // record's new hash B (#119 SEC-119-13).
  const sourceObject = await env.BUCKET.head(source.key);
  const sourceHash = sourceObject?.customMetadata?.sha256;
  if (sourceHash !== undefined && sourceHash !== artifactHash) {
    return errorResponse(
      409,
      'artifact_mismatch',
      'source object customMetadata sha256 does not match the run record artifactHash',
    );
  }
  const auditHash = sourceHash ?? artifactHash;

  if (source.source === 'corpus') {
    // Takedown: remove the approved bytes and any pending duplicates
    // so the same artifact cannot be re-promoted by a stale queue.
    await env.BUCKET.delete([
      destination,
      quarantineKey(source.deviceId, source.runId),
      legacyImageKey(source.deviceId, source.runId),
    ]);
  } else {
    await env.BUCKET.delete(source.key);
  }
  await recordDecision(env, source, auditHash, 'rejected', reason);
  return new Response(null, { status: 204 });
}

async function recordDecision(
  env: Env,
  source: ReviewKeyParts,
  artifactHash: string,
  decision: 'approved' | 'rejected',
  reason?: string,
): Promise<void> {
  // Idempotent retry: the same decision from the same source is
  // already the latest event. A state change — takedown followed by
  // re-approval, or a different source — appends a new event.
  const latest = await env.DB.prepare(
    `SELECT source, decision FROM image_reviews
     WHERE device_id = ? AND run_id = ? AND artifact_sha256 = ?
     ORDER BY decided_at DESC, id DESC LIMIT 1`,
  )
    .bind(source.deviceId, source.runId, artifactHash)
    .first<{ source: string; decision: string }>();
  if (latest?.source === source.source && latest.decision === decision) return;

  await env.DB.prepare(
    `INSERT INTO image_reviews
       (device_id, run_id, artifact_sha256, source, decision, decided_at, decided_by, reason)
     VALUES (?, ?, ?, ?, ?, ?, 'operator', ?)`,
  )
    .bind(
      source.deviceId,
      source.runId,
      artifactHash,
      source.source,
      decision,
      Math.floor(Date.now() / 1000),
      reason ?? null,
    )
    .run();
}

/** GET /v1/admin/review/history?deviceId=&runId= — the decision audit
 *  trail, newest first. Filters are optional; both are shape-checked. */
export async function handleReviewHistory(
  request: Request,
  env: Env,
  actor: string,
): Promise<Response> {
  const params = new URL(request.url).searchParams;
  const deviceId = params.get('deviceId');
  const runId = params.get('runId');
  if (deviceId !== null && !deviceIdSchema.safeParse(deviceId).success) {
    return badRequest('deviceId must be 32 lowercase hex characters');
  }
  if (runId !== null && !runIdSchema.safeParse(runId).success) {
    return badRequest('runId must be a UUID');
  }

  const clauses: string[] = [];
  const bindings: string[] = [];
  if (deviceId !== null) {
    clauses.push('device_id = ?');
    bindings.push(deviceId);
  }
  if (runId !== null) {
    clauses.push('run_id = ?');
    bindings.push(runId);
  }
  const where = clauses.length === 0 ? '' : `WHERE ${clauses.join(' AND ')}`;
  await recordAudit(env, actor, 'review.history', params.toString() || null);
  const { results } = await env.DB.prepare(
    `SELECT device_id, run_id, artifact_sha256, source, decision, decided_at, decided_by, reason
     FROM image_reviews ${where} ORDER BY decided_at DESC, id DESC LIMIT 500`,
  )
    .bind(...bindings)
    .run();
  return jsonResponse({ reviews: results });
}
