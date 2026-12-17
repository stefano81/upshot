/// Device registry lookups (D1).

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
