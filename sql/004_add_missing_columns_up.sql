-- Write your UP migration SQL here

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
ALTER TABLE rides ADD COLUMN IF NOT EXISTS vehicle_notes text;