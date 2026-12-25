/// Exports the collected corpus, verifiably (#108 — M4's export
/// half). Run from service/worker:
///
///   npm run export -- --out <dir> [--endpoint <url>]
///   npm run admin -- export --out <dir> [--endpoint <url>]
///
/// Lists runs/ and corpus/ through the admin surface, joins them on
/// (deviceId, runId), downloads, and verifies every object against
/// its customMetadata hash (stored ≠ artifactHash is expected only
/// for EXIF-stripped images — the manifest says which). The local
/// corpus:
///
///   <out>/records/<deviceId>/<runId>.json
///   <out>/images/<deviceId>/<runId>.jpg
///   <out>/quarantine/…            objects that failed verification
///   <out>/manifest.json           the join, statuses, hashes
///
/// Records whose image object is absent export records-only — the
/// 90-day corpus/ lifecycle, an image still in quarantine, or a
/// never-uploaded image; the manifest
/// carries the uploaded timestamps so the consumer can tell which.
/// Re-runs resume: when a local file exists, one head request
/// decides whether it already is the verified object (R2's listing
/// carries no customMetadata, so the hash cannot ride the list —
/// the head/object endpoints are its source). Everything downloaded
/// is untrusted data: JSON is parsed (never executed), paths are
/// derived from shape-validated keys, bytes are written verbatim.
/// Exits 1 when anything failed verification — the manifest and
/// quarantines still land, with reasons.
///
/// The verification verdicts and status rules live in
/// src/export-verify.ts, shared with the worker's tests.

import { existsSync, readFileSync } from 'node:fs';
import { join } from 'node:path';
import { argv, exit } from 'node:process';

import { sha256Hex } from '../src/auth';
import {
  buildManifest,
  joinKey,
  parseExportKey,
  parseRecordForJoin,
  runStatus,
  verifyImageJoin,
  verifyStoredBytes,
  type ListedObject,
  type ManifestEntry,
  type ObjectMetadata,
  type OrphanedImage,
  type Store,
} from '../src/export-verify';
import {
  api,
  type Cli,
  defaultEndpoint,
  fail,
  HttpError,
  isMainModule,
  operatorCredential,
  outputRoot,
  standaloneCli,
  terminalSafe,
  writeFileSafe,
} from './shared';

function usage(cli: Cli): never {
  console.error(
    [
      `usage: ${cli.prog} --out <dir> [--endpoint <url>]`,
      '',
      '  --out       corpus directory (created; re-runs resume into it)',
      '  --endpoint  service base URL; default the official instance,',
      '             http://localhost:8787 against a local `npm run dev`',
    ].join('\n'),
  );
  exit(2);
}

/** All objects of one store, every page followed. Exported for
 *  `status`, which reads the same index for its cadence view. */
export async function listAll(
  endpoint: string,
  token: string,
  store: Store,
): Promise<ListedObject[]> {
  const all: ListedObject[] = [];
  let cursor: string | null = null;
  do {
    const query = new URLSearchParams({ store });
    if (cursor !== null) query.set('cursor', cursor);
    const page = (await api(endpoint, token, `/v1/admin/export/list?${query.toString()}`)) as {
      objects?: ListedObject[];
      cursor?: string | null;
    };
    all.push(...(page.objects ?? []));
    cursor = page.cursor ?? null;
  } while (cursor !== null);
  return all;
}

function objectUrl(endpoint: string, route: string, key: string): string {
  return `${endpoint.replace(/\/+$/, '')}/v1/admin/export/${route}?key=${encodeURIComponent(key)}`;
}

/** One object's metadata, from the head endpoint. */
async function headObject(endpoint: string, token: string, key: string): Promise<ObjectMetadata> {
  const response = await fetch(objectUrl(endpoint, 'head', key), {
    headers: { authorization: `Bearer ${token}` },
  });
  if (!response.ok) {
    throw new HttpError(response.status, `head ${key}: HTTP ${response.status}`);
  }
  return (await response.json()) as ObjectMetadata;
}

/** One object's bytes and metadata, from the object endpoint — the
 *  metadata rides as response headers. */
async function fetchObject(
  endpoint: string,
  token: string,
  key: string,
): Promise<{ bytes: Uint8Array; metadata: ObjectMetadata }> {
  const response = await fetch(objectUrl(endpoint, 'object', key), {
    headers: { authorization: `Bearer ${token}` },
  });
  if (!response.ok) {
    throw new HttpError(response.status, `object ${key}: HTTP ${response.status}`);
  }
  const sha256 = response.headers.get('x-r2-sha256');
  const stripped = response.headers.get('x-r2-stripped');
  const uploaded = response.headers.get('x-r2-uploaded') ?? '';
  return {
    bytes: new Uint8Array(await response.arrayBuffer()),
    metadata: {
      size: Number(response.headers.get('content-length') ?? '0'),
      uploaded,
      ...(sha256 === null || sha256 === '' ? {} : { sha256 }),
      ...(stripped === null ? {} : { stripped }),
    },
  };
}

