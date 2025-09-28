open Database
open Caqti_request.Infix
open Queries

(* Password repository for CRUD operations on the passwords table *)

let insert_password_q =
  Caqti_type.(t5 uuid uuid string (option string) (option string) ->! uuid)
  @@ "INSERT INTO passwords (id, owner_id, owner_type, password_hash, salt) \
      VALUES ($1,$2,$3,$4,$5) RETURNING id"

let select_password_by_owner_q =
  Caqti_type.(
    t2 uuid string
    ->! t6 uuid uuid string (option string) (option string) string)
  @@ "SELECT id, owner_id, owner_type, password_hash, salt, \
      to_char(created_at,'YYYY-MM-DD HH24:MI:SS') FROM passwords WHERE \
      owner_id = $1 AND owner_type = $2 AND deleted_at IS NULL LIMIT 1"

let update_password_hash_q =
  Caqti_type.(t3 string (option string) uuid ->! uuid)
  @@ "UPDATE passwords SET password_hash = $1, salt = $2, updated_at = now() \
      WHERE id = $3 RETURNING id"

let update_last_used_q =
  Caqti_type.(t2 uuid (option string) ->! uuid)
  @@ "UPDATE passwords SET last_used = $2 WHERE id = $1 RETURNING id"

let delete_password_q =
  (uuid ->! uuid) @@ "DELETE FROM passwords WHERE id = $1 RETURNING id"

(* Row mapping *)
type password_row = {
  id : Uuidm.t;
  owner_id : Uuidm.t;
  owner_type : string;
  password_hash : string;
  salt : string option;
  created_at : string;
}

let create ~id ~owner_id ~owner_type ~password_hash ~salt =
  run_find_one_safe ~query_name:"password.create" insert_password_q
    (id, owner_id, owner_type, password_hash, salt)

let find_by_owner ~owner_id ~owner_type =
  run_find_one_safe ~query_name:"password.find_by_owner"
    select_password_by_owner_q (owner_id, owner_type)

let update_hash ~id ~password_hash ~salt =
  run_find_one_safe ~query_name:"password.update_hash" update_password_hash_q
    (password_hash, salt, id)

let update_last_used ~id ~last_used =
  run_find_one_safe ~query_name:"password.update_last_used" update_last_used_q
    (id, last_used)

let delete ~id =
  run_find_one_safe ~query_name:"password.delete" delete_password_q id
