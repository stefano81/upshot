/// Shared plumbing for the operator's local scripts (promote,
/// enroll-qr): the OPERATOR_TOKEN resolution and the one admin-
/// surface call shape. The credential comes from the environment
/// (the production wrangler secret — secrets are write-only) or
/// the local .dev.vars `wrangler dev` reads; a .dev.vars token
/// aimed at a non-local endpoint is the wrong credential by
/// construction, and gets warned about before the 401, not after.

import { readFileSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { env, exit } from 'node:process';
import { fileURLToPath } from 'node:url';

export const defaultEndpoint = 'https://archery-scorer-collect.stefanob.workers.dev';
const loopbackHosts = ['localhost', '127.0.0.1', '[::1]'];

/// OPERATOR_TOKEN from the environment, else the first assignment
/// in the gitignored .dev.vars beside this script's worker — the
/// same file `wrangler dev` reads, one local source of truth.
/// Warns when a .dev.vars token is aimed at a non-loopback
/// endpoint; resolves to a fatal error (exit 1) when neither
/// source has it.
export function operatorCredential(endpoint: string): { token: string } {
  if (env.OPERATOR_TOKEN) return { token: env.OPERATOR_TOKEN };
  const here = dirname(fileURLToPath(import.meta.url));
  try {
    for (const line of readFileSync(join(here, '..', '.dev.vars'), 'utf8').split('\n')) {
      const match = line.match(/^\s*OPERATOR_TOKEN\s*=\s*(.*?)\s*$/);
      if (match) {
        const token = match[1].replace(/^["']|["']$/, '');
        const host = new URL(endpoint).hostname;
        if (!loopbackHosts.includes(host)) {
          console.error(
            `warning: using the local .dev.vars OPERATOR_TOKEN against ${host}\n` +
              '(export OPERATOR_TOKEN — the production wrangler secret — if this fails with 401)',
          );
        }
        return { token };
      }
    }
  } catch {
    // no .dev.vars — the guidance below is the answer
  }
  console.error(
    'OPERATOR_TOKEN not found: export it (the production value is a wrangler secret)\n' +
      'or set it in service/worker/.dev.vars for local dev.',
  );
  exit(1);
}

export class HttpError extends Error {
  constructor(
    readonly status: number,
    message: string,
  ) {
    super(message);
  }
}

/// One admin-surface call with the operator bearer. GET when no
/// [body] (list-style), POST with JSON otherwise. Surfaces the
/// worker's uniform error body — {error: {code, message, …}} — as
/// an [HttpError] carrying status and message.
export async function api(
  endpoint: string,
  token: string,
  path: string,
  body?: unknown,
): Promise<unknown> {
  const response = await fetch(`${endpoint.replace(/\/+$/, '')}${path}`, {
    method: body === undefined ? 'GET' : 'POST',
    headers: {
      authorization: `Bearer ${token}`,
      ...(body === undefined ? {} : { 'content-type': 'application/json' }),
    },
    body: body === undefined ? undefined : JSON.stringify(body),
  });
  const parsed: unknown = await response.json().catch(() => null);
  if (!response.ok) {
    const message =
      (parsed as { error?: { message?: string } } | null)?.error?.message ??
      `no error body (HTTP ${response.status})`;
    throw new HttpError(response.status, `HTTP ${response.status}: ${message}`);
  }
  return parsed;
}

/// One admin-surface DELETE with the operator bearer — the
/// incident purge's transport (#123). Same error shape as [api].
export async function apiDelete(endpoint: string, token: string, path: string): Promise<unknown> {
  const response = await fetch(`${endpoint.replace(/\/+$/, '')}${path}`, {
    method: 'DELETE',
    headers: { authorization: `Bearer ${token}` },
  });
  const parsed: unknown = await response.json().catch(() => null);
  if (!response.ok) {
    const message =
      (parsed as { error?: { message?: string } } | null)?.error?.message ??
      `no error body (HTTP ${response.status})`;
    throw new HttpError(response.status, `HTTP ${response.status}: ${message}`);
  }
  return parsed;
}

/// The common failure exit: the error's own words, the 401 token
/// hint, exit 1. Callers with endpoint-specific hints print them
/// first.
export function fail(error: unknown): never {
  if (error instanceof HttpError) {
    console.error(error.message);
    if (error.status === 401) {
      console.error('credentials refused — check the OPERATOR_TOKEN for this endpoint');
    }
  } else {
    console.error(error);
  }
  exit(1);
}