/** An object's bytes and metadata, resume-aware: when a local file
 *  exists, one head request decides whether it already is the
 *  verified object (sha256 match) — the fetch is skipped. Stripped
 *  images never match their received-bytes hash, so they always
 *  re-download; they are ≤ 512 KiB. */
async function getVerifiedObject(
  endpoint: string,
  token: string,
  listed: ListedObject,
  absPath: string,
): Promise<{ bytes: Uint8Array; metadata: ObjectMetadata }> {
  if (existsSync(absPath)) {
    const metadata = await headObject(endpoint, token, listed.key);
    if (metadata.sha256 !== undefined) {
      const local = new Uint8Array(readFileSync(absPath));
      if ((await sha256Hex(local)) === metadata.sha256) {
        return { bytes: local, metadata };
      }
    }
  }
  return fetchObject(endpoint, token, listed.key);
}

function writeBytes(root: string, rel: string, bytes: Uint8Array): void {
  // 0700 dirs / 0600 files, confined to the output root and
  // symlink-refusing below it (#119 SEC-119-21).
  writeFileSafe(root, rel, bytes);
}

export async function run(args: string[], cli: Cli = standaloneCli('export')): Promise<void> {
  let outDir: string | null = null;
  let endpoint = defaultEndpoint;
  for (let i = 0; i < args.length; i++) {
    if (args[i] === '--out') {
      if (i + 1 >= args.length) usage(cli);
      outDir = args[++i];
    } else if (args[i] === '--endpoint') {
      if (i + 1 >= args.length) usage(cli);
      endpoint = args[++i];
    } else {
      usage(cli);
    }
  }
  if (outDir === null) usage(cli);
  const root = outputRoot(outDir);
  const { token } = operatorCredential(endpoint);

  const records = await listAll(endpoint, token, 'runs');
  const images = await listAll(endpoint, token, 'corpus');
  console.log(`listed ${records.length} records, ${images.length} image objects`);

  // The join: an image belongs to the record with the same
  // (deviceId, runId). Listing keys that do not parse are bucket
  // drift — noted as orphans, never silently dropped (and never
  // fetched: the object endpoints' shape validation would refuse
  // them anyway).
  const imageByJoin = new Map<string, ListedObject>();
  const orphans: OrphanedImage[] = [];
  for (const image of images) {
    const parts = parseExportKey(image.key);
    if (parts === null) {
      orphans.push({ key: image.key, uploaded: image.uploaded, note: 'unparseable key' });
      continue;
    }
    imageByJoin.set(joinKey(parts.deviceId, parts.runId), image);
  }

  const entries: ManifestEntry[] = [];
  const recordJoins = new Set<string>();
  let complete = 0;
  let recordsOnly = 0;
  let quarantined = 0;

  // Records first — a record's parsed artifactHash verifies its
  // image. Sorted by key for a deterministic order.
  for (const listed of [...records].sort((a, b) => a.key.localeCompare(b.key))) {
    const parts = parseExportKey(listed.key);
    if (parts === null) {
      console.error(`skipping unparseable record key: ${terminalSafe(listed.key)}`);
      continue;
    }
    recordJoins.add(joinKey(parts.deviceId, parts.runId));
    const relPath = `records/${parts.deviceId}/${parts.runId}.json`;
    const { bytes, metadata } = await getVerifiedObject(
      endpoint,
      token,
      listed,
      join(root, relPath),
    );

    // Untrusted data: parse, never execute.
    let value: unknown;
    let parseReason: string | null = null;
    try {
      value = JSON.parse(new TextDecoder().decode(bytes));
    } catch {
      parseReason = 'record is not valid JSON';
    }
    const shape =
      parseReason !== null
        ? ({ ok: false, reason: parseReason } as const)
        : parseRecordForJoin(value, parts);

    const bytesVerified = await verifyStoredBytes(bytes, metadata);
    const recordVerified = bytesVerified && shape.ok;
    const parsed = shape.ok ? shape.record : null;

    const image = imageByJoin.get(joinKey(parts.deviceId, parts.runId)) ?? null;

    let imagePath: string | null = null;
    let imageSha256: string | null = null;
    let imageStoredSha256: string | null = null;
    let imageStripped = false;
    let imageUploaded: string | null = null;
    let note: string | undefined;
    let imageBytesVerified = true;
    let joinVerified = true;

    if (recordVerified) {
      // The verified record lands in the corpus (getVerifiedObject
      // reads or fetches; it does not write).
      writeBytes(root, relPath, bytes);
      if (image === null) {
        // Records-only: the image object is gone (lifecycle) or was
        // never uploaded — the consumer tells which from the
        // record's uploaded date against the 90-day corpus/ expiry.
      } else {
        const imageRel = `images/${parts.deviceId}/${parts.runId}.jpg`;
        const fetched = await getVerifiedObject(endpoint, token, image, join(root, imageRel));
        const imageBytes = fetched.bytes;
        const imageMetadata = fetched.metadata;
        imageSha256 = imageMetadata.sha256 ?? null;
        imageStripped = imageMetadata.stripped === 'true';
        imageUploaded = imageMetadata.uploaded;
        imageStoredSha256 = await sha256Hex(imageBytes);
        // Non-stripped images are stored verbatim — the bytes must
        // hash to customMetadata. Stripped ones cannot be re-hashed
        // (rewritten server-side after ingress verification); the
        // join below is their verification.
        imageBytesVerified = imageStripped || (await verifyStoredBytes(imageBytes, imageMetadata));
        joinVerified = parsed !== null && verifyImageJoin(imageMetadata, parsed);
        if (imageBytesVerified && joinVerified) {
          imagePath = imageRel;
          writeBytes(root, imageRel, imageBytes);
        } else {
          const reason = !imageBytesVerified
            ? 'image bytes do not hash to customMetadata sha256'
            : 'image customMetadata sha256 does not match the record artifactHash';
          writeBytes(root, `quarantine/${imageRel}`, imageBytes);
          note = `image quarantined: ${reason}`;
        }
      }
    } else {
      let reason: string;
      if (!bytesVerified) {
        reason = 'record bytes do not hash to customMetadata sha256';
      } else if (!shape.ok) {
        reason = shape.reason;
      } else {
        reason = 'unreachable — recordVerified would be true';
      }
      writeBytes(root, `quarantine/${relPath}`, bytes);
      note = `record quarantined: ${reason}`;
      if (image !== null) {
        // The image's join is unverifiable without its record; it
        // stays in the bucket, the manifest keeps its listing
        // metadata, and the bytes are not exported.
        note += ' — image object exists, not exported';
        imageUploaded = image.uploaded;
      }
    }

    const status = runStatus({
      recordVerified,
      imagePresent: image !== null,
      imageBytesVerified,
      joinVerified,
    });
    if (status === 'complete') complete++;
    else if (status === 'records-only') recordsOnly++;
    else quarantined++;

    entries.push({
      deviceId: parts.deviceId,
      runId: parts.runId,
      status,
      record: recordVerified ? relPath : `quarantine/${relPath}`,
      recordSha256: metadata.sha256 ?? '',
      recordUploaded: metadata.uploaded || listed.uploaded,
      image: imagePath,
      imageSha256,
      imageStoredSha256,
      imageStripped,
      imageUploaded,
      ...(note === undefined ? {} : { note }),
    });
  }

  // Orphaned images: no record object carries their join key.
  // Impossible by design (the record must exist before the image
  // PUT accepts) — the bytes land in quarantine for forensics,
  // noted in the manifest either way.
  for (const image of [...imageByJoin.values()].sort((a, b) => a.key.localeCompare(b.key))) {
    const parts = parseExportKey(image.key);
    if (parts === null) continue; // already noted at listing time
    if (recordJoins.has(joinKey(parts.deviceId, parts.runId))) continue;
    const imageRel = `images/${parts.deviceId}/${parts.runId}.jpg`;
    try {
      const { bytes, metadata } = await fetchObject(endpoint, token, image.key);
      const hashOk = metadata.stripped === 'true' || (await verifyStoredBytes(bytes, metadata));
      let reason: string;
      if (metadata.stripped === 'true') {
        reason = 'no record object; stripped bytes cannot be re-verified';
      } else if (hashOk) {
        reason = 'no record object';
      } else {
        reason = 'no record object; bytes do not hash to customMetadata sha256';
      }
      writeBytes(root, `quarantine/${imageRel}`, bytes);
      orphans.push({ key: image.key, uploaded: metadata.uploaded, note: reason });
    } catch (error) {
      orphans.push({
        key: image.key,
        uploaded: image.uploaded,
        note: `no record object; fetch failed: ${error instanceof Error ? error.message : error}`,
      });
    }
  }

  const manifest = buildManifest(new Date().toISOString(), endpoint, entries, orphans);
  writeBytes(root, 'manifest.json', new TextEncoder().encode(JSON.stringify(manifest, null, 2)));

  console.log(`corpus at ${outDir}: ${entries.length} runs`);
  console.log(`  complete: ${complete}  records-only: ${recordsOnly}  quarantined: ${quarantined}`);
  if (orphans.length > 0) {
    console.log(`  orphaned images: ${orphans.length}`);
  }
  if (quarantined > 0 || orphans.length > 0) {
    console.error('verification failures — see manifest notes and quarantine/');
    exit(1);
  }
}

if (isMainModule(import.meta.url)) {
  try {
    await run(argv.slice(2));
  } catch (error) {
    fail(error);
  }
}
