/// Worker bindings and configuration (docs/DATA_SERVICE.md).
export interface Env {
  /** D1: device registry, quota counters, budget-fuse meta. */
  DB: D1Database;
  /** R2: run records + image artifacts, keyed by server-derived paths. */
  BUCKET: R2Bucket;
  /** App bearer token (secret). Coarse gate for every /v1 endpoint. */
  APP_TOKEN: string;
  /** The previous APP_TOKEN generation (secret), accepted while a
   * rotation window is open (#54): app versions baked with it keep
   * passing until the fleet updates. The next rotation replaces
   * this value, so at most two generations are ever valid. */
  APP_TOKEN_PREVIOUS?: string;
  /** Operator bearer token (secret), for the admin/data-plane surface.
   *  Must be at least 32 characters and distinct from both app-token
   *  generations (#119): the app token is extractable, so reusing it
   *  here would hand every app user the operator role. */
  OPERATOR_TOKEN: string;
  /** Where a waiting contributor reaches this service's operator —
   * served by GET /v1/operator (public, static, no PII) so the
   * codeless door's pending state can point a random installer at
   * a human. A plain [vars] value, not a secret: it is public
   * information by construction, and per-endpoint so self-hosters
   * name their own channel. Null (unset) means the endpoint
   * answers `contactUrl: null` and the app hides the section. */
  OPERATOR_CONTACT_URL?: string;
  /** Kill switch: 'true' or '1' disables everything but /v1/health. */
  DISABLED?: string;
  /** Image-only kill switch (#123): 'true' or '1' rejects image
   *  PUTs with 503 while records, review, export, deletion, and
   *  health stay available. The incident-response brake for a
   *  malicious upload flood — narrower than DISABLED. */
  IMAGE_UPLOADS_DISABLED?: string;
  /**
   * Budget fuse (M2 enforcement point): cumulative stored image
   * bytes at which image PUTs return 503. Default 8 GiB, under the
   * 10 GiB R2 free tier.
   */
  MAX_TOTAL_BYTES?: string;
}

export const SERVICE_VERSION = '0.1.0';

/** Per-device daily run limit (UTC days, matching Workers' reset). */
export const RUNS_PER_DAY = 100;
/** Per-device daily upload limit, bytes. */
export const BYTES_PER_DAY = 50 * 1024 * 1024;
/** POST /v1/runs body cap (the record is KBs; 64 KiB is generous). */
export const MAX_RUN_BYTES = 64 * 1024;
/** PUT image body cap (docs/DATA_SERVICE.md: artifacts are ≤ 512 KB). */
export const MAX_IMAGE_BYTES = 512 * 1024;
/** POST /v1/register body cap. */
export const MAX_REGISTER_BYTES = 8 * 1024;
/** Admin endpoint body cap (requests are small JSON or empty). */
export const MAX_ADMIN_BYTES = 8 * 1024;
/** Default budget fuse. */
export const DEFAULT_MAX_TOTAL_BYTES = 8 * 1024 * 1024 * 1024;
/** Per-IP daily register attempts — bounds code brute-force and
 * codeless pending-request flooding alike (enrollment procedure).
 * 50 since 2026-12-19 (security review W2; was 20): a shared-IP
 * enrollment event at the design's own club scale (~50 archers)
 * locked out past the old cap, and the brute-force bound is the
 * code's ~50 bits of entropy, not this number — the cap is about
 * flooding, and valid-code redemptions are refunded anyway. */
export const ENROLLMENT_ATTEMPTS_PER_IP = 50;
/** Global successful enrollments (approvals, both doors) per UTC day. */
export const APPROVALS_PER_DAY = 100;
/** Global pending-request ceiling (#119 SEC-119-10): distributed
 *  IPs can each create pending rows, and only the operator's view
 *  consumes them. Past this, the request door answers 429 until
 *  the operator decides or purges. */
export const MAX_PENDING_ENROLLMENTS = 500;
/** Decided (rejected/expired) enrollment rows are kept this long
 *  for the operator's context, then purged (#119 SEC-119-10). */
export const DECIDED_ENROLLMENT_RETENTION_SECONDS = 30 * 24 * 3600;
/** Rate-counter rows older than this are purged (#119 SEC-119-10). */
export const RATE_COUNTER_RETENTION_DAYS = 7;
/** Default TTL for enrollment codes and pending enrollments (~14 days). */
export const ENROLLMENT_TTL_SECONDS = 14 * 24 * 3600;
/** Enrollment codes per generate call (10 chars ≈ 50 bits each). */
export const MAX_CODES_PER_CALL = 100;
/** Longest allowed enrollment-code TTL (90 days). */
export const MAX_CODE_TTL_SECONDS = 90 * 24 * 3600;
