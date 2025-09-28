-- Revert changes for migration rollback

-- Rides: Drop 'vehicle_notes'
ALTER TABLE rides DROP COLUMN IF EXISTS vehicle_notes;

-- Drivers: Drop 'verified'
ALTER TABLE drivers DROP COLUMN IF EXISTS verified;

-- Users: Recreate 'name' from 'first_name' and 'last_name', drop new columns
ALTER TABLE users ADD COLUMN IF NOT EXISTS name varchar(100);
UPDATE users SET name = trim(first_name || ' ' || last_name) WHERE first_name <> '' OR last_name <> '';
ALTER TABLE users DROP COLUMN IF EXISTS first_name;
ALTER TABLE users DROP COLUMN IF EXISTS last_name;
ALTER TABLE users DROP COLUMN IF EXISTS vehicle_description;