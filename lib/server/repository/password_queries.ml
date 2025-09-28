open Database.Queries
open Caqti_request.Infix

(* Passwords queries *)
let insert_password_q =
  Caqti_type.(t5 uuid uuid string string (option string) ->! uuid)
  @@ "INSERT INTO passwords (id, owner_id, owner_type, password_hash, salt) \
      VALUES ($1,$2,$3,$4,$5) RETURNING id"

let select_password_by_owner_q =
  Caqti_type.(
    t2 uuid string
    ->! t7 uuid uuid string string (option string) (option string) string)
  @@ "SELECT id, owner_id, owner_type, password_hash, salt, \
      to_char(last_used,'YYYY-MM-DD HH24:MI:SS'), \
      to_char(created_at,'YYYY-MM-DD HH24:MI:SS') FROM passwords WHERE \
      owner_id = $1 AND owner_type = $2"

let list_passwords_q =
  Caqti_type.(
    unit ->* t7 uuid uuid string string (option string) (option string) string)
  @@ "SELECT id, owner_id, owner_type, password_hash, salt, \
      to_char(last_used,'YYYY-MM-DD HH24:MI:SS'), \
      to_char(created_at,'YYYY-MM-DD HH24:MI:SS') FROM passwords ORDER BY \
      created_at DESC"

let update_password_q =
  Caqti_type.(t5 uuid uuid string (option string) (option string) ->! uuid)
  @@ "UPDATE passwords SET owner_id = $2, owner_type = $3, password_hash = $4, \
      salt = $5 WHERE id = $1 RETURNING id"

let update_last_used_q =
  Caqti_type.(t2 uuid (option string) ->! uuid)
  @@ "UPDATE passwords SET last_used = $2 WHERE id = $1 RETURNING id"

let delete_password_q =
  (uuid ->! uuid) @@ "DELETE FROM passwords WHERE id = $1 RETURNING id"

(* Service functions using the queries *)
let create ~id ~owner_id ~owner_type ~password_hash ~salt =
  run_find_one_safe ~query_name:"insert_password" insert_password_q
    (id, owner_id, owner_type, password_hash, salt)

let find_by_owner ~owner_id ~owner_type =
  run_find_one_safe ~query_name:"select_password_by_owner"
    select_password_by_owner_q (owner_id, owner_type)

let update_last_used ~id ~last_used =
  run_find_one_safe ~query_name:"update_password_last_used" update_last_used_q
    (id, last_used)
