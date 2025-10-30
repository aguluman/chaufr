open Lwt.Infix
open Database.Queries
open Util
module UserQ = Repository.User_queries
module DriverQ = Repository.Driver_queries
module PasskeyQ = Repository.Passkey_queries

(* module-level helpers for v7 generation *)
let rand_state = Stdlib.Random.State.make_self_init ()
let v7_monotonic = Uuidm.v7_monotonic_gen ~now_ms:Time.posix_now_ms rand_state

let owner_exists ~owner_id ~owner_type =
  match String.lowercase_ascii owner_type with
  | "user" -> (
      match Uuidm.of_string owner_id with
      | None -> Lwt.return_false
      | Some uuid -> (
          run_find_one_safe ~query_name:"check_user" UserQ.select_user_by_id_q
            uuid
          >>= function
          | Ok _ -> Lwt.return_true
          | Error _ -> Lwt.return_false))
  | "driver" -> (
      match Uuidm.of_string owner_id with
      | None -> Lwt.return_false
      | Some uuid -> (
          run_find_one_safe ~query_name:"check_driver"
            DriverQ.select_driver_by_id_q uuid
          >>= function
          | Ok _ -> Lwt.return_true
          | Error _ -> Lwt.return_false))
  | _ -> Lwt.return_false

let create_passkey ~owner_id ~owner_type ~credential_id ~public_key ~sign_count
    ~transports ~display_name =
  match Uuidm.of_string owner_id with
  | None -> Lwt.return (Error (`Query_error "Invalid owner UUID"))
  | Some owner_uuid -> (
      (* Decode Base64 strings to binary for DB storage *)
      match
        ( Base64.decode ~pad:true credential_id,
          Base64.decode ~pad:true public_key )
      with
      | Error (`Msg msg), _ ->
          Lwt.return
            (Error (`Query_error ("Invalid credential_id Base64: " ^ msg)))
      | _, Error (`Msg msg) ->
          Lwt.return
            (Error (`Query_error ("Invalid public_key Base64: " ^ msg)))
      | Ok cred_bytes, Ok pk_bytes -> (
          owner_exists ~owner_id ~owner_type >>= fun exists ->
          if not exists then Lwt.return (Error (`Query_error "Owner not found"))
          else
            let id =
              match v7_monotonic () with
              | Some u -> u
              | None ->
                  Uuidm.v7_non_monotonic_gen ~now_ms:Time.posix_now_ms
                    rand_state ()
            in
            PasskeyQ.create ~id ~owner_id:owner_uuid ~owner_type
              ~credential_id:cred_bytes ~public_key:pk_bytes ~sign_count
              ~transports ~display_name
            >>= function
            | Ok id -> Lwt.return (Ok (Uuidm.to_string id))
            | Error e -> Lwt.return (Error e)))

let find_passkey_by_credential_id ~credential_id =
  (* Decode Base64 credential_id to binary for DB query *)
  match Base64.decode ~pad:true credential_id with
  | Error (`Msg msg) ->
      Lwt.return (Error (`Query_error ("Invalid Base64 credential_id: " ^ msg)))
  | Ok cred_bytes -> (
      PasskeyQ.find_by_credential_id ~credential_id:cred_bytes >>= function
      | Ok
          ( id,
            owner_id,
            owner_type,
            cred_id_bytes,
            pub_key_bytes,
            sign_count,
            transports,
            display_name,
            created_at ) -> (
          (* Encode binary data back to Base64 for model *)
          match
            ( Base64.encode ~pad:true cred_id_bytes,
              Base64.encode ~pad:true pub_key_bytes )
          with
          | Ok cred_b64, Ok pk_b64 ->
              let passkey : Models.Passkey.t =
                {
                  id = Some (Uuidm.to_string id);
                  owner_id = Uuidm.to_string owner_id;
                  owner_type;
                  credential_id = cred_b64;
                  public_key = pk_b64;
                  sign_count;
                  transports;
                  display_name;
                  last_used = None;
                  created_at = Some created_at;
                }
              in
              Lwt.return (Ok passkey)
          | Error (`Msg msg), _ | _, Error (`Msg msg) ->
              Lwt.return
                (Error (`Query_error ("Base64 encoding error: " ^ msg))))
      | Error e -> Lwt.return (Error e))

let find_passkeys_by_owner ~owner_id ~owner_type =
  match Uuidm.of_string owner_id with
  | None -> Lwt.return (Error (`Query_error "Invalid owner UUID"))
  | Some owner_uuid -> (
      PasskeyQ.find_by_owner ~owner_id:owner_uuid ~owner_type >>= function
      | Ok rows ->
          let passkeys =
            List.filter_map
              (fun ( id,
                     owner_id,
                     owner_type,
                     cred_id_bytes,
                     pub_key_bytes,
                     sign_count,
                     transports,
                     display_name,
                     last_used,
                     created_at ) ->
                (* Encode binary data to Base64 for model *)
                match
                  ( Base64.encode ~pad:true cred_id_bytes,
                    Base64.encode ~pad:true pub_key_bytes )
                with
                | Ok cred_b64, Ok pk_b64 ->
                    Some
                      {
                        Models.Passkey.id = Some (Uuidm.to_string id);
                        owner_id = Uuidm.to_string owner_id;
                        owner_type;
                        credential_id = cred_b64;
                        public_key = pk_b64;
                        sign_count;
                        transports;
                        display_name;
                        last_used;
                        created_at = Some created_at;
                      }
                | Error _, _ | _, Error _ ->
                    (* Skip entries that fail Base64 encoding *)
                    None)
              rows
          in
          Lwt.return (Ok passkeys)
      | Error e -> Lwt.return (Error e))

let update_passkey_counter ~passkey_id ~sign_count =
  match Uuidm.of_string passkey_id with
  | None -> Lwt.return (Error (`Query_error "Invalid passkey UUID"))
  | Some id -> (
      PasskeyQ.update_counter ~id ~sign_count ~last_used:None >>= function
      | Ok _ -> Lwt.return (Ok ())
      | Error e -> Lwt.return (Error e))

let delete_passkey ~passkey_id =
  match Uuidm.of_string passkey_id with
  | None -> Lwt.return (Error (`Query_error "Invalid passkey UUID"))
  | Some id -> (
      PasskeyQ.delete ~id >>= function
      | Ok _ -> Lwt.return (Ok ())
      | Error e -> Lwt.return (Error e))

let delete_passkeys_by_owner ~owner_id ~owner_type =
  match Uuidm.of_string owner_id with
  | None -> Lwt.return (Error (`Query_error "Invalid owner UUID"))
  | Some owner_uuid -> (
      PasskeyQ.delete_by_owner ~owner_id:owner_uuid ~owner_type >>= function
      | Ok _ -> Lwt.return (Ok ())
      | Error e -> Lwt.return (Error e))
