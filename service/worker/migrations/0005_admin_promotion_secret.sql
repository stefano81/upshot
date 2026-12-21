-- The promotion secret (2026-12-21): promoted-device admins become
-- two-factor — the Ed25519 signature (the device) plus a secret
-- minted at promotion (the operator's grant). hex(sha256(secret)),
-- the same at-rest shape as token_hash. Rows promoted before this
-- column carry NULL and stay signature-only until the operator
-- re-promotes (POST /v1/admin/admins upgrades a secretless live row
-- and answers 200 with the mint); a row that already holds a secret
-- answers 409 — rotation is revoke-admin + re-promote.

ALTER TABLE admins ADD COLUMN secret_hash TEXT;
