/// Router (docs/WORKER_DESIGN.md, "Endpoints").
///
/// M1: health, register, runs. M2: image PUT. M3: delete-my-data,
/// stats.

import { requireBearer } from './auth';
import type { Env } from './env';
import { SERVICE_VERSION } from './env';
import { handleRegister } from './register';
import { handleImagePut, handleRuns } from './runs';
import { jsonResponse, methodNotAllowed, notFound, serviceDisabled, unauthorized } from './http';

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

      const imageMatch = RUN_IMAGE_PATH.exec(path);
      if (imageMatch) {
        if (request.method !== 'PUT') return methodNotAllowed();
        if (!(await requireBearer(request, env.APP_TOKEN))) return unauthorized();
        return handleImagePut(request, env, imageMatch[1]);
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
