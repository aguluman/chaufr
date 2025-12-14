(* Generated migration module: 5_add_driver_user_id *)

(* WARNING: This file is generated. Do not edit by hand. *)

open Database

module Generated_5_add_driver_user_id = struct
  let up_sql =
    {|-- Add user_id FK to drivers and useful indexes

-- Add nullable user_id column to link driver to a user account
ALTER TABLE drivers ADD COLUMN IF NOT EXISTS user_id uuid;

-- Add foreign key constraint (set to NULL if user deleted)
DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_constraint WHERE conname = 'drivers_user_id_fk'
  ) THEN
    ALTER TABLE drivers ADD CONSTRAINT drivers_user_id_fk
      FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE SET NULL;
  END IF;
END$$;

-- Ensure user_id is unique across drivers
ALTER TABLE drivers
  ADD CONSTRAINT drivers_user_id_unique UNIQUE (user_id);

-- Indexes for queries: location and user lookup
CREATE INDEX IF NOT EXISTS drivers_location_idx ON drivers(location);
CREATE INDEX IF NOT EXISTS drivers_user_idx ON drivers(user_id);

-- Ensure there is an index on users.email for fast login lookups
CREATE INDEX IF NOT EXISTS users_email_idx ON users(email);|}

  let down_sql =
    {|-- Rollback for 005_add_driver_user_id_up.sql

-- Drop indexes
DROP INDEX IF EXISTS drivers_location_idx;
DROP INDEX IF EXISTS users_email_idx;

-- Drop foreign key constraint if exists
ALTER TABLE drivers DROP CONSTRAINT IF EXISTS drivers_user_id_fk;

-- Drop column
ALTER TABLE drivers DROP COLUMN IF EXISTS user_id;

ALTER TABLE drivers DROP CONSTRAINT IF EXISTS drivers_user_id_unique;
DROP INDEX IF EXISTS drivers_user_idx;

-- Rides: Drop 'vehicle_notes'
ALTER TABLE rides DROP COLUMN IF EXISTS vehicle_notes;

-- Drivers: Drop 'verified'
ALTER TABLE drivers DROP COLUMN IF EXISTS verified;

-- Users: Recreate 'name' from 'first_name' and 'last_name', drop new columns
ALTER TABLE users ADD COLUMN IF NOT EXISTS name varchar(100);
UPDATE users SET name = trim(first_name || ' ' || last_name) WHERE first_name <> '' OR last_name <> '';
ALTER TABLE users DROP COLUMN IF EXISTS first_name;
ALTER TABLE users DROP COLUMN IF EXISTS last_name;
ALTER TABLE users DROP COLUMN IF EXISTS vehicle_description;|}

  let migration_5_add_driver_user_id =
    Migrations.create_migration ~id:"5_add_driver_user_id"
      ~name:"add_driver_user_id" ~up_sql ~down_sql

  let get_initial_migrations () = [ migration_5_add_driver_user_id ]
end
