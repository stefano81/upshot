-- Initial schema (docs/WORKER_DESIGN.md, "D1 schema").

CREATE TABLE devices (
  device_id   TEXT PRIMARY KEY,   -- hex(sha256(pubkey))[0:32]
  public_key  TEXT NOT NULL,      -- base64 SPKI
  platform    TEXT,
  app_version TEXT,
  first_seen  INTEGER NOT NULL,   -- unix seconds
  last_seen   INTEGER NOT NULL,
  revoked     INTEGER NOT NULL DEFAULT 0,
  deleted_at  INTEGER
);

CREATE TABLE quota_counters (
  device_id TEXT NOT NULL,
  day       TEXT NOT NULL,        -- 'YYYY-MM-DD' UTC
  runs      INTEGER NOT NULL DEFAULT 0,
  bytes     INTEGER NOT NULL DEFAULT 0,
  PRIMARY KEY (device_id, day)
);

CREATE TABLE meta (               -- single-row budget fuse state
  key   TEXT PRIMARY KEY,
  value INTEGER NOT NULL
);
