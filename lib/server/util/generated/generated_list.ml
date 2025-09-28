(* Auto-generated list of migration modules. Do not edit by hand. *)

open Generated_1_initial_schema
open Generated_2_passwords
open Generated_3_passkeys
open Generated_4_add_missing_columns

let all_migrations =
  List.concat
    [
      Generated_1_initial_schema.get_initial_migrations ();
      Generated_2_passwords.get_initial_migrations ();
      Generated_3_passkeys.get_initial_migrations ();
      Generated_4_add_missing_columns.get_initial_migrations ();
    ]
