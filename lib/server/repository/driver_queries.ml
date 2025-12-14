open Database.Queries
open Caqti_request.Infix

(* Drivers queries *)
let insert_driver_q =
  Caqti_type.(
    t8 uuid (option uuid) string string string (option int) (option string) bool
    ->! uuid)
  @@ "INSERT INTO drivers (id, user_id, first_name, last_name, license_number, \
      experience_years, location, verified) VALUES ($1,$2,$3,$4,$5,$6,$7,$8) \
      RETURNING id"

let select_driver_by_id_q =
  Caqti_type.(
    uuid
    ->! t10 uuid (option uuid) string string string (option int) (option string)
          bool bool string)
  @@ "SELECT id, user_id, first_name, last_name, license_number, \
      experience_years, location, is_available, verified, \
      to_char(created_at,'YYYY-MM-DD HH24:MI:SS') FROM drivers WHERE id = $1"

let list_drivers_q =
  Caqti_type.(
    unit
    ->* t10 uuid (option uuid) string string string (option int) (option string)
          bool bool string)
  @@ "SELECT id, user_id, first_name, last_name, license_number, \
      experience_years, location, is_available, verified, \
      to_char(created_at,'YYYY-MM-DD HH24:MI:SS') FROM drivers ORDER BY \
      created_at DESC"

let list_available_drivers_by_location_q =
  Caqti_type.(
    string
    ->* t10 uuid (option uuid) string string string (option int) (option string)
          bool bool string)
  @@ "SELECT id, user_id, first_name, last_name, license_number, \
      experience_years, location, is_available, verified, \
      to_char(created_at,'YYYY-MM-DD HH24:MI:SS') FROM drivers WHERE location \
      = $1 AND is_available = true ORDER BY created_at DESC"

let update_driver_q =
  Caqti_type.(
    t9 uuid (option uuid) string string string (option int) (option string) bool
      bool
    ->! uuid)
  @@ "UPDATE drivers SET user_id = $2, first_name = $3, last_name = $4, \
      license_number = $5, experience_years = $6, location = $7, is_available \
      = $8, verified = $9 WHERE id = $1 RETURNING id"

let update_driver_availability_q =
  Caqti_type.(t2 uuid bool ->! uuid)
  @@ "UPDATE drivers SET is_available = $2 WHERE id = $1 RETURNING id"

let delete_driver_q =
  (uuid ->! uuid) @@ "DELETE FROM drivers WHERE id = $1 RETURNING id"

(* Count drivers for a given user_id to enforce uniqueness at application level *)
let count_drivers_by_user_id_q =
  Caqti_type.(uuid ->! int)
  @@ "SELECT count(*)::int FROM drivers WHERE user_id = $1 AND deleted_at IS \
      NULL"

(* Fetch a driver row by `user_id`. Returns the same columns as `select_driver_by_id_q`.
   Filters out soft-deleted rows (deleted_at IS NULL). *)
let select_driver_by_user_id_q =
  Caqti_type.(
    uuid
    ->! t10 uuid (option uuid) string string string (option int) (option string)
          bool bool string)
  @@ "SELECT id, user_id, first_name, last_name, license_number, \
      experience_years, location, is_available, verified, \
      to_char(created_at,'YYYY-MM-DD HH24:MI:SS') FROM drivers WHERE user_id = \
      $1 AND deleted_at IS NULL"
