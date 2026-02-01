(* Auto-generated list of migration modules. Do not edit by hand. *)

open Generated_1_initial_schema
open Generated_2_passwords
open Generated_3_passkeys
open Generated_4_add_missing_columns
open Generated_5_add_driver_user_id
open Generated_6_split_drivers_name
open Generated_7_driver_indexes
open Generated_8_remove_salt_column_in_password_table
open Generated_9_add_driver_and_car_owner_phone_number_to_ride_table

let all_migrations =
  List.concat
    [
      Generated_1_initial_schema.get_initial_migrations ();
      Generated_2_passwords.get_initial_migrations ();
      Generated_3_passkeys.get_initial_migrations ();
      Generated_4_add_missing_columns.get_initial_migrations ();
      Generated_5_add_driver_user_id.get_initial_migrations ();
      Generated_6_split_drivers_name.get_initial_migrations ();
      Generated_7_driver_indexes.get_initial_migrations ();
      Generated_8_remove_salt_column_in_password_table.get_initial_migrations ();
      Generated_9_add_driver_and_car_owner_phone_number_to_ride_table
      .get_initial_migrations ();
    ]
