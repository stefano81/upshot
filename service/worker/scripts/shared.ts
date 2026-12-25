/// Shared plumbing for the operator's local scripts (promote,
/// enroll-qr): the OPERATOR_TOKEN resolution and the one admin-
/// surface call shape. The credential comes from the environment
/// (the production wrangler secret — secrets are write-only) or
/// the local .dev.vars `wrangler dev` reads; a .dev.vars token
/// aimed at a non-local endpoint is the wrong credential by
/// construction, and gets warned about before the 401, not after.

import {
  chmodSync,
  lstatSync,
  mkdirSync,
  readFileSync,
  realpathSync,
  statSync,
  writeFileSync,
} from 'node:fs';
import { dirname, isAbsolute, join, resolve, sep } from 'node:path';
import { argv, env, exit } from 'node:process';
import { fileURLToPath } from 'node:url';
import { checkEndpoint, terminalSafe } from '../src/cli-safety';

export { isDeviceId, isEnrollmentCode, isRunId, terminalSafe } from '../src/cli-safety';

export const defaultEndpoint = 'https://archery-scorer-collect.stefanob.workers.dev';
const loopbackHosts = ['localhost', '127.0.0.1', '[::1]'];

/// The operator credential must not ride cleartext to a non-loopback
/// host. Centralized here, before any credential is read or sent —
/// every command goes through operatorCredential first (#119
/// SEC-119-03).
function validateEndpoint(endpoint: string): void {
  const check = checkEndpoint(endpoint, loopbackHosts);
  if (!check.ok) {
    console.error(check.reason);
    exit(2);
  }
}

/// How a command was invoked, so its usage lines and sibling hints
/// match the entry point — a standalone npm alias or the `admin`
/// umbrella. `prog` is this command's full invocation ("npm run
/// pending --" / "npm run admin -- pending"); `sibling` names
/// another command the same way ("npm run approve --" / "npm run
/// admin -- approve").
export interface Cli {
  prog: string;
  sibling: (command: string) => string;
}

export function standaloneCli(command: string): Cli {
  return {
    prog: `npm run ${command} --`,
    sibling: (sibling) => `npm run ${sibling} --`,
  };
}

/// True when `metaUrl` is the module Node was started with — the
/// standalone-script guard that lets `admin.ts` import these
/// command modules without executing them.
export function isMainModule(metaUrl: string): boolean {
  const entry = argv[1];
  if (entry === undefined) return false;
  return fileURLToPath(metaUrl) === resolve(entry);
}

/// Compact human span: "3d", "5h", "2m".
export function formatSpan(seconds: number): string {
  if (seconds >= 86400) return `${Math.floor(seconds / 86400)}d`;
  if (seconds >= 3600) return `${Math.floor(seconds / 3600)}h`;
  return `${Math.max(1, Math.floor(seconds / 60))}m`;
}

/// Resolves an output root — `--out` or `--png` — to its real path,
/// creating it 0700 when absent (#119 SEC-119-21). The user may name
/// a symlinked root (macOS /tmp is one); everything written below it
/// is then confined to the real tree, and symlink components inside
/// that tree are refused.
export function outputRoot(path: string): string {
  const absolute = resolve(path);
  mkdirSync(absolute, { recursive: true, mode: 0o700 });
  return realpathSync(absolute);
}

/// Writes a local artifact under `root` at relative path `rel`:
/// directories 0700, files 0600, no symlink components below the
/// root, and no escape from it (#119 SEC-119-21). Corpus records,
/// images, and enrollment QRs are not world-readable, and a
/// pre-existing symlink in the tree cannot redirect them.
export function writeFileSafe(root: string, rel: string, bytes: Uint8Array | string): void {
  if (isAbsolute(rel) || rel.split(/[\\/]/).includes('..')) {
    console.error(`refusing to write outside the output directory: ${rel}`);
    exit(1);
  }
  const target = resolve(root, rel);
  if (target !== root && !target.startsWith(root + sep)) {
    console.error(`refusing to write outside the output directory: ${rel}`);
    exit(1);
  }

  let current = root;
  for (const part of dirname(rel).split(/[\\/]/)) {
    if (part === '' || part === '.') continue;
    current = join(current, part);
    let stat;
    try {
      stat = lstatSync(current);
    } catch (error) {
      if ((error as NodeJS.ErrnoException).code !== 'ENOENT') throw error;
      mkdirSync(current, { mode: 0o700 });
      continue;
    }
    if (stat.isSymbolicLink() || !stat.isDirectory()) {
      console.error(`refusing to write through a non-directory path: ${current}`);
      exit(1);
    }
  }

  let targetStat;
  try {
    targetStat = lstatSync(target);
  } catch (error) {
    if ((error as NodeJS.ErrnoException).code !== 'ENOENT') throw error;
  }
  if (targetStat?.isSymbolicLink() === true) {
    console.error(`refusing to write through symlinked file: ${target}`);
    exit(1);
  }
  writeFileSync(target, bytes, { mode: 0o600 });
  chmodSync(target, 0o600);
}

/// OPERATOR_TOKEN from the environment, else the first assignment
/// in the gitignored .dev.vars beside this script's worker — the
/// same file `wrangler dev` reads, one local source of truth.
/// Warns when a .dev.vars token is aimed at a non-loopback
/// endpoint; resolves to a fatal error (exit 1) when neither
/// source has it.
export function operatorCredential(endpoint: string): { token: string } {
  validateEndpoint(endpoint);
  if (env.OPERATOR_TOKEN) return { token: env.OPERATOR_TOKEN };
  const here = dirname(fileURLToPath(import.meta.url));
  const devVars = join(here, '..', '.dev.vars');
  try {
    if ((statSync(devVars).mode & 0o077) !== 0) {
      console.error(`warning: ${devVars} is readable by other users — chmod 600 it`);
    }
    for (const line of readFileSync(devVars, 'utf8').split('\n')) {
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
    console.error(terminalSafe(error.message));
    if (error.status === 401) {
      console.error('credentials refused — check the OPERATOR_TOKEN for this endpoint');
    }
  } else if (error instanceof Error) {
    console.error(terminalSafe(error.message));
  } else {
    console.error(terminalSafe(String(error)));
  }
  exit(1);
}
