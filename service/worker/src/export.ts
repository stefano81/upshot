/// The M4 export endpoints (#108) — the operator's corpus
/// retrieval, read-only, riding the admin surface's auth (operator
/// bearer or promoted device admin — see requireAdmin). The
/// operator script (scripts/export.ts) pages the listing, joins
/// runs/ with corpus/ on (deviceId, runId), downloads, and verifies
/// hashes locally; the verification contract itself lives in
/// export-verify.ts, shared with that script so the workerd tests
/// cover both sides of the same logic.
///
/// The upload path's posture is "only the server derives keys";
/// these endpoints receive client-supplied keys, so shape
/// validation (parseExportKey) carries the posture instead — only
/// runs/ records and approved corpus/ images are served. Quarantine
/// and legacy `imgs/` objects are unreachable here by construction
/// (#122).

import { recordAudit } from './audit';
import { parseExportKey } from './export-verify';
import type { Env } from './env';
import { badRequest, jsonResponse, notFound } from './http';

/** R2's own page ceiling; the endpoint accepts a smaller `limit` so
 *  pagination is exercisable in tests. */
const MAX_PAGE = 1000;

function storePrefix(store: string): string | null {
  if (store === 'runs') return 'runs/';
  // `imgs` stays as a compatibility alias for the operator scripts;
  // the bytes it names live under corpus/ now (#122).
  if (store === 'corpus' || store === 'imgs') return 'corpus/';
  return null;
}

/** GET /v1/admin/export/list?store=runs|corpus&cursor=&limit= — one
 *  page of the store's listing: key, size, uploaded. R2's listing
 *  does NOT return customMetadata (only head/get do) — the listing
 *  is the index; the hashes come from the head/object endpoints.
 *  The cursor is R2's opaque continuation — pass it back verbatim. */
export async function handleExportList(
  request: Request,
  env: Env,
  actor: string,
): Promise<Response> {
  const params = new URL(request.url).searchParams;
  const store = params.get('store') ?? '';
  const prefix = storePrefix(store);
  if (prefix === null) return badRequest("store must be 'runs' or 'corpus'");

  let limit = MAX_PAGE;
  const limitParam = params.get('limit');
  if (limitParam !== null) {
    limit = Number(limitParam);
    if (!Number.isInteger(limit) || limit < 1 || limit > MAX_PAGE) {
      return badRequest(`limit must be an integer in [1, ${MAX_PAGE}]`);
    }
  }

  let listed;
  try {
    listed = await env.BUCKET.list({
      prefix,
      cursor: params.get('cursor') ?? undefined,
      limit,
    });
  } catch {
    return badRequest('invalid cursor');
  }

  await recordAudit(env, actor, 'export.list', store, {
    objects: listed.objects.length,
    truncated: listed.truncated,
  });
  return jsonResponse({
    objects: listed.objects.map((object) => ({
      key: object.key,
      size: object.size,
      uploaded: object.uploaded.toISOString(),
    })),
    cursor: listed.truncated ? (listed.cursor ?? null) : null,
  });
}

/** GET /v1/admin/export/head?key=<key> — the object's metadata as
 *  JSON: size, uploaded, and the upload-time customMetadata (the
 *  sha256, and `stripped` for sanitized images). The resume check's
 *  source: one request decides whether the bytes need fetching. */
export async function handleExportHead(
  request: Request,
  env: Env,
  actor: string,
): Promise<Response> {
  const parts = keyFromRequest(request);
  if (parts === null) {
    return badRequest('key must be runs/<deviceId>/<runId>.json or corpus/<deviceId>/<runId>.jpg');
  }
  const object = await env.BUCKET.head(parts.key);
  if (object === null) return notFound();
  await recordAudit(env, actor, 'export.head', parts.key);
  const metadata = object.customMetadata ?? {};
  return jsonResponse({
    key: parts.key,
    size: object.size,
    uploaded: object.uploaded.toISOString(),
    ...metadata,
  });
}

/** GET /v1/admin/export/object?key=<key> — one object's bytes with
 *  its metadata as headers (x-r2-sha256, x-r2-uploaded, and
 *  x-r2-stripped for sanitized images), so one request answers
 *  both "the bytes" and "what the bucket says about them". */
export async function handleExportObject(
  request: Request,
  env: Env,
  actor: string,
): Promise<Response> {
  const parts = keyFromRequest(request);
  if (parts === null) {
    return badRequest('key must be runs/<deviceId>/<runId>.json or corpus/<deviceId>/<runId>.jpg');
  }
  const object = await env.BUCKET.get(parts.key);
  if (object === null) return notFound();

  await recordAudit(env, actor, 'export.object', parts.key);
  const metadata = object.customMetadata ?? {};
  const headers = new Headers({
    'content-type': parts.store === 'runs' ? 'application/json' : 'image/jpeg',
    'x-r2-sha256': metadata.sha256 ?? '',
    'x-r2-uploaded': object.uploaded.toISOString(),
  });
  if (metadata.stripped !== undefined) {
    headers.set('x-r2-stripped', metadata.stripped);
  }
  return new Response(object.body, { headers });
}

/** The key query parameter, shape-validated — or null when the
 *  request did not carry a servable one. */
function keyFromRequest(request: Request): { key: string; store: 'runs' | 'corpus' } | null {
  const key = new URL(request.url).searchParams.get('key');
  if (key === null) return null;
  const parts = parseExportKey(key);
  if (parts === null) return null;
  return { key, store: parts.store };
}
