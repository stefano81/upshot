/// #108 — M4's export half: the shared, pure logic of a verified
/// corpus export. Key shapes, the (deviceId, runId) join, the
/// verification verdicts, and the manifest. Pure by construction —
/// WebCrypto only, no R2, no node — so the workerd tests exercise
/// exactly the code the operator's Node script runs.
///
/// The verification contract (docs/DATA_SERVICE.md, issue #108):
/// records are stored verbatim, so their bytes must hash to the
/// customMetadata sha256; images were hash-verified at ingress
/// against the record's photo.artifactHash, and EXIF-stripped
/// images were then rewritten server-side — for those, stored ≠
/// artifactHash is EXPECTED (the only legitimate mismatch), and
/// what remains verifiable is the join: the image object's
/// customMetadata sha256 is the received-bytes hash the record
/// describes.

import { sha256Hex } from './auth';

// ---- Key shapes ----------------------------------------------------------
//
// The upload path derives keys server-side ("only the server
// derives the full path"); the export's object endpoints receive
// client-supplied keys, so shape validation carries that posture
// instead: exactly the two forms the service can write, nothing else.
// `corpus/` is the approved-image prefix (#122); the legacy `imgs/`
// prefix is deliberately not exportable.

const RUNS_KEY =
  /^runs\/([0-9a-f]{32})\/([0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12})\.json$/;
const CORPUS_KEY =
  /^corpus\/([0-9a-f]{32})\/([0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12})\.jpg$/;

export type Store = 'runs' | 'corpus';

export interface KeyParts {
  store: Store;
  deviceId: string;
  runId: string;
}

/** Parses an object key into its parts, or null when the key is not
 *  exactly a shape the app could have written. */
export function parseExportKey(key: string): KeyParts | null {
  const runs = RUNS_KEY.exec(key);
  if (runs !== null) return { store: 'runs', deviceId: runs[1], runId: runs[2] };
  const corpus = CORPUS_KEY.exec(key);
  if (corpus !== null) return { store: 'corpus', deviceId: corpus[1], runId: corpus[2] };
  return null;
}

/** The join key: `(deviceId, runId)` — an image belongs to the
 *  record with the same pair. */
export function joinKey(deviceId: string, runId: string): string {
  return `${deviceId}/${runId}`;
}

// ---- The listing and the object metadata ---------------------------------

/** One object as the list endpoint returns it. R2's listing does
 *  NOT carry customMetadata (only head/get do) — the listing is
 *  the index; the hashes come from the head/object responses
 *  ([ObjectMetadata]). */
export interface ListedObject {
  key: string;
  size: number;
  uploaded: string;
}

/** An object's metadata as the head and object endpoints return
 *  it: size, uploaded, and the upload-time customMetadata (the
 *  sha256, and `stripped` for sanitized images). */
export interface ObjectMetadata {
  size: number;
  uploaded: string;
  sha256?: string;
  stripped?: string;
}

// ---- Verification verdicts ----------------------------------------------

/** Records (and non-stripped images) are stored verbatim: the bytes
 *  must hash to the customMetadata sha256. */
export async function verifyStoredBytes(
  bytes: Uint8Array,
  metadata: ObjectMetadata,
): Promise<boolean> {
  if (metadata.sha256 === undefined) return false;
  return (await sha256Hex(bytes)) === metadata.sha256;
}

/** The minimal shape a parsed record must have to join its image:
 *  the runId its key names, the deviceId when the record carries
 *  one (ingress derives the key from the authenticated device, so
 *  a disagreement means the object is not what it claims), and a
 *  string photo.artifactHash when present. Untrusted data: this is
 *  a shallow structural check, not schema validation — ingress
 *  already ran zod; here we need exactly what the join reads. */
export interface ParsedRecord {
  runId: string;
  artifactHash?: string;
}

export function parseRecordForJoin(
  value: unknown,
  parts: KeyParts,
): { ok: true; record: ParsedRecord } | { ok: false; reason: string } {
  if (typeof value !== 'object' || value === null) {
    return { ok: false, reason: 'record is not a JSON object' };
  }
  const record = value as { runId?: unknown; deviceId?: unknown; photo?: unknown };
  if (record.runId !== parts.runId) {
    return { ok: false, reason: 'record runId does not match its object key' };
  }
  if (record.deviceId !== undefined && record.deviceId !== parts.deviceId) {
    return { ok: false, reason: 'record deviceId does not match its object key' };
  }
  let artifactHash: string | undefined;
  if (record.photo !== undefined) {
    const photo = record.photo as { artifactHash?: unknown };
    if (photo.artifactHash !== undefined) {
      if (typeof photo.artifactHash !== 'string') {
        return { ok: false, reason: 'record photo.artifactHash is not a string' };
      }
      artifactHash = photo.artifactHash;
    }
  }
  return { ok: true, record: { runId: record.runId, artifactHash } };
}

