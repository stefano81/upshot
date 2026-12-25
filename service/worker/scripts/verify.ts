/// Re-checks a local corpus against its manifest (#120's stretch
/// goal): re-hashes every record and image, re-runs the join, and
/// recomputes the run status — no service, no credential. The
/// verdicts are src/export-verify.ts, the same module the worker's
/// tests execute, so the check cannot drift from the export.
///
///   npm run admin -- verify --out <dir>
///   npm run verify -- --out <dir>
///
/// Exits 1 when anything is missing, altered, or no longer earns the
/// status the manifest recorded.

import { existsSync, readFileSync } from 'node:fs';
import { join, resolve, sep } from 'node:path';
import { argv, exit } from 'node:process';
import { type Manifest, type ManifestEntry, verifyLocalRun } from '../src/export-verify';
import { type Cli, fail, isMainModule, standaloneCli, terminalSafe } from './shared';

function usage(cli: Cli): never {
  console.error(
    [
      `usage: ${cli.prog} --out <dir>`,
      '',
      '  --out  the corpus directory a previous export wrote (its manifest.json)',
    ].join('\n'),
  );
  exit(2);
}

/** A manifest-relative path, refused when it escapes the corpus. */
function corpusPath(root: string, rel: string): string | null {
  const base = resolve(root);
  const path = resolve(base, rel);
  if (path !== base && !path.startsWith(base + sep)) return null;
  return path;
}

function readBytes(path: string | null): Uint8Array | null {
  if (path === null || !existsSync(path)) return null;
  try {
    return new Uint8Array(readFileSync(path));
  } catch {
    return null;
  }
}

function isEntry(value: unknown): value is ManifestEntry {
  if (typeof value !== 'object' || value === null) return false;
  const entry = value as Record<string, unknown>;
  return (
    typeof entry.deviceId === 'string' &&
    typeof entry.runId === 'string' &&
    (entry.status === 'complete' ||
      entry.status === 'records-only' ||
      entry.status === 'quarantined') &&
    typeof entry.record === 'string' &&
    typeof entry.recordSha256 === 'string' &&
    (entry.image === null || typeof entry.image === 'string') &&
    (entry.imageSha256 === null || typeof entry.imageSha256 === 'string') &&
    (entry.imageStoredSha256 === null || typeof entry.imageStoredSha256 === 'string') &&
    typeof entry.imageStripped === 'boolean'
  );
}

export async function run(args: string[], cli: Cli = standaloneCli('verify')): Promise<void> {
  let outDir: string | null = null;
  for (let i = 0; i < args.length; i++) {
    if (args[i] === '--out') {
      if (i + 1 >= args.length) usage(cli);
      outDir = args[++i];
    } else {
      usage(cli);
    }
  }
  if (outDir === null) usage(cli);

  const manifestPath = join(outDir, 'manifest.json');
  if (!existsSync(manifestPath)) {
    console.error(`no manifest at ${manifestPath} — run an export first`);
    exit(1);
  }
  let manifest: Manifest;
  try {
    manifest = JSON.parse(readFileSync(manifestPath, 'utf8')) as Manifest;
  } catch {
    console.error(`manifest at ${manifestPath} is not valid JSON`);
    exit(1);
  }
  if (!Array.isArray(manifest.runs)) {
    console.error(`manifest at ${manifestPath} has no runs array`);
    exit(1);
  }

  let complete = 0;
  let recordsOnly = 0;
  let quarantined = 0;
  const problems: string[] = [];

  for (const value of manifest.runs) {
    if (!isEntry(value)) {
      problems.push('malformed manifest entry');
      continue;
    }
    const entry = value;
    const label = `${terminalSafe(entry.deviceId)}/${terminalSafe(entry.runId)}`;

    if (entry.status === 'quarantined') {
      // The manifest already records the verdict; only check that
      // the quarantined bytes are where it says.
      const path = corpusPath(outDir, entry.record);
      if (path === null) {
        problems.push(`${label}: record path escapes the corpus (${terminalSafe(entry.record)})`);
      } else if (!existsSync(path)) {
        problems.push(`${label}: quarantined record missing (${terminalSafe(entry.record)})`);
      } else {
        quarantined++;
      }
      continue;
    }

    const recordPath = corpusPath(outDir, entry.record);
    if (recordPath === null) {
      problems.push(`${label}: record path escapes the corpus (${terminalSafe(entry.record)})`);
      continue;
    }
    const imagePath = entry.image === null ? null : corpusPath(outDir, entry.image);
    if (entry.image !== null && imagePath === null) {
      problems.push(`${label}: image path escapes the corpus (${terminalSafe(entry.image)})`);
      continue;
    }

    const check = await verifyLocalRun(entry, readBytes(recordPath), readBytes(imagePath));
    let entryOk = true;
    if (!check.recordPresent) {
      problems.push(`${label}: record missing (${terminalSafe(entry.record)})`);
      entryOk = false;
    } else if (!check.recordHashOk) {
      problems.push(`${label}: record bytes do not hash to the manifest`);
      entryOk = false;
    } else if (!check.recordJoinOk) {
      problems.push(`${label}: record does not join its key`);
      entryOk = false;
    }
    if (check.imageExpected && !check.imagePresent) {
      problems.push(`${label}: image missing (${terminalSafe(entry.image ?? '')})`);
      entryOk = false;
    } else if (check.imageExpected && !check.imageHashOk) {
      problems.push(`${label}: image bytes do not match the manifest`);
      entryOk = false;
    } else if (check.imageExpected && !check.imageBytesVerified) {
      problems.push(`${label}: image bytes do not hash to the record's artifactHash`);
      entryOk = false;
    } else if (check.imageExpected && !check.joinVerified) {
      problems.push(`${label}: image does not join its record`);
      entryOk = false;
    }
    if (!check.statusMatches) {
      problems.push(`${label}: status is ${check.status}, manifest says ${entry.status}`);
      entryOk = false;
    }
    if (entryOk) {
      if (entry.status === 'complete') complete++;
      else recordsOnly++;
    }
  }

  const orphans = Array.isArray(manifest.orphanedImages) ? manifest.orphanedImages.length : 0;
  const exportedAt = typeof manifest.exportedAt === 'string' ? manifest.exportedAt : 'unknown';
  console.log(`manifest ${terminalSafe(manifestPath)} (exported ${terminalSafe(exportedAt)})`);
  console.log(
    `  runs: ${manifest.runs.length} — complete ${complete}, ` +
      `records-only ${recordsOnly}, quarantined ${quarantined}`,
  );
  if (orphans > 0) console.log(`  orphaned images: ${orphans}`);
  if (problems.length === 0) {
    console.log('  verified: every record and image matches the manifest');
    return;
  }
  console.error(`  ${problems.length} problem(s):`);
  for (const problem of problems) console.error(`    ${problem}`);
  exit(1);
}

if (isMainModule(import.meta.url)) {
  run(argv.slice(2)).catch(fail);
}
