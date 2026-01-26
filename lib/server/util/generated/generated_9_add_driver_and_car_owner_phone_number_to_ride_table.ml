(* Generated migration module: 9_add_driver_and_car_owner_phone_number_to_ride_table *)

(* WARNING: This file is generated. Do not edit by hand. *)

open Database

module Generated_9_add_driver_and_car_owner_phone_number_to_ride_table = struct
  let up_sql =
    {|-- Write your UP migration SQL here
ALTER TABLE rides 
ADD COLUMN IF NOT EXISTS user_phone VARCHAR(11), 
ADD COLUMN IF NOT EXISTS driver_phone VARCHAR(11);|}

  let down_sql =
    {|-- Write your DOWN migration SQL here
ALTER TABLE rides DROP COLUMN user_phone, driver_phone;|}

  let migration_9_add_driver_and_car_owner_phone_number_to_ride_table =
    Migrations.create_migration
      ~id:"9_add_driver_and_car_owner_phone_number_to_ride_table"
      ~name:"add_driver_and_car_owner_phone_number_to_ride_table" ~up_sql
      ~down_sql

  let get_initial_migrations () =
    [ migration_9_add_driver_and_car_owner_phone_number_to_ride_table ]
end
