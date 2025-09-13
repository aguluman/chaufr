open Database.Queries
open Caqti_request.Infix

(* Users queries *)
let insert_user_q =
  Caqti_type.(t4 uuid string string (option string) ->! uuid)
  @@ "INSERT INTO users (id, name, email, phone) VALUES ($1, $2, $3, $4) \
      RETURNING id"

let select_user_by_id_q =
  Caqti_type.(uuid ->! t5 uuid string string (option string) string)
  @@ "SELECT id, name, email, phone, to_char(created_at,'YYYY-MM-DD \
      HH24:MI:SS') FROM users WHERE id = $1"

let select_user_by_email_q =
  Caqti_type.(string ->! t5 uuid string string (option string) string)
  @@ "SELECT id, name, email, phone, to_char(created_at,'YYYY-MM-DD \
      HH24:MI:SS') FROM users WHERE email = $1"

let list_users_q =
  Caqti_type.(unit ->* t5 uuid string string (option string) string)
  @@ "SELECT id, name, email, phone, to_char(created_at,'YYYY-MM-DD \
      HH24:MI:SS') FROM users ORDER BY created_at DESC"

let update_user_q =
  Caqti_type.(t4 uuid string string (option string) ->! uuid)
  @@ "UPDATE users SET name = $2, email = $3, phone = $4 WHERE id = $1 \
      RETURNING id"

let delete_user_q =
  (uuid ->! uuid) @@ "DELETE FROM users WHERE id = $1 RETURNING id"
