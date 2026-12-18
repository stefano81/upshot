-- Device-revocation audit trail (#41, M3): who flipped the kill
-- switch and when. `revoked` itself predates this (0001) but had
-- no setter and no record.

ALTER TABLE devices ADD COLUMN revoked_at INTEGER;
ALTER TABLE devices ADD COLUMN revoked_by TEXT;
