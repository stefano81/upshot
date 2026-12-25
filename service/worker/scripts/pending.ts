/// Lists pending enrollment requests — the operator's discovery
/// half of the codeless door (docs/DATA_SERVICE.md "Enrollment
/// procedure"). The thin app shows only a count; the list, and the
/// decision, live here. Run from service/worker:
///
///   npm run pending [--endpoint <url>]
///   npm run admin -- pending [--endpoint <url>]
///
/// The credential is the OPERATOR_TOKEN (see shared.ts). The ID
/// column shows the 8-char prefix `npm run approve` accepts.

import { argv, exit } from 'node:process';
import {
  api,
  type Cli,
  defaultEndpoint,
  fail,
  formatSpan,
  isMainModule,
  operatorCredential,
  standaloneCli,
  terminalSafe,
} from './shared';

function usage(cli: Cli): never {
  console.error(
    [
      `usage: ${cli.prog} [--endpoint <url>]`,
      '',
      '  --endpoint  service base URL; default the official instance,',
      '             http://localhost:8787 against a local `npm run dev`',
    ].join('\n'),
  );
  exit(2);
}

type PendingRow = {
  device_id: string;
  platform: string | null;
  app_version: string | null;
  created_at: number;
  expires_at: number;
};

export async function run(args: string[], cli: Cli = standaloneCli('pending')): Promise<void> {
  let endpoint = defaultEndpoint;
  for (let i = 0; i < args.length; i++) {
    if (args[i] === '--endpoint') {
      if (i + 1 >= args.length) usage(cli);
      endpoint = args[++i];
    } else {
      usage(cli);
    }
  }
  const { token } = operatorCredential(endpoint);

  const listed = (await api(endpoint, token, '/v1/admin/enrollments?status=pending')) as {
    enrollments?: PendingRow[];
  };
  const rows = listed.enrollments ?? [];
  if (rows.length === 0) {
    console.log('no pending requests');
    return;
  }

  const now = Math.floor(Date.now() / 1000);
  console.log('ID         PLATFORM  APP        AGE   EXPIRES');
  for (const row of rows) {
    // Server-supplied fields are untrusted: strip control characters
    // before they reach the terminal (#119 SEC-119-22).
    const id = terminalSafe(String(row.device_id)).slice(0, 8);
    const platform = terminalSafe(String(row.platform ?? '?'))
      .slice(0, 9)
      .padEnd(9);
    const app = terminalSafe(String(row.app_version ?? '?'))
      .slice(0, 10)
      .padEnd(10);
    const age = formatSpan(now - row.created_at)
      .padStart(4)
      .padEnd(5);
    const left = row.expires_at > now ? `${formatSpan(row.expires_at - now)} left` : 'expired';
    console.log(`${id}  ${platform} ${app} ${age} ${left}`);
  }
  console.log(`\napprove with: ${cli.sibling('approve')} <ID prefix>`);
}

if (isMainModule(import.meta.url)) {
  run(argv.slice(2)).catch(fail);
}
