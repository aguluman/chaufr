(* Generated migration module: 4_add_missing_columns *)

(* WARNING: This file is generated. Do not edit by hand. *)

open Database

module Generated_4_add_missing_columns = struct
  let up_sql =
    {|-- Write your UP migration SQL here

-- Add missing columns to align with OCaml models

-- Users: Split 'name' into 'first_name' and 'last_name', add 'vehicle_description'
ALTER TABLE users ADD COLUMN IF NOT EXISTS first_name varchar(50) NOT NULL DEFAULT '';
ALTER TABLE users ADD COLUMN IF NOT EXISTS last_name varchar(50) NOT NULL DEFAULT '';
ALTER TABLE users ADD COLUMN IF NOT EXISTS vehicle_description text;

-- Populate first_name and last_name from existing 'name' (split on space)
UPDATE users SET
  first_name = split_part(name, ' ', 1),
  last_name = split_part(name, ' ', 2)
WHERE name IS NOT NULL AND name <> '';

-- Drop old 'name' column
ALTER TABLE users DROP COLUMN IF EXISTS name;

-- Drivers: Add 'verified' column
ALTER TABLE drivers ADD COLUMN IF NOT EXISTS verified boolean NOT NULL DEFAULT false;

-- Rides: Add 'vehicle_notes' column
ALTER TABLE rides ADD COLUMN IF NOT EXISTS vehicle_notes text;|}

  let down_sql =
    {|-- Revert changes for migration rollback

-- Rides: Drop 'vehicle_notes'
ALTER TABLE rides DROP COLUMN vehicle_notes;

-- Drivers: Drop 'verified'
ALTER TABLE drivers DROP COLUMN verified;

-- Users: Recreate 'name' from 'first_name' and 'last_name', drop new columns
ALTER TABLE users ADD COLUMN name varchar(100);
UPDATE users SET name = trim(first_name || ' ' || last_name) WHERE first_name <> '' OR last_name <> '';
ALTER TABLE users DROP COLUMN first_name;
ALTER TABLE users DROP COLUMN last_name;
ALTER TABLE users DROP COLUMN vehicle_description;|}

  let migration_4_add_missing_columns =
    Migrations.create_migration ~id:"4_add_missing_columns"
      ~name:"add_missing_columns" ~up_sql ~down_sql

  let get_initial_migrations () = [ migration_4_add_missing_columns ]
end
