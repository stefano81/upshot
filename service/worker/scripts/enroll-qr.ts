/// Mints enrollment codes and renders their QRs — the operator's
/// laptop half of the code door (docs/DATA_SERVICE.md "Enrollment
/// codes"): the same mint + v1-envelope composition the app's
/// admin screen performs (#52), so a code handed over from here is
/// indistinguishable from one minted on an admin device. Run from
/// service/worker:
///
///   npm run enroll-qr -- [count] [--endpoint <url>]
///                       [--ttl <seconds>] [--png <dir>]
///   npm run admin -- enroll-qr [count] [--endpoint <url>]
///                            [--ttl <seconds>] [--png <dir>]
///
/// The envelope is `{"v":1,"code":"…","url":"…"}` — endpoint plus
/// code, the scan-is-the-bootstrap shape; the APP_TOKEN never
/// rides it (the app's codec test pins its absence). Each QR
/// renders to the terminal (show the screen to the archer) and,
/// with --png, to an enrollment-<code>.png file for printing. The
/// credential is the OPERATOR_TOKEN — environment (production
/// secret) or the local .dev.vars.

import { join } from 'node:path';
import { argv, exit } from 'node:process';
import * as QRCode from 'qrcode';
import {
  api,
  type Cli,
  defaultEndpoint,
  fail,
  isEnrollmentCode,
  isMainModule,
  operatorCredential,
  outputRoot,
  standaloneCli,
  terminalSafe,
  writeFileSafe,
} from './shared';

/// The worker's own bounds (src/admin.ts createCodesSchema) —
/// mirrored here so a bad flag dies locally with a named reason.
const defaultTtlSeconds = 14 * 24 * 3600;
const maxTtlSeconds = 90 * 24 * 3600;
const maxCodes = 100;

function usage(cli: Cli): never {
  console.error(
    [
      `usage: ${cli.prog} [count] [--endpoint <url>] [--ttl <s>] [--png <dir>]`,
      '',
      '  count      codes to mint, 1–100 (default 1)',
      '  --endpoint service base URL the QR names; default the official instance,',
      '             http://localhost:8787 against a local `npm run dev`',
      '  --ttl      code lifetime in seconds, 60–7776000 (default 1209600 ≈ 14 days)',
      '  --png      also write enrollment-<code>.png per code into this directory',
    ].join('\n'),
  );
  exit(2);
}

type Options = {
  count: number;
  endpoint: string;
  ttlSeconds: number;
  pngDir: string | null;
};

function intArg(raw: string, name: string, cli: Cli): number {
  const value = Number(raw);
  if (!Number.isInteger(value)) {
    console.error(`${name} must be an integer, got: ${raw}`);
    usage(cli);
  }
  return value;
}

function parseArgs(args: string[], cli: Cli): Options {
  let endpoint = defaultEndpoint;
  let ttlSeconds = defaultTtlSeconds;
  let pngDir: string | null = null;
  const positional: string[] = [];
  for (let i = 0; i < args.length; i++) {
    if (args[i] === '--endpoint') {
      if (i + 1 >= args.length) usage(cli);
      endpoint = args[++i];
    } else if (args[i] === '--ttl') {
      if (i + 1 >= args.length) usage(cli);
      ttlSeconds = intArg(args[++i], '--ttl', cli);
    } else if (args[i] === '--png') {
      if (i + 1 >= args.length) usage(cli);
      pngDir = args[++i];
    } else if (args[i].startsWith('--')) {
      usage(cli);
    } else {
      positional.push(args[i]);
    }
  }
  if (positional.length > 1) usage(cli);
  const count = positional.length === 1 ? intArg(positional[0], 'count', cli) : 1;
  if (count < 1 || count > maxCodes) {
    console.error(`count must be 1–${maxCodes}`);
    usage(cli);
  }
  if (ttlSeconds < 60 || ttlSeconds > maxTtlSeconds) {
    console.error(`--ttl must be 60–${maxTtlSeconds} seconds`);
    usage(cli);
  }
  if (!/^https?:\/\/.+/.test(endpoint)) {
    console.error('endpoint must be an absolute http(s) URL');
    usage(cli);
  }
  return { count, endpoint, ttlSeconds, pngDir };
}

export async function run(args: string[], cli: Cli = standaloneCli('enroll-qr')): Promise<void> {
  const { count, endpoint, ttlSeconds, pngDir } = parseArgs(args, cli);
  const { token } = operatorCredential(endpoint);

  const minted = (await api(endpoint, token, '/v1/admin/codes', {
    count,
    ttlSeconds,
  })) as { codes?: { code: string; expiresAt: number }[] };
  const codes = minted.codes ?? [];
  if (codes.length === 0) throw new Error('the service minted no codes');
  const pngRoot = pngDir === null ? null : outputRoot(pngDir);

  for (const { code, expiresAt } of codes) {
    // The code becomes a filename below, so the server's value must
    // be the exact Crockford shape (#119 SEC-119-04).
    if (!isEnrollmentCode(code) || typeof expiresAt !== 'number' || !Number.isFinite(expiresAt)) {
      throw new Error('the service returned a malformed enrollment code');
    }
    // The v1 envelope, same shape as the app's
    // EnrollmentQrPayload.encode(): v, code, url — nothing else.
    const envelope = JSON.stringify({ v: 1, code, url: endpoint });
    console.log(`\ncode ${code} — expires ${new Date(expiresAt * 1000).toISOString()}`);
    console.log(`envelope ${terminalSafe(envelope)}`);
    console.log(await QRCode.toString(envelope, { type: 'terminal', small: true }));
    if (pngRoot !== null) {
      const name = `enrollment-${code}.png`;
      writeFileSafe(pngRoot, name, new Uint8Array(await QRCode.toBuffer(envelope)));
      console.log(`png ${terminalSafe(join(pngRoot, name))}`);
    }
  }
  console.log('the app scans the QR from the enrollment screen; the bare code also types in');
}

if (isMainModule(import.meta.url)) {
  run(argv.slice(2)).catch(fail);
}
