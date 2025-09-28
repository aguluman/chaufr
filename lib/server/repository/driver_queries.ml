open Database.Queries
open Caqti_request.Infix

(* Drivers queries *)
let insert_driver_q =
  Caqti_type.(
    t7 uuid string string string (option int) (option string) bool ->! uuid)
  @@ "INSERT INTO drivers (id, first_name, last_name, license_number, \
      experience_years, location, verified) VALUES ($1,$2,$3,$4,$5,$6,$7) \
      RETURNING id"

let select_driver_by_id_q =
  Caqti_type.(
    uuid
    ->! t9 uuid string string string (option int) (option string) bool bool
          string)
  @@ "SELECT id, first_name, last_name, license_number, experience_years, \
      location, is_available, verified, to_char(created_at,'YYYY-MM-DD \
      HH24:MI:SS') FROM drivers WHERE id = $1"

let list_drivers_q =
  Caqti_type.(
    unit
    ->* t9 uuid string string string (option int) (option string) bool bool
          string)
  @@ "SELECT id, first_name, last_name, license_number, experience_years, \
      location, is_available, verified, to_char(created_at,'YYYY-MM-DD \
      HH24:MI:SS') FROM drivers ORDER BY created_at DESC"

let update_driver_q =
  Caqti_type.(
    t8 uuid string string string (option int) (option string) bool bool ->! uuid)
  @@ "UPDATE drivers SET first_name = $2, last_name = $3, license_number = $4, \
      experience_years = $5, location = $6, is_available = $7, verified = $8 \
      WHERE id = $1 RETURNING id"

let update_driver_availability_q =
  Caqti_type.(t2 uuid bool ->! uuid)
  @@ "UPDATE drivers SET is_available = $2 WHERE id = $1 RETURNING id"

let delete_driver_q =
  (uuid ->! uuid) @@ "DELETE FROM drivers WHERE id = $1 RETURNING id"