/** The image-vs-record join: the image object's customMetadata
 *  sha256 is the received-bytes hash ingress verified against the
 *  record's photo.artifactHash — they must agree. This is the only
 *  byte-level check available for EXIF-stripped images (the stored
 *  bytes were rewritten server-side after ingress verification). */
export function verifyImageJoin(metadata: ObjectMetadata, record: ParsedRecord): boolean {
  if (metadata.sha256 === undefined) return false;
  if (record.artifactHash === undefined) return false;
  return metadata.sha256 === record.artifactHash;
}

// ---- The manifest ---------------------------------------------------------

export type RunStatus = 'complete' | 'records-only' | 'quarantined';

/** What the script established about one run before the manifest
 *  entry is derived. The verdicts above produce these booleans; the
 *  status rules live here, pure and tested. */
export interface RunFacts {
  /** Record bytes hashed to customMetadata AND the record joined
   *  its key (runId/deviceId agreement). */
  recordVerified: boolean;
  /** An image object exists for this run's join key. */
  imagePresent: boolean;
  /** Non-stripped images: the stored bytes hashed to customMetadata.
   *  Stripped images pass vacuously — the bytes cannot be re-hashed
   *  against anything; the join below is their verification. */
  imageBytesVerified: boolean;
  /** The join: customMetadata sha256 === record artifactHash. */
  joinVerified: boolean;
}

export function runStatus(facts: RunFacts): RunStatus {
  if (!facts.recordVerified) return 'quarantined';
  if (!facts.imagePresent) return 'records-only';
  if (!facts.imageBytesVerified || !facts.joinVerified) return 'quarantined';
  return 'complete';
}

export interface ManifestEntry {
  deviceId: string;
  runId: string;
  status: RunStatus;
  /** Corpus-relative record path. */
  record: string;
  /** The verified customMetadata hash (the received-bytes hash). */
  recordSha256: string;
  recordUploaded: string;
  /** Corpus-relative image path, null when the image is absent. */
  image: string | null;
  /** The received-bytes hash from customMetadata, when the image
   *  object exists. */
  imageSha256: string | null;
  /** Hash of the stored bytes as exported — differs from
   *  [imageSha256] exactly when the object is EXIF-stripped. */
  imageStoredSha256: string | null;
  imageStripped: boolean;
  imageUploaded: string | null;
  note?: string;
}

export interface OrphanedImage {
  key: string;
  uploaded: string;
  note: string;
}

export interface Manifest {
  exportedAt: string;
  /** The service the corpus came from — provenance for later
   *  reproducibility (#75 builds on this). */
  endpoint: string;
  runs: ManifestEntry[];
  /** Images with no record object. Impossible by design (the
   *  record must exist before the image PUT accepts); one appearing
   *  means bucket drift, and the export says so rather than
   *  silently dropping bytes. */
  orphanedImages: OrphanedImage[];
}

/** Assembles the manifest: entries sorted by (deviceId, runId) so
 *  repeated exports of the same corpus diff cleanly, orphans sorted
 *  by key. */
export function buildManifest(
  exportedAt: string,
  endpoint: string,
  entries: ManifestEntry[],
  orphanedImages: OrphanedImage[],
): Manifest {
  const runs = [...entries].sort((a, b) =>
    a.deviceId === b.deviceId
      ? a.runId.localeCompare(b.runId)
      : a.deviceId.localeCompare(b.deviceId),
  );
  return {
    exportedAt,
    endpoint,
    runs,
    orphanedImages: [...orphanedImages].sort((a, b) => a.key.localeCompare(b.key)),
  };
}

// ---- Lifecycle / export cadence ------------------------------------------

/** R2 lifecycle maxAge for corpus/ (lifecycle.json): 90 days, seconds. */
export const CORPUS_MAX_AGE_SECONDS = 90 * 24 * 3600;

/** When an object uploaded at `uploaded` (ISO 8601) ages out of
 *  corpus/. The lifecycle rule is age-based, so the upload time is
 *  the whole clock. */
