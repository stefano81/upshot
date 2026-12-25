/// Operator image review (#122). Run from service/worker:
///
///   npm run review -- list
///   npm run review -- pull --out <dir>
///   npm run review -- approve --key <key>
///   npm run review -- reject --key <key> [--reason <text>]
///   npm run review -- history [--device <id>] [--run <uuid>]
///   npm run review -- purge --device <id> --yes
///
/// or through the umbrella: `npm run admin -- review <same args>`.
///
/// All commands accept [--endpoint <url>]. `list` shows both the
/// quarantine queue and the legacy `imgs/` prefix; `pull` downloads
/// each pending image with its run record for local inspection. Only
/// the operator credential opens the review surface.

import { join } from 'node:path';
import { argv, exit } from 'node:process';
import {
  api,
  apiDelete,
  type Cli,
  defaultEndpoint,
  fail,
  HttpError,
  isDeviceId,
  isMainModule,
  isRunId,
  operatorCredential,
  outputRoot,
  standaloneCli,
  terminalSafe,
  writeFileSafe,
} from './shared';

interface ReviewObject {
  key: string;
  source: string;
  deviceId?: string;
  runId?: string;
  size: number;
  uploaded: string;
}

function usage(cli: Cli): never {
  console.error(
    [
      'usage:',
      `  ${cli.prog} list [--endpoint <url>]`,
      `  ${cli.prog} pull --out <dir> [--endpoint <url>]`,
      `  ${cli.prog} approve --key <key> [--endpoint <url>]`,
      `  ${cli.prog} reject --key <key> [--reason <text>] [--endpoint <url>]`,
      `  ${cli.prog} history [--device <id>] [--run <uuid>] [--endpoint <url>]`,
      `  ${cli.prog} purge --device <id> --yes [--endpoint <url>]`,
    ].join('\n'),
  );
  exit(2);
}

function baseUrl(endpoint: string): string {
  return endpoint.replace(/\/+$/, '');
}

async function listSource(
  endpoint: string,
  token: string,
  source: 'quarantine' | 'legacy',
): Promise<ReviewObject[]> {
  const all: ReviewObject[] = [];
  let cursor: string | null = null;
  do {
    const query = new URLSearchParams({ source });
    if (cursor !== null) query.set('cursor', cursor);
    const page = (await api(endpoint, token, `/v1/admin/review/list?${query}`)) as {
      objects?: ReviewObject[];
      cursor?: string | null;
    };
    all.push(...(page.objects ?? []));
    cursor = page.cursor ?? null;
  } while (cursor !== null);
  return all;
}

async function fetchBytes(endpoint: string, token: string, path: string): Promise<Uint8Array> {
  const response = await fetch(`${baseUrl(endpoint)}${path}`, {
    headers: { authorization: `Bearer ${token}` },
  });
  if (!response.ok) {
    throw new HttpError(response.status, `GET ${path}: HTTP ${response.status}`);
  }
  return new Uint8Array(await response.arrayBuffer());
}

function writeBytes(root: string, rel: string, bytes: Uint8Array): void {
  // 0700 dirs / 0600 files, confined to the output root and
  // symlink-refusing below it (#119 SEC-119-21).
  writeFileSafe(root, rel, bytes);
}

function objectPath(route: string, key: string): string {
  return `/v1/admin/${route}?key=${encodeURIComponent(key)}`;
}

