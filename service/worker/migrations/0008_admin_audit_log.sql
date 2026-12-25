-- Admin/data-plane audit (#119, SEC-119-05). Append-only events
-- for export reads, review reads, and operator purge: who pulled
-- the corpus, which objects were read, and what was erased.
--
-- Deliberately distinct from image_reviews: user erasure removes
-- those rows, but the audit trail must survive it. The purge
-- tombstone is written before the wipe, so a purge is never
-- indistinguishable from a device-initiated erasure after the fact.

CREATE TABLE admin_audit (
  id         INTEGER PRIMARY KEY AUTOINCREMENT,
  actor      TEXT NOT NULL,   -- 'operator' | 'admin:<id>'
  action     TEXT NOT NULL,   -- 'export.list' | 'export.head' | 'export.object'
                              -- 'review.list' | 'review.object' | 'review.history'
                              -- 'device.purge'
  target     TEXT,            -- key, store, source, or deviceId
  detail     TEXT,            -- JSON metadata (counts, phase), no image data
  created_at INTEGER NOT NULL -- unix seconds
);

CREATE INDEX admin_audit_created_at ON admin_audit(created_at);
CREATE INDEX admin_audit_action ON admin_audit(action, created_at);