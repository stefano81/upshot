-- Seed the budget fuse (M2, docs/WORKER_DESIGN.md "Quotas & the
-- budget fuse"). The guarded fuse increment in quotas.ts relies on
-- the meta row existing: ON CONFLICT DO UPDATE ... WHERE is the only
-- guarded path, so the row is pinned at 0 here and can never be
-- absent in practice.

INSERT INTO meta (key, value) VALUES ('total_bytes', 0);
