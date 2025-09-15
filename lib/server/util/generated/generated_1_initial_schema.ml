(* Generated migration module: 1_initial_schema *)

(* WARNING: This file is generated. Do not edit by hand. *)

open Database

module Generated_1_initial_schema = struct
  let up_sql =
    {|-- Use pgcrypto for gen_random_uuid() (preferred) or uuid-ossp for uuid_generate_v4()
CREATE EXTENSION IF NOT EXISTS "pgcrypto";

-- Function and trigger to auto-update updated_at
CREATE OR REPLACE FUNCTION set_updated_at()
RETURNS TRIGGER AS $$
BEGIN
  NEW.updated_at = now();
  RETURN NEW;
END;
$$ LANGUAGE plpgsql;

-- Users table
DROP TABLE IF EXISTS users CASCADE;
CREATE TABLE users (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    name varchar(100) NOT NULL,
    email varchar(100) UNIQUE NOT NULL,
    phone varchar(20),
    created_at timestamptz DEFAULT now(),
    updated_at timestamptz DEFAULT now(),
    deleted_at timestamptz
);

CREATE TRIGGER users_set_updated_at
BEFORE UPDATE ON users
FOR EACH ROW
EXECUTE FUNCTION set_updated_at();

-- Drivers table  
DROP TABLE IF EXISTS drivers CASCADE;
CREATE TABLE drivers (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    name varchar(100) NOT NULL,
    license_number varchar(50) UNIQUE NOT NULL,
    experience_years int, -- nullable to match OCaml int option
    location varchar(100),
    is_available boolean DEFAULT true,
    created_at timestamptz DEFAULT now(),
    updated_at timestamptz DEFAULT now(),
    deleted_at timestamptz
);

CREATE TRIGGER drivers_set_updated_at
BEFORE UPDATE ON drivers
FOR EACH ROW
EXECUTE FUNCTION set_updated_at();

-- Ride requests table
DROP TABLE IF EXISTS rides CASCADE;
CREATE TABLE rides (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id uuid REFERENCES users(id),
    driver_id uuid REFERENCES drivers(id),
    pickup_location varchar(200) NOT NULL,
    dropoff_location varchar(200) NOT NULL,
    requested_time timestamptz NOT NULL,
    status varchar(20) DEFAULT 'Not_Started',
    reason text,
    created_at timestamptz DEFAULT now(),
    updated_at timestamptz DEFAULT now(),
    deleted_at timestamptz
);

CREATE TRIGGER rides_set_updated_at
BEFORE UPDATE ON rides
FOR EACH ROW
EXECUTE FUNCTION set_updated_at();


/* Soft-delete cascade: when a parent row's deleted_at becomes non-null,
   mark dependent rows' deleted_at with the same timestamp. */

CREATE OR REPLACE FUNCTION cascade_soft_delete_users()
RETURNS TRIGGER AS $$
BEGIN
  -- run only when we're newly soft-deleting the row
  IF NEW.deleted_at IS NOT NULL AND OLD.deleted_at IS NULL THEN
    UPDATE rides
    SET deleted_at = NEW.deleted_at
    WHERE user_id = NEW.id AND deleted_at IS NULL;
  END IF;
  RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER users_cascade_soft_delete
AFTER UPDATE ON users
FOR EACH ROW
WHEN (NEW.deleted_at IS NOT NULL AND OLD.deleted_at IS NULL)
EXECUTE FUNCTION cascade_soft_delete_users();

CREATE OR REPLACE FUNCTION cascade_soft_delete_drivers()
RETURNS TRIGGER AS $$
BEGIN
  IF NEW.deleted_at IS NOT NULL AND OLD.deleted_at IS NULL THEN
    UPDATE rides
    SET deleted_at = NEW.deleted_at
    WHERE driver_id = NEW.id AND deleted_at IS NULL;
  END IF;
  RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER drivers_cascade_soft_delete
AFTER UPDATE ON drivers
FOR EACH ROW
WHEN (NEW.deleted_at IS NOT NULL AND OLD.deleted_at IS NULL)
EXECUTE FUNCTION cascade_soft_delete_drivers();|}

  let down_sql =
    {|-- Rollback for initial schema migration

-- Drop triggers (if present)
DROP TRIGGER IF EXISTS users_set_updated_at ON users;
DROP TRIGGER IF EXISTS drivers_set_updated_at ON drivers;
DROP TRIGGER IF EXISTS rides_set_updated_at ON rides;
DROP TRIGGER IF EXISTS users_cascade_soft_delete ON users;
DROP TRIGGER IF EXISTS drivers_cascade_soft_delete ON drivers;

-- Drop tables (drop rides before drivers/users due to FKs)
DROP TABLE IF EXISTS rides CASCADE;
DROP TABLE IF EXISTS drivers CASCADE;
DROP TABLE IF EXISTS users CASCADE;

-- Drop helper functions
DROP FUNCTION IF EXISTS cascade_soft_delete_users() CASCADE;
DROP FUNCTION IF EXISTS cascade_soft_delete_drivers() CASCADE;
DROP FUNCTION IF EXISTS set_updated_at() CASCADE;

-- Optionally remove pgcrypto extension (safe to keep if other migrations depend on it)
DROP EXTENSION IF EXISTS "pgcrypto";
```// filepath: /home/chukwuma/code/chaufr/sql/001_initial_schema_down.sql
-- Rollback for initial schema migration

-- Drop triggers (if present)
DROP TRIGGER IF EXISTS users_set_updated_at ON users;
DROP TRIGGER IF EXISTS drivers_set_updated_at ON drivers;
DROP TRIGGER IF EXISTS rides_set_updated_at ON rides;
DROP TRIGGER IF EXISTS users_cascade_soft_delete ON users;
DROP TRIGGER IF EXISTS drivers_cascade_soft_delete ON drivers;

-- Drop tables (drop rides before drivers/users due to FKs)
DROP TABLE IF EXISTS rides CASCADE;
DROP TABLE IF EXISTS drivers CASCADE;
DROP TABLE IF EXISTS users CASCADE;

-- Drop helper functions
DROP FUNCTION IF EXISTS cascade_soft_delete_users() CASCADE;
DROP FUNCTION IF EXISTS cascade_soft_delete_drivers() CASCADE;
DROP FUNCTION IF EXISTS set_updated_at() CASCADE;

-- Optionally remove pgcrypto extension (safe to keep if other migrations depend on it)
DROP EXTENSION IF EXISTS "pgcrypto";|}

  let migration_1_initial_schema =
    Migrations.create_migration ~id:"1_initial_schema" ~name:"initial_schema"
      ~up_sql ~down_sql

  let get_initial_migrations () = [ migration_1_initial_schema ]
end
