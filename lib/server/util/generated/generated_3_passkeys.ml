(* Generated migration module: 3_passkeys *)

(* WARNING: This file is generated. Do not edit by hand. *)

open Database

module Generated_3_passkeys = struct
  let up_sql =
    {|-- Adds passkeys table to store WebAuthn credentials per user/driver
CREATE TABLE IF NOT EXISTS passkeys (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  owner_id uuid NOT NULL,        -- references users.id or drivers.id
  owner_type varchar(20) NOT NULL, -- 'user' or 'driver'
  credential_id bytea NOT NULL,
  public_key bytea NOT NULL,
  sign_count bigint NOT NULL DEFAULT 0,
  transports text,               -- optional metadata (JSON/text)
  display_name text,
  created_at timestamptz DEFAULT now(),
  last_used timestamptz
);

CREATE UNIQUE INDEX IF NOT EXISTS passkeys_credential_idx ON passkeys(credential_id);
CREATE INDEX IF NOT EXISTS passkeys_owner_idx ON passkeys(owner_id, owner_type);|}

  let down_sql =
    {|-- Rollback for passkeys migration

DROP INDEX IF EXISTS passkeys_credential_idx;
DROP INDEX IF EXISTS passkeys_owner_idx;
DROP TABLE IF EXISTS passkeys;|}

  let migration_3_passkeys =
    Migrations.create_migration ~id:"3_passkeys" ~name:"passkeys" ~up_sql
      ~down_sql

  let get_initial_migrations () = [ migration_3_passkeys ]
end
