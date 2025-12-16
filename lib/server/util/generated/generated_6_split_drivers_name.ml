(* Generated migration module: 6_split_drivers_name *)

(* WARNING: This file is generated. Do not edit by hand. *)

open Database

module Generated_6_split_drivers_name = struct
  let up_sql =
    {|-- Split drivers.name into first_name and last_name
-- Split drivers.name into first_name and last_name

-- Use a single DO block so the migration runner sends one prepared statement
-- (avoids "cannot insert multiple commands into a prepared statement").
DO $do$
BEGIN
    -- Add new columns in a single ALTER TABLE statement
    ALTER TABLE drivers
        ADD COLUMN IF NOT EXISTS first_name varchar(50) NOT NULL DEFAULT '',
        ADD COLUMN IF NOT EXISTS last_name varchar(50) NOT NULL DEFAULT '';

    -- If the `name` column exists and contains non-empty values, copy them.
    IF EXISTS (
        SELECT 1
        FROM information_schema.columns
        WHERE table_name = 'drivers' AND column_name = 'name'
    ) THEN
        IF EXISTS (SELECT 1 FROM drivers WHERE name IS NOT NULL AND name <> '') THEN
            UPDATE drivers
            SET first_name = split_part(name, ' ', 1),
                    last_name = split_part(name, ' ', 2)
            WHERE name IS NOT NULL AND name <> '';
        END IF;

        -- After copying (or if the column was empty), drop the old `name` column.
        ALTER TABLE drivers DROP COLUMN IF EXISTS name;
    END IF;
END
$do$;|}

  let down_sql =
    {|-- Rollback for 006_split_drivers_name_up.sql

-- Recreate `name` column and populate from first_name + last_name
ALTER TABLE drivers ADD COLUMN IF NOT EXISTS name varchar(100);

UPDATE drivers
SET name = trim(first_name || ' ' || last_name)
WHERE (first_name IS NOT NULL AND first_name <> '') OR (last_name IS NOT NULL AND last_name <> '');

-- Now drop first_name and last_name
ALTER TABLE drivers DROP COLUMN IF EXISTS first_name;
ALTER TABLE drivers DROP COLUMN IF EXISTS last_name;|}

  let migration_6_split_drivers_name =
    Migrations.create_migration ~id:"6_split_drivers_name"
      ~name:"split_drivers_name" ~up_sql ~down_sql

  let get_initial_migrations () = [ migration_6_split_drivers_name ]
end
