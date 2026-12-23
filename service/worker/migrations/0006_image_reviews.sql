-- Image review audit (#122): the operator decisions that move an
-- artifact from quarantine (or the legacy imgs/ prefix) into the
-- approved corpus/ prefix, or reject it. Append-only events; a
-- repeated decision is idempotent, while a later state change (for
-- example takedown followed by re-approval) appends its own row. No
-- image-derived personal data: the artifact hash is already in the
-- run record.

CREATE TABLE image_reviews (
  id              INTEGER PRIMARY KEY AUTOINCREMENT,
  device_id       TEXT NOT NULL,
  run_id          TEXT NOT NULL,
  artifact_sha256 TEXT NOT NULL,
  source          TEXT NOT NULL CHECK (source IN ('quarantine', 'legacy', 'corpus')),
  decision        TEXT NOT NULL CHECK (decision IN ('approved', 'rejected')),
  decided_at      INTEGER NOT NULL,  -- unix seconds
  decided_by      TEXT NOT NULL,     -- 'operator' (the only reviewer)
  reason          TEXT
);

CREATE INDEX image_reviews_artifact ON image_reviews(device_id, run_id, artifact_sha256, id);
CREATE INDEX image_reviews_decided_at ON image_reviews(decided_at);