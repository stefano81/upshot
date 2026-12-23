/// GET /v1/operator — the codeless door's contact path: public,
/// static, no PII. Serves OPERATOR_CONTACT_URL so a random
/// installer whose request sits pending can reach a human.

import { env } from 'cloudflare:test';
import { expect, test } from 'vitest';
import type { Env } from '../src/env';
import worker from '../src/index';

/** The minimal custom env (the DISABLED-test pattern): no
 * OPERATOR_CONTACT_URL key at all, not merely an empty one. */
function bareEnv(overrides: Partial<Env>): Env {
  return {
    DB: env.DB,
    BUCKET: env.BUCKET,
    APP_TOKEN: 'test-app-token',
    OPERATOR_TOKEN: 'test-operator-token-0123456789abcdef0123456789abcdef',
    ...overrides,
  };
}

test('serves the configured contact URL unauthenticated', async () => {
  const request = new Request('https://example.com/v1/operator');
  const response = await worker.fetch(
    request,
    bareEnv({ OPERATOR_CONTACT_URL: 'https://example.com/contact' }),
    {} as ExecutionContext,
  );
  expect(response.status).toBe(200);
  expect(await response.json()).toEqual({ contactUrl: 'https://example.com/contact' });
});

test('answers contactUrl null when unset — the app hides the section', async () => {
  // worker.fetch with a bare env, not SELF: the suite's merged
  // bindings carry wrangler.toml's [vars], which sets the URL for
  // the official instance — the unset case needs its own env.
  const request = new Request('https://example.com/v1/operator');
  const response = await worker.fetch(request, bareEnv({}), {} as ExecutionContext);
  expect(response.status).toBe(200);
  expect(await response.json()).toEqual({ contactUrl: null });
});

test('non-GET is refused', async () => {
  const request = new Request('https://example.com/v1/operator', { method: 'POST' });
  const response = await worker.fetch(request, bareEnv({}), {} as ExecutionContext);
  expect(response.status).toBe(405);
});

test('rides before the kill switch — the escape hatch works while disabled', async () => {
  const request = new Request('https://example.com/v1/operator');
  const response = await worker.fetch(
    request,
    bareEnv({ DISABLED: 'true', OPERATOR_CONTACT_URL: 'https://example.com/contact' }),
    {} as ExecutionContext,
  );
  expect(response.status).toBe(200);
  expect(await response.json()).toEqual({ contactUrl: 'https://example.com/contact' });
});
