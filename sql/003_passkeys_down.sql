-- Rollback for passkeys migration

DROP INDEX IF EXISTS passkeys_credential_idx;
DROP INDEX IF EXISTS passkeys_owner_idx;
DROP TABLE IF EXISTS passkeys;