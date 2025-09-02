open Database.Queries
open Caqti_request.Infix

(* Drivers queries *)
let insert_driver_q =
  Caqti_type.(t5 uuid string string (option int) (option string) ->! uuid)
  @@ "INSERT INTO drivers (id, name, license_number, experience_years, \
      location) VALUES ($1,$2,$3,$4,$5) RETURNING id"

let select_driver_by_id_q =
  Caqti_type.(
    uuid ->! t7 uuid string string (option int) (option string) bool string)
  @@ "SELECT id, name, license_number, experience_years, location, \
      is_available, to_char(created_at,'YYYY-MM-DD HH24:MI:SS') FROM drivers \
      WHERE id = $1"

let list_drivers_q =
  Caqti_type.(
    unit ->* t7 uuid string string (option int) (option string) bool string)
  @@ "SELECT id, name, license_number, experience_years, location, \
      is_available, to_char(created_at,'YYYY-MM-DD HH24:MI:SS') FROM drivers \
      ORDER BY created_at DESC"

let update_driver_q =
  Caqti_type.(t6 uuid string string (option int) (option string) bool ->! uuid)
  @@ "UPDATE drivers SET name = $2, license_number = $3, experience_years = \
      $4, location = $5, is_available = $6 WHERE id = $1 RETURNING id"

let update_driver_availability_q =
  Caqti_type.(t2 uuid bool ->! uuid)
  @@ "UPDATE drivers SET is_available = $2 WHERE id = $1 RETURNING id"

let delete_driver_q =
  (uuid ->! uuid) @@ "DELETE FROM drivers WHERE id = $1 RETURNING id"
