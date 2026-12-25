/// Promotes a registered device to admin by deviceId — the
/// operator's out-of-band bootstrap (docs/DATA_SERVICE.md "Admins"):
/// the first admin cannot be created in the app, whose admin entry
/// only shows on devices the service already verifies. Run from
/// service/worker:
///
///   npm run promote -- <deviceId> [--endpoint <url>]
///   npm run admin -- promote <deviceId> [--endpoint <url>]
///
/// The credential is the OPERATOR_TOKEN (see shared.ts for its
/// resolution and the local-dev warning). The worker's
/// promote-and-mint keeps one row per device by construction, so
/// the single POST is the whole story: 201 promotes (a fresh row),
/// 200 upgrades a secretless legacy row in place, and 409 reports a
/// device that already holds a secret — rotation is revoke-admin +
/// re-promote. The promotion secret is printed exactly once: hand
/// it to the device's owner for the admin screen's field; the
/// device's signature plus this secret open the admin surface.

import { argv, exit } from 'node:process';
import {
  api,
  type Cli,
  defaultEndpoint,
  fail,
  HttpError,
  isMainModule,
  operatorCredential,
  standaloneCli,
  terminalSafe,
} from './shared';

const deviceIdPattern = /^[0-9a-f]{32}$/;

function usage(cli: Cli): never {
  console.error(
    [
      `usage: ${cli.prog} <deviceId> [--endpoint <url>]`,
      '',
      '  deviceId   hex(sha256(pubkey))[0:32] — the enrollment screen shows it',
      '  --endpoint service base URL; default the official instance,',
      '             http://localhost:8787 against a local `npm run dev`',
    ].join('\n'),
  );
  exit(2);
}

function parseArgs(args: string[], cli: Cli): { deviceId: string; endpoint: string } {
  let endpoint = defaultEndpoint;
  const positional: string[] = [];
  for (let i = 0; i < args.length; i++) {
    if (args[i] === '--endpoint') {
      if (i + 1 >= args.length) usage(cli);
      endpoint = args[++i];
    } else if (args[i].startsWith('--')) {
      usage(cli);
    } else {
      positional.push(args[i]);
    }
  }
  if (positional.length !== 1) usage(cli);
  if (!/^https?:\/\/.+/.test(endpoint)) {
    console.error('endpoint must be an absolute http(s) URL');
    exit(2);
  }
  return { deviceId: positional[0], endpoint };
}

export async function run(args: string[], cli: Cli = standaloneCli('promote')): Promise<void> {
  const { deviceId, endpoint } = parseArgs(args, cli);
  if (!deviceIdPattern.test(deviceId)) {
    console.error('deviceId must be hex(sha256(pubkey))[0:32] — 32 lowercase hex chars');
    exit(2);
  }
  const { token } = operatorCredential(endpoint);

  try {
    const promoted = (await api(endpoint, token, '/v1/admin/admins', {
      kind: 'device',
      deviceId,
    })) as { adminId?: string; secret?: string };
    // 201 (a fresh row) and 200 (a secretless legacy row upgraded in
    // place) both land here — either way this print is the one time
    // the secret exists in the clear.
    console.log(`promoted: adminId ${terminalSafe(String(promoted.adminId ?? 'unknown'))}`);
    if (promoted.secret === undefined) {
      console.error('the service minted no secret — is it older than 2026-12-21?');
      exit(1);
    }
    console.log('\nthe promotion secret (shown exactly once):');
    console.log(`  ${terminalSafe(String(promoted.secret))}`);
    console.log(
      '\ntype it into the device\'s admin screen — the "Promotion secret" field;\n' +
        "the device's signature plus this secret open the admin surface. It never\n" +
        'rides a QR, and rotation is revoke-admin + re-promote.',
    );
  } catch (error) {
    if (error instanceof HttpError && error.status === 409) {
      // The worker's own words carry the rotation story.
      console.log('already promoted, secret set — nothing to do');
      return;
    }
    if (error instanceof HttpError && error.message.includes('not a live registered device')) {
      console.error(
        'the device must be a live enrollment first: approve a pending one\n' +
          `(${cli.sibling('approve')} <deviceId>) or re-register the device`,
      );
    }
    throw error;
  }
}

if (isMainModule(import.meta.url)) {
  run(argv.slice(2)).catch(fail);
}
