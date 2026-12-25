/// The operator's one-glance service view (#120): pending
/// enrollments, the exportable corpus and what of it a local export
/// already holds, the budget fuse, and the export-cadence deadline
/// the 90-day corpus/ lifecycle sets.
///
///   npm run admin -- status [--endpoint <url>] [--out <dir>] [--by <date>]
///   npm run status -- [--endpoint <url>] [--out <dir>] [--by <date>]
///
/// `--out` diffs the bucket against a previous export's manifest, so
/// "unexported" is literal: runs/images the service has that the
/// local corpus does not. `--by` answers the cadence question for a
/// planned export date (YYYY-MM-DD, or Nd from today): how many image
/// objects would expire records-only if no export runs by then.

import { existsSync, readFileSync } from 'node:fs';
import { join } from 'node:path';
import { argv, exit } from 'node:process';
import {
  corpusExpiry,
  expiringBy,
  joinKey,
  type ListedObject,
  type Manifest,
  parseExportKey,
} from '../src/export-verify';
import { listAll } from './export';
import {
  api,
  type Cli,
  defaultEndpoint,
  fail,
  formatSpan,
  HttpError,
  isMainModule,
  operatorCredential,
  standaloneCli,
  terminalSafe,
} from './shared';

const dayMs = 86400_000;

type PendingRow = { device_id: string; created_at: number };

type Stats = {
  version: string;
  devices: number;
  today: { day: string; runs: number; bytes: number };
  fuse: { chargedBytes: number; maxBytes: number; remainingBytes: number };
  switches: { disabled: boolean; imageUploadsDisabled: boolean };
};

type Options = {
  endpoint: string;
  outDir: string | null;
  by: Date | null;
};

function usage(cli: Cli): never {
  console.error(
    [
      `usage: ${cli.prog} [--endpoint <url>] [--out <dir>] [--by <date>]`,
      '',
      '  --endpoint  service base URL; default the official instance,',
      '             http://localhost:8787 against a local `npm run dev`',
      '  --out       a previous export directory; diff the bucket against its',
      '             manifest so "unexported" counts what it is missing',
      '  --by        planned export date (YYYY-MM-DD, or Nd from today);',
      '             count the images that expire records-only before then',
    ].join('\n'),
  );
  exit(2);
}

function parseBy(raw: string, now: Date): Date | null {
  const relative = /^(\d+)d$/.exec(raw);
  if (relative !== null) {
    const parsed = new Date(now.getTime() + Number(relative[1]) * dayMs);
    return Number.isNaN(parsed.getTime()) ? null : parsed;
  }
  if (!/^\d{4}-\d{2}-\d{2}$/.test(raw)) return null;
  // End of the named UTC day: an export "by" that date still races
  // the lifecycle's own deletion sweep, so the count is inclusive.
  const parsed = new Date(`${raw}T23:59:59Z`);
  if (Number.isNaN(parsed.getTime())) return null;
  // Date.parse normalizes impossible days (Feb 30 → Mar 2); reject
  // rather than silently answer for a date the operator did not name.
  return parsed.toISOString().slice(0, 10) === raw ? parsed : null;
}

function parseArgs(args: string[], cli: Cli): Options {
  let endpoint = defaultEndpoint;
  let outDir: string | null = null;
  let by: Date | null = null;
  const now = new Date();
  for (let i = 0; i < args.length; i++) {
    if (args[i] === '--endpoint') {
      if (i + 1 >= args.length) usage(cli);
      endpoint = args[++i];
    } else if (args[i] === '--out') {
      if (i + 1 >= args.length) usage(cli);
      outDir = args[++i];
    } else if (args[i] === '--by') {
      if (i + 1 >= args.length) usage(cli);
      by = parseBy(args[++i], now);
      if (by === null) {
        console.error('--by must be YYYY-MM-DD or Nd (days from today)');
        usage(cli);
      }
    } else {
      usage(cli);
    }
  }
  return { endpoint, outDir, by };
}

function formatBytes(bytes: number): string {
  if (bytes >= 1024 ** 3) return `${(bytes / 1024 ** 3).toFixed(2)} GB`;
  if (bytes >= 1024 ** 2) return `${(bytes / 1024 ** 2).toFixed(1)} MB`;
  if (bytes >= 1024) return `${(bytes / 1024).toFixed(1)} KB`;
  return `${bytes} B`;
}

function day(date: Date): string {
  return date.toISOString().slice(0, 10);
}

function sumBytes(objects: readonly ListedObject[]): number {
  return objects.reduce((total, object) => total + object.size, 0);
}

