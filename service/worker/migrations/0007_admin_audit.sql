-- Admin credential attribution (#119, SEC-119-01). Admin
-- management is operator-only; these columns record who minted or
-- revoked each credential. Existing rows predate the columns and
-- stay NULL (unknown/legacy) rather than being attributed to the
-- wrong actor.

ALTER TABLE admins ADD COLUMN created_by TEXT;  -- 'operator' | 'admin:<id>'
ALTER TABLE admins ADD COLUMN revoked_by TEXT;  -- 'operator' | 'admin:<id>'