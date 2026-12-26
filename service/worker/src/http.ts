/// Small response helpers. JSON in, JSON out (docs/DATA_SERVICE.md).

export function jsonResponse(
  body: unknown,
  status = 200,
  headers: Record<string, string> = {},
): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: { 'content-type': 'application/json', ...headers },
  });
}

/** The uniform error body: `{error: {code, message, ...}}`. */
export function errorResponse(
  status: number,
  code: string,
  message: string,
  extra: Record<string, unknown> = {},
  headers: Record<string, string> = {},
): Response {
  return jsonResponse({ error: { code, message, ...extra } }, status, headers);
}

export const unauthorized = () =>
  errorResponse(401, 'unauthorized', 'missing or invalid credentials');
export const forbidden = () => errorResponse(403, 'forbidden', 'device is revoked or deleted');
export const notFound = () => errorResponse(404, 'not_found', 'no such endpoint');
export const runNotFound = () =>
  errorResponse(404, 'run_not_found', 'no run record for this device and runId');
export const methodNotAllowed = () =>
  errorResponse(405, 'method_not_allowed', 'wrong method for this endpoint');
export const tooLarge = (max: number) =>
  errorResponse(413, 'payload_too_large', `body exceeds ${max} bytes`);
export const badRequest = (message: string) => errorResponse(400, 'bad_request', message);
export const unprocessable = (message: string, issues?: unknown) =>
  errorResponse(422, 'unprocessable', message, issues === undefined ? {} : { issues });
export const serviceDisabled = () =>
  errorResponse(503, 'service_disabled', 'the collection service is disabled');
export const imageUploadsDisabled = () =>
  errorResponse(503, 'image_uploads_disabled', 'image uploads are paused by the operator');
export const secretsMissing = (names: string[]) =>
  errorResponse(
    503,
    'secrets_missing',
    `worker secrets not set: ${names.join(', ')} — set each with wrangler secret put, then redeploy`,
  );
export const secretsMisconfigured = (problems: string[]) =>
  errorResponse(503, 'secrets_misconfigured', `worker secrets are unsafe: ${problems.join('; ')}`);
export const budgetExceeded = () =>
  errorResponse(503, 'budget_exceeded', 'storage budget fuse reached; image uploads paused');
export const quotaExceeded = (retryAfterSeconds: number) =>
  errorResponse(
    429,
    'quota_exceeded',
    'daily device quota exhausted; retries at next UTC midnight',
    {},
    { 'retry-after': String(retryAfterSeconds) },
  );
export const ipRateLimited = (retryAfterSeconds: number) =>
  errorResponse(
    429,
    'rate_limited',
    'too many enrollment attempts from this address today',
    {},
    { 'retry-after': String(retryAfterSeconds) },
  );
export const enrollmentCapReached = (retryAfterSeconds: number) =>
  errorResponse(
    429,
    'enrollment_cap_reached',
    'global daily enrollment cap reached; retries at next UTC midnight',
    {},
    { 'retry-after': String(retryAfterSeconds) },
  );
export const invalidEnrollmentCode = () =>
  errorResponse(403, 'invalid_enrollment_code', 'code is unknown, used, revoked, or expired');
export const identityDead = () =>
  errorResponse(
    409,
    'identity_dead',
    'deviceId is revoked or deleted; approval is refused (sticky deletion)',
  );
export const codeAlreadyUsed = () =>
  errorResponse(409, 'code_already_used', 'enrollment code has been redeemed; cannot revoke');

/// Rejects an over-cap body from its Content-Length before it is
/// buffered (#119 SEC-119-25). Chunked or unknown-length bodies are
/// bounded by [readBodyWithCap] instead, which stops at the cap and
/// cancels the stream rather than buffering the whole body.
export function contentLengthExceeds(request: Request, max: number): boolean {
  const raw = request.headers.get('content-length');
  if (raw === null) return false;
  const length = Number(raw);
  return Number.isFinite(length) && length > max;
}

export type CappedBody = { ok: true; bytes: Uint8Array } | { ok: false; status: 413 };

/// Reads at most `max` bytes. A declared over-cap Content-Length is
/// refused before reading; a chunked/unknown-length body is streamed
/// and cancelled as soon as it exceeds the cap, so it never gets
/// buffered whole (#119 residual). The returned bytes are exactly
/// what the caller hashes/parses.
export async function readBodyWithCap(request: Request, max: number): Promise<CappedBody> {
  if (contentLengthExceeds(request, max)) return { ok: false, status: 413 };
  if (request.body === null) return { ok: true, bytes: new Uint8Array() };

  const reader = request.body.getReader();
  const chunks: Uint8Array[] = [];
  let total = 0;
  try {
    for (;;) {
      const { done, value } = await reader.read();
      if (done) break;
      if (value === undefined) continue;
      total += value.byteLength;
      if (total > max) {
        try {
          await reader.cancel();
        } catch {
          // The stream may already be errored/closed; the 413 stands.
        }
        return { ok: false, status: 413 };
      }
      chunks.push(value);
    }
  } finally {
    reader.releaseLock();
  }

  const bytes = new Uint8Array(total);
  let offset = 0;
  for (const chunk of chunks) {
    bytes.set(chunk, offset);
    offset += chunk.byteLength;
  }
  return { ok: true, bytes };
}

/** Reads and parses a JSON body, bounded by `max` bytes. */
export async function readJsonBody(
  request: Request,
  max: number,
): Promise<{ ok: true; value: unknown } | { ok: false; status: number }> {
  const body = await readBodyWithCap(request, max);
  if (!body.ok) return body;
  try {
    return { ok: true, value: JSON.parse(new TextDecoder().decode(body.bytes)) };
  } catch {
    return { ok: false, status: 400 };
  }
}