export async function run(argvRest: string[], cli: Cli = standaloneCli('review')): Promise<void> {
  let endpoint = defaultEndpoint;
  const args: string[] = [];
  for (let i = 0; i < argvRest.length; i++) {
    if (argvRest[i] === '--endpoint') {
      if (i + 1 >= argvRest.length) usage(cli);
      endpoint = argvRest[++i];
    } else {
      args.push(argvRest[i]);
    }
  }
  const [command, ...rest] = args;
  if (command === undefined) usage(cli);
  const { token } = operatorCredential(endpoint);

  if (command === 'list') {
    if (rest.length > 0) usage(cli);
    for (const source of ['quarantine', 'legacy'] as const) {
      const objects = await listSource(endpoint, token, source);
      for (const object of objects) {
        console.log(
          `${source}\t${terminalSafe(String(object.key))}\t` +
            `${terminalSafe(String(object.uploaded))}\t${object.size}`,
        );
      }
      console.log(`${source}: ${objects.length} awaiting review`);
    }
    return;
  }

  if (command === 'pull') {
    let out: string | null = null;
    for (let i = 0; i < rest.length; i++) {
      if (rest[i] === '--out' && i + 1 < rest.length) out = rest[++i];
      else usage(cli);
    }
    if (out === null) usage(cli);
    const root = outputRoot(out);
    let count = 0;
    for (const source of ['quarantine', 'legacy'] as const) {
      for (const object of await listSource(endpoint, token, source)) {
        // Server-supplied ids become local paths below; they must be
        // the exact shapes the service writes (#119 SEC-119-04).
        if (!isDeviceId(object.deviceId) || !isRunId(object.runId)) {
          console.error(`skipping unparseable key: ${terminalSafe(String(object.key))}`);
          continue;
        }
        const stem = `${source}/${object.deviceId}/${object.runId}`;
        const image = await fetchBytes(endpoint, token, objectPath('review/object', object.key));
        const recordKey = `runs/${object.deviceId}/${object.runId}.json`;
        const record = await fetchBytes(endpoint, token, objectPath('export/object', recordKey));
        writeBytes(root, `${stem}.jpg`, image);
        writeBytes(root, `${stem}.json`, record);
        console.log(terminalSafe(join(root, `${stem}.jpg`)));
        count++;
      }
    }
    console.log(`pulled ${count} artifact(s) into ${out}`);
    return;
  }

  if (command === 'approve' || command === 'reject') {
    let key: string | null = null;
    let reason: string | undefined;
    for (let i = 0; i < rest.length; i++) {
      if (rest[i] === '--key' && i + 1 < rest.length) key = rest[++i];
      else if (command === 'reject' && rest[i] === '--reason' && i + 1 < rest.length) {
        reason = rest[++i];
      } else usage(cli);
    }
    if (key === null) usage(cli);
    await api(endpoint, token, `/v1/admin/review/${command}`, {
      key,
      ...(reason === undefined ? {} : { reason }),
    });
    console.log(`${command}d ${terminalSafe(key)}`);
    return;
  }

  if (command === 'purge') {
    let deviceId: string | null = null;
    let confirmed = false;
    for (let i = 0; i < rest.length; i++) {
      if (rest[i] === '--device' && i + 1 < rest.length) deviceId = rest[++i];
      else if (rest[i] === '--yes') confirmed = true;
      else usage(cli);
    }
    if (deviceId === null || !confirmed) {
      console.error('purge erases every object the device contributed; pass --yes to confirm');
      usage(cli);
    }
    if (!isDeviceId(deviceId)) {
      console.error('deviceId must be 32 lowercase hex chars');
      usage(cli);
    }
    const result = await apiDelete(endpoint, token, `/v1/admin/devices/${deviceId}/data`);
    console.log(terminalSafe(JSON.stringify(result)));
    return;
  }

  if (command === 'history') {
    const query = new URLSearchParams();
    for (let i = 0; i < rest.length; i++) {
      if (rest[i] === '--device' && i + 1 < rest.length) {
        const value = rest[++i];
        if (!isDeviceId(value)) {
          console.error('deviceId must be 32 lowercase hex chars');
          usage(cli);
        }
        query.set('deviceId', value);
      } else if (rest[i] === '--run' && i + 1 < rest.length) {
        const value = rest[++i];
        if (!isRunId(value)) {
          console.error('runId must be a UUID');
          usage(cli);
        }
        query.set('runId', value);
      } else usage(cli);
    }
    const suffix = query.toString();
    const history = await api(
      endpoint,
      token,
      `/v1/admin/review/history${suffix === '' ? '' : `?${suffix}`}`,
    );
    console.log(terminalSafe(JSON.stringify(history, null, 2)));
    return;
  }

  usage(cli);
}

if (isMainModule(import.meta.url)) {
  try {
    await run(argv.slice(2));
  } catch (error) {
    fail(error);
  }
}
