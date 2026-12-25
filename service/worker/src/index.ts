/// Router (docs/DATA_SERVICE.md, "Endpoints").
///
/// M1: health, register, runs. M2: image PUT. Enrollment procedure
/// (#36): two-door register, enrollment-status polling, the admin
/// surface. M3: delete-my-data, device revocation (admin). Stats:
/// pending.

import { requireAppBearer } from './auth';
import { handleAdmin, requireAdmin } from './admin';
import { handleEnrollmentStatus } from './enrollment';
import type { Env } from './env';
import { MAX_ADMIN_BYTES, SERVICE_VERSION } from './env';
import { handleDeleteData } from './delete';
import { handleRegister } from './register';
import { handleImagePut, handleRuns } from './runs';
import { handleStats } from './stats';
import {
  contentLengthExceeds,
  errorResponse,
  jsonResponse,
  methodNotAllowed,
  notFound,
  secretsMisconfigured,
  secretsMissing,
  serviceDisabled,
  tooLarge,
  unauthorized,
} from './http';

function isDisabled(env: Env): boolean {
  return env.DISABLED === 'true' || env.DISABLED === '1';
}

/** Required secrets that are unset or empty (2026-12-19 security
 * review). Without them every bearer-authed route fails CLOSED but
 * SILENTLY — the compares in auth.ts/admin.ts hash the presented
 * token against `TEXT.encode(undefined)`, the empty string, so
 * every real token mismatches and the surface answers 401 forever,
 * indistinguishable from a rotation failure. (The scarier variant —
 * an empty bearer value matching the empty secret — is unreachable
 * over HTTP: Fetch header normalization strips the trailing space,
 * so `Bearer ` reads as "Bearer".) The router answers a named 503
 * instead: one request tells the operator which secret to set, the
 * same fail-loudly-not-silently posture #54 gave the app build. */
function missingSecrets(env: Env): string[] {
  const missing: string[] = [];
  if (!env.APP_TOKEN) missing.push('APP_TOKEN');
  if (!env.OPERATOR_TOKEN) missing.push('OPERATOR_TOKEN');
  return missing;
}

/** Configuration that is present but unsafe (#119): a short operator
 *  token is guessable, and an operator token equal to either app-token
 *  generation turns the extractable app bearer into full operator
 *  access. Fail closed and loudly, like the missing-secret guard. */
function misconfiguredSecrets(env: Env): string[] {
  const problems: string[] = [];
  if (env.OPERATOR_TOKEN.length < 32) {
    problems.push('OPERATOR_TOKEN must be at least 32 characters');
  }
  const appTokens = [env.APP_TOKEN, env.APP_TOKEN_PREVIOUS].filter(
    (token): token is string => token !== undefined && token !== '',
  );
  if (appTokens.includes(env.OPERATOR_TOKEN)) {
    problems.push('OPERATOR_TOKEN must differ from APP_TOKEN and APP_TOKEN_PREVIOUS');
  }
  return problems;
}

/** PUT /v1/runs/{runId}/image — strict UUID: malformed ids die at the
 * router, and only the server ever derives object keys. */
const RUN_IMAGE_PATH =
  /^\/v1\/runs\/([0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12})\/image$/;

export default {
  async fetch(request: Request, env: Env, _ctx: ExecutionContext): Promise<Response> {
    const path = new URL(request.url).pathname;

    try {
      if (path === '/v1/health') {
        return jsonResponse({ version: SERVICE_VERSION });
      }

      // The codeless door's missing half: a random installer whose
      // request sits pending needs a path to the operator. Static
      // public config (OPERATOR_CONTACT_URL, a [vars] value), so —
      // like health — it rides before the kill switch and the
      // secrets check: it is exactly the "how do I reach a human"
      // escape hatch, most useful when the service is unreachable
      // or disabled, and it reads no secret and no PII.
      if (path === '/v1/operator') {
        if (request.method !== 'GET') return methodNotAllowed();
        return jsonResponse({ contactUrl: env.OPERATOR_CONTACT_URL ?? null });
      }

      // Kill switch (everything but health).
      if (isDisabled(env)) return serviceDisabled();

      // Missing secrets fail closed and loudly (everything but
      // health) — see missingSecrets for the failure modes.
      const missing = missingSecrets(env);
      if (missing.length > 0) return secretsMissing(missing);
      const misconfigured = misconfiguredSecrets(env);
      if (misconfigured.length > 0) return secretsMisconfigured(misconfigured);

      // The operator's budget-fuse readout (#120). Operator-only:
      // it is the same control-plane credential as the admin
      // surface, but it is not a device/admin read.
      if (path === '/v1/stats') {
        if (request.method !== 'GET') return methodNotAllowed();
        const actor = await requireAdmin(request, env, new Uint8Array());
        if (actor === null) return unauthorized();
        if (actor.kind !== 'operator') {
          return errorResponse(403, 'forbidden', 'the stats surface is operator-only');
        }
        return handleStats(env);
      }

      if (path === '/v1/register') {
        if (request.method !== 'POST') return methodNotAllowed();
        if (!(await requireAppBearer(request, env))) return unauthorized();
        return handleRegister(request, env);
      }

      if (path === '/v1/enrollment/status') {
        if (request.method !== 'GET') return methodNotAllowed();
        if (!(await requireAppBearer(request, env))) return unauthorized();
        return handleEnrollmentStatus(request, env);
      }

      if (path.startsWith('/v1/admin/')) {
        // Bodies are read once here and threaded through: requireAdmin
        // verifies device signatures over exactly these bytes. The
        // Content-Length pre-check rejects an over-cap body before it
        // is buffered (#119 SEC-119-25).
        if (contentLengthExceeds(request, MAX_ADMIN_BYTES)) return tooLarge(MAX_ADMIN_BYTES);
        const body = new Uint8Array(await request.arrayBuffer());
        if (body.byteLength > MAX_ADMIN_BYTES) return tooLarge(MAX_ADMIN_BYTES);
        const actor = await requireAdmin(request, env, body);
        if (actor === null) return unauthorized();
        return handleAdmin(request, env, path, body, actor);
      }

      const imageMatch = RUN_IMAGE_PATH.exec(path);
      if (imageMatch) {
        if (request.method !== 'PUT') return methodNotAllowed();
        if (!(await requireAppBearer(request, env))) return unauthorized();
        return handleImagePut(request, env, imageMatch[1]);
      }

      if (path === '/v1/data') {
        if (request.method !== 'DELETE') return methodNotAllowed();
        if (!(await requireAppBearer(request, env))) return unauthorized();
        return handleDeleteData(request, env);
      }

      if (path === '/v1/runs') {
        if (request.method !== 'POST') return methodNotAllowed();
        if (!(await requireAppBearer(request, env))) return unauthorized();
        return handleRuns(request, env);
      }

      return notFound();
    } catch (error) {
      console.error('unhandled error', path, error);
      return jsonResponse({ error: { code: 'internal', message: 'unhandled error' } }, 500);
    }
  },
};
