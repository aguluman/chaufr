(* Generated migration module: 2_passwords *)

(* WARNING: This file is generated. Do not edit by hand. *)

open Database

module Generated_2_passwords = struct
  let up_sql =
    {|-- Migration: 002_passwords_up.sql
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
-- You can implement constraint logic via triggers or enforce in the application layer.|}

  let down_sql =
    {|-- Migration: 002_passwords_down.sql
-- Drops the passwords table

DROP TABLE IF EXISTS passwords CASCADE;|}

  let migration_2_passwords =
    Migrations.create_migration ~id:"2_passwords" ~name:"passwords" ~up_sql
      ~down_sql

  let get_initial_migrations () = [ migration_2_passwords ]
end
