-- Migration: 002_passwords_up.sql
-- Adds a passwords table to store hashed passwords for users and drivers

-- Note: this design keeps passwords separate from the users/drivers tables
-- to allow for multiple credential types (passkeys + password) and easier
-- audit / rotation. Passwords are hashed (argon2) in the app layer.

CREATE TABLE IF NOT EXISTS passwords (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  owner_id uuid NOT NULL, -- references either users.id or drivers.id
  owner_type varchar(20) NOT NULL, -- 'user' or 'driver'
  password_hash text NOT NULL,
  salt text, -- optional if using salted hashes managed by the hash function
  last_used timestamptz,
  created_at timestamptz DEFAULT now(),
  updated_at timestamptz DEFAULT now(),
  deleted_at timestamptz
);

-- Indexes to speed lookups by owner
CREATE INDEX IF NOT EXISTS passwords_owner_idx ON passwords(owner_id, owner_type);

-- Trigger to auto-update updated_at
CREATE TRIGGER passwords_set_updated_at
BEFORE UPDATE ON passwords
FOR EACH ROW
EXECUTE FUNCTION set_updated_at();

-- Optional foreign key constraints are not added because owner can be users or drivers.
-- You can implement constraint logic via triggers or enforce in the application layer.