function nextExpiryOf(objects: readonly ListedObject[]): Date | null {
  let next: number | null = null;
  for (const object of objects) {
    const expiry = corpusExpiry(object.uploaded).getTime();
    if (Number.isNaN(expiry)) continue;
    if (next === null || expiry < next) next = expiry;
  }
  return next === null ? null : new Date(next);
}

type ExportDiff = {
  manifestFound: boolean;
  exportedAt: string | null;
  endpoint: string | null;
  runs: number;
  runBytes: number;
  images: number;
  imageBytes: number;
  imageObjects: ListedObject[];
};

/** What the bucket has that `<out>/manifest.json` does not. A
 *  missing or unreadable manifest means nothing was exported there,
 *  so the whole exportable corpus is unexported. */
function diffAgainstExport(
  outDir: string,
  runs: readonly ListedObject[],
  images: readonly ListedObject[],
): ExportDiff {
  const exportedRuns = new Set<string>();
  const exportedImages = new Set<string>();
  let manifestFound = false;
  let exportedAt: string | null = null;
  let manifestEndpoint: string | null = null;
  const manifestPath = join(outDir, 'manifest.json');
  if (existsSync(manifestPath)) {
    try {
      const manifest = JSON.parse(readFileSync(manifestPath, 'utf8')) as Manifest;
      if (Array.isArray(manifest.runs)) {
        manifestFound = true;
        exportedAt = typeof manifest.exportedAt === 'string' ? manifest.exportedAt : null;
        manifestEndpoint = typeof manifest.endpoint === 'string' ? manifest.endpoint : null;
        for (const entry of manifest.runs) {
          if (typeof entry?.deviceId !== 'string' || typeof entry?.runId !== 'string') continue;
          const key = joinKey(entry.deviceId, entry.runId);
          exportedRuns.add(key);
          if (typeof entry.image === 'string') exportedImages.add(key);
        }
      }
    } catch {
      // Unreadable manifest: treat it as no export, not as a crash.
    }
  }

  const diff: ExportDiff = {
    manifestFound,
    exportedAt,
    endpoint: manifestEndpoint,
    runs: 0,
    runBytes: 0,
    images: 0,
    imageBytes: 0,
    imageObjects: [],
  };
  for (const run of runs) {
    const parts = parseExportKey(run.key);
    if (parts === null) continue;
    if (!exportedRuns.has(joinKey(parts.deviceId, parts.runId))) {
      diff.runs++;
      diff.runBytes += run.size;
    }
  }
  for (const image of images) {
    const parts = parseExportKey(image.key);
    if (parts === null) continue;
    if (!exportedImages.has(joinKey(parts.deviceId, parts.runId))) {
      diff.images++;
      diff.imageBytes += image.size;
      diff.imageObjects.push(image);
    }
  }
  return diff;
}

async function fetchStats(endpoint: string, token: string): Promise<Stats | null> {
  try {
    return (await api(endpoint, token, '/v1/stats')) as Stats;
  } catch (error) {
    // A service deployed before #120 has no stats route; the rest of
    // the view is still worth printing.
    if (error instanceof HttpError && error.status === 404) return null;
    throw error;
  }
}

