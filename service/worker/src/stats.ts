/// GET /v1/stats — the operator's budget-fuse readout (docs/
/// DATA_SERVICE.md "Endpoints", "Quotas & the budget fuse"). D1
/// reads only: the device registry size, today's accepted upload
/// counters, and the fuse's lifetime-style charged bytes against its cap.
/// The docs described this endpoint before it existed (#119
/// SEC-119-27); #120's `status` command is its first consumer.
///
/// `chargedBytes` is the fuse counter, not bucket occupancy: it
/// grows by every accepted byte and is not decremented on delete or
/// lifecycle expiry (#119 SEC-119-16). `recompute-fuse` rebases it.

import type { Env } from './env';
import { SERVICE_VERSION } from './env';
import { jsonResponse } from './http';
import { maxTotalBytes, totalBytes, utcDay } from './quotas';

export async function handleStats(env: Env): Promise<Response> {
  const day = utcDay();
  const devices = await env.DB.prepare(`SELECT COUNT(*) AS count FROM devices`).first<{
    count: number;
  }>();
  const today = await env.DB.prepare(
    `SELECT COALESCE(SUM(runs), 0) AS runs, COALESCE(SUM(bytes), 0) AS bytes
     FROM quota_counters WHERE day = ?`,
  )
    .bind(day)
    .first<{ runs: number; bytes: number }>();
  const chargedBytes = await totalBytes(env);
  const maxBytes = maxTotalBytes(env.MAX_TOTAL_BYTES);

  return jsonResponse({
    version: SERVICE_VERSION,
    devices: devices?.count ?? 0,
    today: { day, runs: today?.runs ?? 0, bytes: today?.bytes ?? 0 },
    fuse: {
      chargedBytes,
      maxBytes,
      remainingBytes: Math.max(0, maxBytes - chargedBytes),
    },
    switches: {
      disabled: env.DISABLED === 'true' || env.DISABLED === '1',
      imageUploadsDisabled:
        env.IMAGE_UPLOADS_DISABLED === 'true' || env.IMAGE_UPLOADS_DISABLED === '1',
    },
  });
}
