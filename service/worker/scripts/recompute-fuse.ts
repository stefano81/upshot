/// Rebase the budget fuse to actual R2 occupancy (#150) — the
/// operator recovery path after deletes/lifecycle expiry leave the
/// lifetime accepted-bytes counter far above what the bucket holds.
/// Run from service/worker:
///
///   npm run admin -- recompute-fuse [--endpoint <url>]
///   npm run recompute-fuse -- [--endpoint <url>]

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
  cli: Cli = standaloneCli('recompute-fuse'),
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
  const result = await api(endpoint, token, '/v1/admin/fuse/recompute', {});
  console.log(terminalSafe(JSON.stringify(result)));
}

if (isMainModule(import.meta.url)) {
  run(argv.slice(2)).catch(fail);
}
