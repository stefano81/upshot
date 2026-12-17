/// Router (docs/WORKER_DESIGN.md, "Endpoints").
///
/// M1 scope: health, register, runs. The remaining endpoints
/// (image PUT, delete-my-data, stats) land with M2/M3.

import { requireBearer } from './auth';
import type { Env } from './env';
import { SERVICE_VERSION } from './env';
import { handleRegister } from './register';
import { handleRuns } from './runs';
import { jsonResponse, methodNotAllowed, notFound, serviceDisabled, unauthorized } from './http';

function isDisabled(env: Env): boolean {
  return env.DISABLED === 'true' || env.DISABLED === '1';
}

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
