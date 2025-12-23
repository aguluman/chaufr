(* Generated migration module: 8_remove_salt_column_in_password_table *)

(* WARNING: This file is generated. Do not edit by hand. *)

open Database

module Generated_8_remove_salt_column_in_password_table = struct
  let up_sql =
    {|-- Write your UP migration SQL here
-- Remove the redundant salt column
-- The salt is already stored within the Argon2 encoded hash string.
ALTER TABLE passwords DROP COLUMN IF EXISTS salt;|}

  let down_sql =
    {|-- Write your DOWN migration SQL here
-- Restore the salt column
-- This reverses the change by adding the column back as a nullable text field.
ALTER TABLE passwords ADD COLUMN salt TEXT;|}

  let migration_8_remove_salt_column_in_password_table =
    Migrations.create_migration ~id:"8_remove_salt_column_in_password_table"
      ~name:"remove_salt_column_in_password_table" ~up_sql ~down_sql

  let get_initial_migrations () =
    [ migration_8_remove_salt_column_in_password_table ]
end
