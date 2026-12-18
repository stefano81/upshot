-- Enrollment procedure (#36, docs/DATA_SERVICE.md "Enrollment
-- procedure"). Two doors, one table: register with an enrollment
-- code (synchronous, born approved) or without (asynchronous, born
-- pending — an operator flips it). Only approved enrollments create
-- devices rows; pending junk never touches the registry, quotas, or
-- stats. Codes are stored hashed; no raw IPs (the per-IP attempt
-- counter keys on a day-salted hash of CF-Connecting-IP).

CREATE TABLE enrollments (
  public_key  TEXT PRIMARY KEY,   -- base64 SPKI — the identity itself
  device_id   TEXT NOT NULL,      -- hex(sha256(pubkey))[0:32], derived
  status      TEXT NOT NULL,      -- 'pending' | 'approved' | 'rejected' | 'expired'
  platform    TEXT,               -- carried into devices at approval
  app_version TEXT,
  created_at  INTEGER NOT NULL,   -- unix seconds
  expires_at  INTEGER NOT NULL,   -- pending rows lazily expire (~14 days)
  decided_at  INTEGER,            -- set when approved/rejected/expired
  code_hash   TEXT                -- hex(sha256(code)) on the code path
);

CREATE INDEX idx_enrollments_device ON enrollments(device_id);

CREATE TABLE enrollment_codes (
  code_hash   TEXT PRIMARY KEY,   -- hex(sha256(code)) — codes are never stored raw
  created_at  INTEGER NOT NULL,   -- unix seconds
  expires_at  INTEGER NOT NULL,   -- operator-chosen TTL (default ~14 days)
  used_by     TEXT,               -- deviceId, for audit
  used_at     INTEGER,
  revoked     INTEGER NOT NULL DEFAULT 0,
  created_by  TEXT NOT NULL       -- 'operator' | 'admin:<id>'
);

CREATE TABLE admins (
  admin_id    TEXT PRIMARY KEY,
  kind        TEXT NOT NULL,      -- 'token' | 'device'
  token_hash  TEXT,               -- hex(sha256(token)) — token admins
  device_id   TEXT,               -- promoted-device admins
  created_at  INTEGER NOT NULL,   -- unix seconds
  revoked_at  INTEGER
);

CREATE TABLE rate_counters (      -- per-IP register attempts, global daily approvals
  bucket TEXT NOT NULL,           -- 'ip:<day-salted hash>' | 'approvals'
  day    TEXT NOT NULL,           -- 'YYYY-MM-DD' UTC
  count  INTEGER NOT NULL DEFAULT 0,
  PRIMARY KEY (bucket, day)
);
