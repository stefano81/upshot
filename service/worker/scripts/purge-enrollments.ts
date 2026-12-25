/// Purges expired pending enrollments, old decided rows, and old
/// rate counters (#119 SEC-119-10) — the request door has no
/// natural reaper, so the operator runs one. Run from
/// service/worker:
///
///   npm run admin -- purge-enrollments [--endpoint <url>]
///   npm run purge-enrollments -- [--endpoint <url>]

import { argv, exit } from 'node:process';
import {
  api,
  type Cli,
  defaultEndpoint,
  fail,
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

export async function run(
  args: string[],
  cli: Cli = standaloneCli('purge-enrollments'),
): Promise<void> {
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
  const counts = await api(endpoint, token, '/v1/admin/enrollments/purge', {});
  console.log(terminalSafe(JSON.stringify(counts)));
}

if (isMainModule(import.meta.url)) {
  run(argv.slice(2)).catch(fail);
}