export async function run(args: string[], cli: Cli = standaloneCli('status')): Promise<void> {
  const { endpoint, outDir, by } = parseArgs(args, cli);
  const { token } = operatorCredential(endpoint);
  const now = new Date();

  const [listed, stats, runs, images] = await Promise.all([
    api(endpoint, token, '/v1/admin/enrollments?status=pending').then(
      (value) => value as { enrollments?: PendingRow[] },
    ),
    fetchStats(endpoint, token),
    listAll(endpoint, token, 'runs'),
    listAll(endpoint, token, 'corpus'),
  ]);

  const pending = listed.enrollments ?? [];
  const nowSeconds = Math.floor(now.getTime() / 1000);
  let oldest: number | null = null;
  for (const row of pending) {
    if (oldest === null || row.created_at < oldest) oldest = row.created_at;
  }
  const oldestText =
    oldest === null ? '' : ` (oldest ${formatSpan(Math.max(0, nowSeconds - oldest))})`;

  // The exportable corpus and its join: a run without a corpus
  // image is records-only today — expired, still in quarantine, or
  // never uploaded.
  const imageJoins = new Set<string>();
  const cadenceImages: ListedObject[] = [];
  let unparseableImages = 0;
  for (const image of images) {
    const parts = parseExportKey(image.key);
    if (parts === null) {
      unparseableImages++;
      continue;
    }
    imageJoins.add(joinKey(parts.deviceId, parts.runId));
    cadenceImages.push(image);
  }
  let recordsOnlyNow = 0;
  for (const run of runs) {
    const parts = parseExportKey(run.key);
    if (parts === null) continue;
    if (!imageJoins.has(joinKey(parts.deviceId, parts.runId))) recordsOnlyNow++;
  }

  console.log(`endpoint ${endpoint}`);
  console.log('');
  console.log(`enrollments  ${pending.length} pending${oldestText}`);
  console.log(
    `corpus       ${runs.length} runs (${formatBytes(sumBytes(runs))}), ` +
      `${images.length} images (${formatBytes(sumBytes(images))})`,
  );
  if (recordsOnlyNow > 0) {
    console.log(
      `             ${recordsOnlyNow} run${recordsOnlyNow === 1 ? '' : 's'} ` +
        `${recordsOnlyNow === 1 ? 'has' : 'have'} no corpus image (records-only)`,
    );
  }
  if (unparseableImages > 0) {
    console.log(`             ${unparseableImages} image keys do not parse (bucket drift)`);
  }

  if (outDir !== null) {
    const diff = diffAgainstExport(outDir, runs, images);
    const since =
      diff.manifestFound && diff.exportedAt !== null
        ? ` (exported ${terminalSafe(diff.exportedAt.slice(0, 10))})`
        : '';
    const where = diff.manifestFound ? `${outDir} manifest${since}` : `${outDir} (no manifest yet)`;
    console.log(
      `unexported   ${diff.runs} runs (${formatBytes(diff.runBytes)}), ` +
        `${diff.images} images (${formatBytes(diff.imageBytes)}) — not in ${where}`,
    );
    if (diff.endpoint !== null && diff.endpoint !== endpoint) {
      console.log(`             warning: that manifest is from ${terminalSafe(diff.endpoint)}`);
    }
    const nextUnexported = nextExpiryOf(diff.imageObjects);
    if (nextUnexported !== null) {
      console.log(`             next unexported image expires ${day(nextUnexported)}`);
    }
    if (by !== null && diff.imageObjects.length > 0) {
      const atRisk = expiringBy(diff.imageObjects, by);
      console.log(
        atRisk === 0
          ? `             no unexported image expires by ${day(by)}`
          : `             ${atRisk} of those expire${atRisk === 1 ? 's' : ''} by ${day(by)} — export before then`,
      );
    }
  }

  if (stats === null) {
    console.log('fuse         unavailable — this service predates GET /v1/stats');
  } else {
    const { chargedBytes, maxBytes, remainingBytes } = stats.fuse;
    const percent = maxBytes === 0 ? 0 : (chargedBytes / maxBytes) * 100;
    const tripped = chargedBytes >= maxBytes;
    console.log(
      `fuse         ${formatBytes(chargedBytes)} / ${formatBytes(maxBytes)} charged ` +
        `(${percent.toFixed(0)}%) — ${tripped ? 'FUSE TRIPPED, image uploads 503' : `${formatBytes(remainingBytes)} headroom`}`,
    );
    console.log(
      `             today ${stats.today.day}: ${stats.today.runs} runs, ` +
        `${formatBytes(stats.today.bytes)}`,
    );
    if (stats.switches.disabled) console.log('             service is DISABLED (kill switch)');
    if (stats.switches.imageUploadsDisabled) {
      console.log('             image uploads are DISABLED (kill switch)');
    }
  }

  if (cadenceImages.length === 0) {
    console.log('cadence      no corpus images — nothing for the lifecycle to expire');
    return;
  }
  const next = nextExpiryOf(cadenceImages);
  const nextCount =
    next === null
      ? 0
      : cadenceImages.filter((image) => corpusExpiry(image.uploaded).getTime() === next.getTime())
          .length;
  console.log(
    `cadence      ${cadenceImages.length} images expire 90d after upload ` +
      '(records-only in a later export)',
  );
  if (next !== null) {
    console.log(
      `             next: ${nextCount} on ${day(next)} — export by ${day(new Date(next.getTime() - dayMs))}`,
    );
  }
  const buckets = [7, 30, 60].map(
    (days) => `${days}d: ${expiringBy(cadenceImages, new Date(now.getTime() + days * dayMs))}`,
  );
  console.log(`             ${buckets.join(' · ')}`);
  if (by !== null) {
    const count = expiringBy(cadenceImages, by);
    console.log(
      `             by ${day(by)}: ${count} image${count === 1 ? '' : 's'} would export records-only`,
    );
  }
}

if (isMainModule(import.meta.url)) {
  run(argv.slice(2)).catch(fail);
}
