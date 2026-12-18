/// Device registry lookups + the upsert both enrollment doors share (D1).

export interface DeviceRow {
  device_id: string;
  public_key: string;
  revoked: number;
  deleted_at: number | null;
}

export async function getDevice(db: D1Database, deviceId: string): Promise<DeviceRow | null> {
  const row = await db
    .prepare('SELECT device_id, public_key, revoked, deleted_at FROM devices WHERE device_id = ?')
    .bind(deviceId)
    .first<DeviceRow>();
  return row ?? null;
}

export interface DeviceRegistration {
  deviceId: string;
  /** base64 SPKI */
  publicKey: string;
  platform: string | null;
  appVersion: string | null;
}

/**
 * Idempotent upsert — the one write path that creates or refreshes
 * a devices row. Called only for live or brand-new identities: dead
 * ones (revoked/deleted) are refused by every caller first, so the
 * `deleted_at = NULL` reset never revives anyone (sticky deletion).
 */
export async function upsertDevice(
  db: D1Database,
  reg: DeviceRegistration,
  now: number,
): Promise<void> {
  await db
    .prepare(
      `INSERT INTO devices (device_id, public_key, platform, app_version, first_seen, last_seen)
       VALUES (?, ?, ?, ?, ?, ?)
       ON CONFLICT (device_id) DO UPDATE SET
         public_key  = excluded.public_key,
         platform    = excluded.platform,
         app_version = excluded.app_version,
         last_seen   = excluded.last_seen,
         deleted_at  = NULL`,
    )
    .bind(reg.deviceId, reg.publicKey, reg.platform, reg.appVersion, now, now)
    .run();
}
