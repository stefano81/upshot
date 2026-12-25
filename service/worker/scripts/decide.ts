/// Approves or rejects a pending enrollment — the operator's
/// decision half of the codeless door (docs/DATA_SERVICE.md
/// "Enrollment procedure"). Wired as two npm aliases over one
/// script, and as `admin approve`/`admin reject`; run from
/// service/worker:
///
///   npm run approve -- <deviceId or unique prefix> [--endpoint <url>]
///   npm run reject  -- <deviceId or unique prefix> [--endpoint <url>]
///   npm run admin -- approve <deviceId or unique prefix> [--endpoint <url>]
///
/// The prefix resolves against the pending list first (an 8-char
/// prefix from `npm run pending` is usually enough), so the
/// operator never types 32 hex chars. Ambiguous prefixes list
/// their candidates and refuse. The credential is the
/// OPERATOR_TOKEN (see shared.ts).

import { argv, exit } from 'node:process';
import {
  api,
  type Cli,
  defaultEndpoint,
  fail,
  isDeviceId,
  isMainModule,
  operatorCredential,
  standaloneCli,
  terminalSafe,
} from './shared';

function usage(cli: Cli): never {
  console.error(
    [
      `usage: ${cli.prog} <deviceId or unique prefix> [--endpoint <url>]`,
      '',
      '  the id resolves against the pending list — see the pending command',
      '  --endpoint  service base URL; default the official instance,',
      '             http://localhost:8787 against a local `npm run dev`',
    ].join('\n'),
  );
  exit(2);
}

type PendingRow = { device_id: string };

export async function run(
  action: 'approve' | 'reject',
  args: string[],
  cli: Cli = standaloneCli(action),
): Promise<void> {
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
  const wanted = positional[0];
  const { token } = operatorCredential(endpoint);

  // Resolve the prefix against the live pending list — the
  // decision endpoint takes the full deviceId.
  const listed = (await api(endpoint, token, '/v1/admin/enrollments?status=pending')) as {
    enrollments?: PendingRow[];
  };
  const matches = (listed.enrollments ?? []).filter(
    (row) => isDeviceId(row.device_id) && row.device_id.startsWith(wanted),
  );
  if (matches.length === 0) {
    console.error(
      `no pending request matches ${terminalSafe(wanted)} — see ${cli.sibling('pending')}`,
    );
    exit(1);
  }
  if (matches.length > 1) {
    console.error(`${terminalSafe(wanted)} is ambiguous — pending matches:`);
    for (const row of matches) console.error(`  ${terminalSafe(row.device_id).slice(0, 8)}`);
    exit(1);
  }
  const deviceId = matches[0].device_id;

  // The decision endpoint reads no body — the empty object is
  // just api()'s POST trigger (a body-less call would GET).
  await api(endpoint, token, `/v1/admin/enrollments/${deviceId}/${action}`, {});
  console.log(`${action === 'approve' ? 'approved' : 'rejected'} ${deviceId}`);
  console.log('the device learns on its next status check');
}

if (isMainModule(import.meta.url)) {
  const action = argv[2];
  if (action !== 'approve' && action !== 'reject') {
    console.error('internal: decide.ts expects "approve" or "reject" as its first word');
    exit(2);
  }
  run(action, argv.slice(3)).catch(fail);
}
