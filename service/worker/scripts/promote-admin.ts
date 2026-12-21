/// Promotes a registered device to admin by deviceId — the
/// operator's out-of-band bootstrap (docs/DATA_SERVICE.md "Admins"):
/// the first admin cannot be created in the app, whose admin entry
/// only shows on devices the service already verifies. Run from
/// service/worker:
///
///   npm run promote -- <deviceId> [--endpoint <url>]
///
/// The credential is the OPERATOR_TOKEN (see shared.ts for its
/// resolution and the local-dev warning). Idempotent: a device
/// that already holds a live admin row is reported and left alone,
/// because the worker would otherwise insert a second row — and
/// each row needs its own revocation.

import { argv, exit } from 'node:process';
import { api, defaultEndpoint, fail, HttpError, operatorCredential } from './shared';

const deviceIdPattern = /^[0-9a-f]{32}$/;

function usage(): never {
  console.error(
    [
      'usage: npm run promote -- <deviceId> [--endpoint <url>]',
      '',
      '  deviceId   hex(sha256(pubkey))[0:32] — the enrollment screen shows it',
      '  --endpoint service base URL; default the official instance,',
      '             http://localhost:8787 against a local `npm run dev`',
    ].join('\n'),
  );
  exit(2);
}

function parseArgs(args: string[]): { deviceId: string; endpoint: string } {
  let endpoint = defaultEndpoint;
  const positional: string[] = [];
  for (let i = 0; i < args.length; i++) {
    if (args[i] === '--endpoint') {
      if (i + 1 >= args.length) usage();
      endpoint = args[++i];
    } else if (args[i].startsWith('--')) {
      usage();
    } else {
      positional.push(args[i]);
    }
  }
  if (positional.length !== 1) usage();
  if (!/^https?:\/\/.+/.test(endpoint)) {
    console.error('endpoint must be an absolute http(s) URL');
    exit(2);
  }
  return { deviceId: positional[0], endpoint };
}

type AdminRow = {
  admin_id: string;
  kind: string;
  device_id: string | null;
  revoked_at: number | null;
};

async function main(): Promise<void> {
  const { deviceId, endpoint } = parseArgs(argv.slice(2));
  if (!deviceIdPattern.test(deviceId)) {
    console.error('deviceId must be hex(sha256(pubkey))[0:32] — 32 lowercase hex chars');
    exit(2);
  }
  const { token } = operatorCredential(endpoint);

  const listed = (await api(endpoint, token, '/v1/admin/admins')) as { admins?: AdminRow[] };
  const existing = (listed.admins ?? []).find(
    (admin) => admin.kind === 'device' && admin.device_id === deviceId && admin.revoked_at === null,
  );
  if (existing) {
    console.log(`already admin: adminId ${existing.admin_id} — nothing to do`);
    return;
  }

  const promoted = (await api(endpoint, token, '/v1/admin/admins', {
    kind: 'device',
    deviceId,
  })) as { adminId?: string };
  console.log(`promoted: adminId ${promoted.adminId ?? 'unknown'}`);
  console.log('the device shows its Admin entry after reopening Settings');
}

main().catch((error: unknown) => {
  // The promote-specific hint ahead of the shared failure exit.
  if (error instanceof HttpError && error.message.includes('not a live registered device')) {
    console.error(
      'the device must be a live enrollment first: approve a pending one\n' +
        '(POST /v1/admin/enrollments/<deviceId>/approve) or re-register the device',
    );
  }
  fail(error);
});
