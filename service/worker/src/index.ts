/// Router (docs/DATA_SERVICE.md, "Endpoints").
///
/// M1: health, register, runs. M2: image PUT. Enrollment procedure
/// (#36): two-door register, enrollment-status polling, the admin
/// surface. M3: delete-my-data, device revocation (admin). Stats:
/// pending.

import { requireBearer } from './auth';
import { handleAdmin, requireAdmin } from './admin';
import { handleEnrollmentStatus } from './enrollment';
import type { Env } from './env';
import { MAX_ADMIN_BYTES, SERVICE_VERSION } from './env';
import { handleDeleteData } from './delete';
import { handleRegister } from './register';
import { handleImagePut, handleRuns } from './runs';
import {
  jsonResponse,
  methodNotAllowed,
  notFound,
  serviceDisabled,
  tooLarge,
  unauthorized,
} from './http';

function isDisabled(env: Env): boolean {
  return env.DISABLED === 'true' || env.DISABLED === '1';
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

      // Kill switch (everything but health).
      if (isDisabled(env)) return serviceDisabled();

      if (path === '/v1/register') {
        if (request.method !== 'POST') return methodNotAllowed();
        if (!(await requireBearer(request, env.APP_TOKEN))) return unauthorized();
        return handleRegister(request, env);
      }

      if (path === '/v1/enrollment/status') {
        if (request.method !== 'GET') return methodNotAllowed();
        if (!(await requireBearer(request, env.APP_TOKEN))) return unauthorized();
        return handleEnrollmentStatus(request, env);
      }

      if (path.startsWith('/v1/admin/')) {
        // Bodies are read once here and threaded through: requireAdmin
        // verifies device signatures over exactly these bytes.
        const body = new Uint8Array(await request.arrayBuffer());
        if (body.byteLength > MAX_ADMIN_BYTES) return tooLarge(MAX_ADMIN_BYTES);
        const actor = await requireAdmin(request, env, body);
        if (actor === null) return unauthorized();
        return handleAdmin(request, env, path, body, actor);
      }

      const imageMatch = RUN_IMAGE_PATH.exec(path);
      if (imageMatch) {
        if (request.method !== 'PUT') return methodNotAllowed();
        if (!(await requireBearer(request, env.APP_TOKEN))) return unauthorized();
        return handleImagePut(request, env, imageMatch[1]);
      }

      if (path === '/v1/data') {
        if (request.method !== 'DELETE') return methodNotAllowed();
        if (!(await requireBearer(request, env.APP_TOKEN))) return unauthorized();
        return handleDeleteData(request, env);
      }

      if (path === '/v1/runs') {
        if (request.method !== 'POST') return methodNotAllowed();
        if (!(await requireBearer(request, env.APP_TOKEN))) return unauthorized();
        return handleRuns(request, env);
      }

      return notFound();
    } catch (error) {
      console.error('unhandled error', path, error);
      return jsonResponse({ error: { code: 'internal', message: 'unhandled error' } }, 500);
    }
  },
};
