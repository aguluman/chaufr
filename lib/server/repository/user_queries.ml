open Database.Queries
open Caqti_request.Infix

(* Users queries *)
let insert_user_q =
  Caqti_type.(
    t6 uuid string string string (option string) (option string) ->! uuid)
  @@ "INSERT INTO users (id, first_name, last_name, email, phone, \
      vehicle_description) VALUES ($1,$2,$3,$4,$5,$6) RETURNING id"

let select_user_by_id_q =
  Caqti_type.(
    uuid ->! t7 uuid string string string (option string) (option string) string)
  @@ "SELECT id, first_name, last_name, email, phone, vehicle_description, \
      to_char(created_at,'YYYY-MM-DD HH24:MI:SS') FROM users WHERE id = $1"

let select_user_by_email_q =
  Caqti_type.(
    string
    ->! t7 uuid string string string (option string) (option string) string)
  @@ "SELECT id, first_name, last_name, email, phone, vehicle_description, \
      to_char(created_at,'YYYY-MM-DD HH24:MI:SS') FROM users WHERE email = $1"

let list_users_q =
  Caqti_type.(
    unit ->* t7 uuid string string string (option string) (option string) string)
  @@ "SELECT id, first_name, last_name, email, phone, vehicle_description, \
      to_char(created_at,'YYYY-MM-DD HH24:MI:SS') FROM users ORDER BY \
      created_at DESC"

let update_user_q =
  Caqti_type.(
    t6 uuid string string string (option string) (option string) ->! uuid)
  @@ "UPDATE users SET first_name = $2, last_name = $3, email = $4, phone = \
      $5, vehicle_description = $6 WHERE id = $1 RETURNING id"

let delete_user_q =
  (uuid ->! uuid) @@ "DELETE FROM users WHERE id = $1 RETURNING id"
