/// Router (docs/WORKER_DESIGN.md, "Endpoints").
///
/// So far: health. Register and runs follow in the next commits;
/// image PUT, delete-my-data and stats land with M2/M3.

import type { Env } from './env';
import { SERVICE_VERSION } from './env';
import { jsonResponse, notFound, serviceDisabled } from './http';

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

      return notFound();
    } catch (error) {
      console.error('unhandled error', path, error);
      return jsonResponse({ error: { code: 'internal', message: 'unhandled error' } }, 500);
    }
  },
};
