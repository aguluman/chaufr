open Database.Queries
open Caqti_request.Infix

(* Passkey queries - using octets for bytea columns *)
let insert_passkey_q =
  Caqti_type.(
    t8 uuid uuid string octets octets int32 (option string) (option string)
    ->! uuid)
  @@ "INSERT INTO passkeys (id, owner_id, owner_type, credential_id, \
      public_key, sign_count, transports, display_name) VALUES \
      ($1,$2,$3,$4,$5,$6,$7,$8) RETURNING id"

let select_passkey_by_credential_id_q =
  Caqti_type.(
    octets
    ->! t9 uuid uuid string octets octets int32 (option string) (option string)
          string)
  @@ "SELECT id, owner_id, owner_type, credential_id, public_key, sign_count, \
      transports, display_name, to_char(created_at,'YYYY-MM-DD HH24:MI:SS') \
      FROM passkeys WHERE credential_id = $1"

let select_passkeys_by_owner_q =
  Caqti_type.(
    t2 uuid string
    ->* t10 uuid uuid string octets octets int32 (option string) (option string)
          (option string) string)
  @@ "SELECT id, owner_id, owner_type, credential_id, public_key, sign_count, \
      transports, display_name, to_char(last_used,'YYYY-MM-DD HH24:MI:SS'), \
      to_char(created_at,'YYYY-MM-DD HH24:MI:SS') FROM passkeys WHERE owner_id \
      = $1 AND owner_type = $2 ORDER BY created_at DESC"

let update_passkey_counter_q =
  Caqti_type.(t3 uuid int32 (option string) ->! uuid)
  @@ "UPDATE passkeys SET sign_count = $2, last_used = $3 WHERE id = $1 \
      RETURNING id"

let delete_passkey_q =
  (uuid ->! uuid) @@ "DELETE FROM passkeys WHERE id = $1 RETURNING id"

let delete_passkeys_by_owner_q =
  Caqti_type.(t2 uuid string ->! int)
  @@ "DELETE FROM passkeys WHERE owner_id = $1 AND owner_type = $2"

(* Service functions using the queries *)
let create ~id ~owner_id ~owner_type ~credential_id ~public_key ~sign_count
    ~transports ~display_name =
  run_find_one_safe ~query_name:"insert_passkey" insert_passkey_q
    ( id,
      owner_id,
      owner_type,
      credential_id,
      public_key,
      sign_count,
      transports,
      display_name )

let find_by_credential_id ~credential_id =
  run_find_one_safe ~query_name:"select_passkey_by_credential_id"
    select_passkey_by_credential_id_q credential_id

let find_by_owner ~owner_id ~owner_type =
  run_collect_list_safe ~query_name:"select_passkeys_by_owner"
    select_passkeys_by_owner_q (owner_id, owner_type)

let update_counter ~id ~sign_count ~last_used =
  run_find_one_safe ~query_name:"update_passkey_counter"
    update_passkey_counter_q
    (id, sign_count, last_used)

let delete ~id =
  run_find_one_safe ~query_name:"delete_passkey" delete_passkey_q id

let delete_by_owner ~owner_id ~owner_type =
  run_find_one_safe ~query_name:"delete_passkeys_by_owner"
    delete_passkeys_by_owner_q (owner_id, owner_type)
