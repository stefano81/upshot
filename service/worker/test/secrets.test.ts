/// The missing-secrets guard (2026-12-19 security review): an unset
/// APP_TOKEN or OPERATOR_TOKEN must fail loudly, not silently.
///
/// Why this exists — two failure modes of an unset secret, both
/// verified against workerd:
///
/// - Fail-closed, silently (today, without the guard): the bearer
///   compares in auth.ts/admin.ts hash the presented token against
///   `TEXT.encode(undefined)` — the empty string — so every real
///   token mismatches and every bearer-authed route answers 401
///   forever. Indistinguishable from a rotation failure or a client
///   bug; exactly the "silent 401-everywhere" build the release
///   workflow refuses to ship on the app side (#54).
/// - Fail-open, unreachable: `Authorization: Bearer ` (empty value)
///   would make the compared strings both empty —
///   timingSafeEqual over two empty buffers is true — but the Fetch
///   spec strips trailing whitespace from header values, so the
///   handler reads `"Bearer"` and the empty post-slice value cannot
///   be produced over HTTP. The guard also forecloses this latent
///   trap for any future non-HTTP caller of requireBearer.

import { env, SELF } from 'cloudflare:test';
import { expect, test } from 'vitest';
import worker from '../src/index';
import type { Env } from '../src/env';

/** The test env minus the named secrets — the properties absent,
 * the way an unset wrangler secret reads at runtime. */
function envWithout(...names: string[]): Env {
  const copy: Record<string, unknown> = { ...env };
  for (const name of names) delete copy[name];
  return copy as unknown as Env;
}

test('an unset APP_TOKEN fails closed and loudly, not as silent 401s', async () => {
  const request = new Request('https://example.com/v1/register', {
    method: 'POST',
    headers: { authorization: 'Bearer anything' },
    body: JSON.stringify({ deviceId: 'a'.repeat(32), publicKey: 'x' }),
  });
  const response = await worker.fetch(request, envWithout('APP_TOKEN'), {} as ExecutionContext);
  expect(response.status).toBe(503);
  const body = (await response.json()) as { error: { code: string; message: string } };
  expect(body.error.code).toBe('secrets_missing');
  expect(body.error.message).toContain('APP_TOKEN');
});

test('an unset OPERATOR_TOKEN fails closed and loudly — the admin surface is not silently 401', async () => {
  const request = new Request('https://example.com/v1/admin/me', {
    headers: { authorization: 'Bearer anything' },
  });
  const response = await worker.fetch(
    request,
    envWithout('OPERATOR_TOKEN'),
    {} as ExecutionContext,
  );
  expect(response.status).toBe(503);
  const body = (await response.json()) as { error: { code: string } };
  expect(body.error.code).toBe('secrets_missing');
});

test('health still answers when secrets are missing — the reachability probe survives', async () => {
  const response = await worker.fetch(
    new Request('https://example.com/v1/health'),
    envWithout('APP_TOKEN', 'OPERATOR_TOKEN'),
    {} as ExecutionContext,
  );
  expect(response.status).toBe(200);
});

test('an operator token equal to the app token is refused', async () => {
  const shared = 'x'.repeat(32);
  const response = await worker.fetch(
    new Request('https://example.com/v1/admin/me', {
      headers: { authorization: `Bearer ${shared}` },
    }),
    { ...env, APP_TOKEN: shared, OPERATOR_TOKEN: shared },
    {} as ExecutionContext,
  );
  expect(response.status).toBe(503);
  const body = (await response.json()) as { error: { code: string; message: string } };
  expect(body.error.code).toBe('secrets_misconfigured');
  expect(body.error.message).toContain('must differ');
});

test('an operator token equal to the previous app token is refused', async () => {
  const shared = 'y'.repeat(32);
  const response = await worker.fetch(
    new Request('https://example.com/v1/admin/me', {
      headers: { authorization: `Bearer ${shared}` },
    }),
    { ...env, APP_TOKEN_PREVIOUS: shared, OPERATOR_TOKEN: shared },
    {} as ExecutionContext,
  );
  expect(response.status).toBe(503);
  const body = (await response.json()) as { error: { code: string } };
  expect(body.error.code).toBe('secrets_misconfigured');
});

test('a short operator token is refused', async () => {
  const response = await worker.fetch(
    new Request('https://example.com/v1/admin/me', {
      headers: { authorization: 'Bearer short' },
    }),
    { ...env, OPERATOR_TOKEN: 'short' },
    {} as ExecutionContext,
  );
  expect(response.status).toBe(503);
  const body = (await response.json()) as { error: { code: string; message: string } };
  expect(body.error.code).toBe('secrets_misconfigured');
  expect(body.error.message).toContain('32 characters');
});

test('with secrets set, the empty and unknown bearer stay ordinary 401s', async () => {
  // `Bearer ` (trailing space) reads as "Bearer" after Fetch header
  // normalization — the unreachable empty-value case, pinned here so
  // a runtime change in header handling would surface loudly.
  const empty = await SELF.fetch('https://example.com/v1/register', {
    method: 'POST',
    headers: { authorization: 'Bearer ' },
  });
  expect(empty.status).toBe(401);

  const unknown = await SELF.fetch('https://example.com/v1/register', {
    method: 'POST',
    headers: { authorization: 'Bearer not-the-token' },
  });
  expect(unknown.status).toBe(401);
});
