/// Worker bindings and configuration (docs/WORKER_DESIGN.md).
export interface Env {
  /** D1: device registry, quota counters, budget-fuse meta. */
  DB: D1Database;
  /** R2: run records + image artifacts, keyed by server-derived paths. */
  BUCKET: R2Bucket;
  /** App bearer token (secret). Coarse gate for every /v1 endpoint. */
  APP_TOKEN: string;
  /** Operator bearer token (secret), for /v1/stats. */
  OPERATOR_TOKEN: string;
  /** Kill switch: 'true' or '1' disables everything but /v1/health. */
  DISABLED?: string;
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
/** PUT image body cap (docs/WORKER_DESIGN.md: artifacts are ≤ 512 KB). */
export const MAX_IMAGE_BYTES = 512 * 1024;
/** POST /v1/register body cap. */
export const MAX_REGISTER_BYTES = 8 * 1024;
/** Default budget fuse. */
export const DEFAULT_MAX_TOTAL_BYTES = 8 * 1024 * 1024 * 1024;
