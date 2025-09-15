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
DROP EXTENSION IF EXISTS "pgcrypto";