/// Lists pending enrollment requests — the operator's discovery
/// half of the codeless door (docs/DATA_SERVICE.md "Enrollment
/// procedure"). The thin app shows only a count; the list, and the
/// decision, live here. Run from service/worker:
///
///   npm run pending [--endpoint <url>]
///
/// The credential is the OPERATOR_TOKEN (see shared.ts). The ID
/// column shows the 8-char prefix `npm run approve` accepts.

import { argv, exit } from 'node:process';
import { api, defaultEndpoint, fail, operatorCredential } from './shared';

function usage(): never {
  console.error(
    [
      'usage: npm run pending [--endpoint <url>]',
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

/// Compact human span: "3d", "5h", "2m".
function span(seconds: number): string {
  if (seconds >= 86400) return `${Math.floor(seconds / 86400)}d`;
  if (seconds >= 3600) return `${Math.floor(seconds / 3600)}h`;
  return `${Math.max(1, Math.floor(seconds / 60))}m`;
}

async function main(): Promise<void> {
  let endpoint = defaultEndpoint;
  const args = argv.slice(2);
  for (let i = 0; i < args.length; i++) {
    if (args[i] === '--endpoint') {
      if (i + 1 >= args.length) usage();
      endpoint = args[++i];
    } else {
      usage();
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
    const id = row.device_id.slice(0, 8);
    const platform = (row.platform ?? '?').slice(0, 9).padEnd(9);
    const app = (row.app_version ?? '?').slice(0, 10).padEnd(10);
    const age = span(now - row.created_at)
      .padStart(4)
      .padEnd(5);
    const left = row.expires_at > now ? `${span(row.expires_at - now)} left` : 'expired';
    console.log(`${id}  ${platform} ${app} ${age} ${left}`);
  }
  console.log('\napprove with: npm run approve -- <ID prefix>');
}

main().catch(fail);