export function corpusExpiry(
  uploaded: string,
  maxAgeSeconds: number = CORPUS_MAX_AGE_SECONDS,
): Date {
  return new Date(new Date(uploaded).getTime() + maxAgeSeconds * 1000);
}

/** How many objects expire — records-only in any later export — if
 *  no export runs by `by`. Invalid timestamps are skipped: R2 always
 *  writes ISO, and a bad one must not silently count as expired. */
export function expiringBy(
  objects: readonly Pick<ListedObject, 'uploaded'>[],
  by: Date,
  maxAgeSeconds: number = CORPUS_MAX_AGE_SECONDS,
): number {
  const deadline = by.getTime();
  return objects.filter((object) => {
    const expiry = corpusExpiry(object.uploaded, maxAgeSeconds).getTime();
    return !Number.isNaN(expiry) && expiry <= deadline;
  }).length;
}

// ---- Offline re-verification ---------------------------------------------

/** What re-checking one manifest entry against the local corpus
 *  established. The verdicts are the export's own, re-run on the
 *  local bytes — no service, no credential. */
export interface LocalRunVerification {
  /** The record file named by the manifest exists locally. */
  recordPresent: boolean;
  /** Its bytes hash to the manifest's recordSha256. */
  recordHashOk: boolean;
  /** It parses and joins its (deviceId, runId) key. */
  recordJoinOk: boolean;
  /** The manifest records an image for this run. */
  imageExpected: boolean;
  /** The image file named by the manifest exists locally. */
  imagePresent: boolean;
  /** Its bytes hash to the manifest's imageStoredSha256 — the local
   *  integrity anchor, and the only one a stripped image has. */
  imageHashOk: boolean;
  /** Non-stripped images: the stored bytes hash to imageSha256.
   *  Stripped images pass vacuously — the join below is their
   *  verification, exactly as at export. */
  imageBytesVerified: boolean;
  /** The image's customMetadata hash is the record's artifactHash. */
  joinVerified: boolean;
  /** The status the local bytes actually earn. */
  status: RunStatus;
  /** Whether that status is the one the manifest recorded. */
  statusMatches: boolean;
}

/** Re-runs the export's verdicts on local bytes: the record's hash
 *  and join, the image's stored-bytes hash, the image/record join,
 *  and the resulting status. `recordBytes`/`imageBytes` are null
 *  when the file the manifest names is absent. */
export async function verifyLocalRun(
  entry: ManifestEntry,
  recordBytes: Uint8Array | null,
  imageBytes: Uint8Array | null,
): Promise<LocalRunVerification> {
  const recordPresent = recordBytes !== null;
  let recordHashOk = false;
  let recordJoinOk = false;
  let parsed: ParsedRecord | null = null;
  if (recordBytes !== null) {
    recordHashOk = (await sha256Hex(recordBytes)) === entry.recordSha256;
    let value: unknown;
    try {
      value = JSON.parse(new TextDecoder().decode(recordBytes));
    } catch {
      value = null;
    }
    const shape = parseRecordForJoin(value, {
      store: 'runs',
      deviceId: entry.deviceId,
      runId: entry.runId,
    });
    recordJoinOk = shape.ok;
    parsed = shape.ok ? shape.record : null;
  }

  const imageExpected = entry.image !== null;
  const imagePresent = imageBytes !== null;
  let imageHashOk = true;
  let imageBytesVerified = true;
  let joinVerified = true;
  if (imageExpected) {
    if (imageBytes === null) {
      imageHashOk = false;
      imageBytesVerified = false;
      joinVerified = false;
    } else {
      const storedHash = await sha256Hex(imageBytes);
      imageHashOk = entry.imageStoredSha256 !== null && storedHash === entry.imageStoredSha256;
      imageBytesVerified = entry.imageStripped || storedHash === entry.imageSha256;
      joinVerified =
        parsed !== null &&
        entry.imageSha256 !== null &&
        verifyImageJoin({ size: 0, uploaded: '', sha256: entry.imageSha256 }, parsed);
    }
  }

  const status = runStatus({
    recordVerified: recordPresent && recordHashOk && recordJoinOk,
    imagePresent: imageExpected,
    imageBytesVerified,
    joinVerified,
  });

  return {
    recordPresent,
    recordHashOk,
    recordJoinOk,
    imageExpected,
    imagePresent,
    imageHashOk,
    imageBytesVerified,
    joinVerified,
    status,
    statusMatches: status === entry.status,
  };
}
