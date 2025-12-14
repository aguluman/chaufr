(* Generated migration module: 7_driver_indexes *)

(* WARNING: This file is generated. Do not edit by hand. *)

open Database

module Generated_7_driver_indexes = struct
  let up_sql =
    {|-- Add indexes to speed up availability and location lookups

-- Index on is_available for quick lookups of available drivers
CREATE INDEX IF NOT EXISTS drivers_is_available_idx ON drivers(is_available);

-- Composite index on (location, is_available) for queries that search available drivers by location
CREATE INDEX IF NOT EXISTS drivers_location_available_idx ON drivers(location, is_available);|}

  let down_sql =
    {|-- Rollback for 007_driver_indexes_up.sql

DROP INDEX IF EXISTS drivers_location_available_idx;
DROP INDEX IF EXISTS drivers_is_available_idx;|}

  let migration_7_driver_indexes =
    Migrations.create_migration ~id:"7_driver_indexes" ~name:"driver_indexes"
      ~up_sql ~down_sql

  let get_initial_migrations () = [ migration_7_driver_indexes ]
end
