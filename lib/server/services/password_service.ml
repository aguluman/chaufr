open Lwt.Infix
open Database.Queries
open Util
module UserQ = Repository.User_queries
module DriverQ = Repository.Driver_queries
module PasswordQ = Repository.Password_queries

(* Use the shared password hashing util *)
module Password_hash = Util.Password_hash

(* module-level helpers for v7 generation *)
let rand_state = Stdlib.Random.State.make_self_init ()
let posix_now_ms () = Int64.of_float (Unix.gettimeofday () *. 1000.0)
let v7_monotonic = Uuidm.v7_monotonic_gen ~now_ms:Time.posix_now_ms rand_state

let hash_password ~password =
  let params = Password_hash.params_from_env () in
  Password_hash.hash_password ~params ~password

let verify_password ~plain ~hash =
  Password_hash.verify_password ~password:plain ~encoded:hash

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

let create_password ~owner_id ~owner_type ~plain_password =
  match Uuidm.of_string owner_id with
  | None -> Lwt.return (Error (`Query_error "Invalid owner UUID"))
  | Some owner_uuid -> (
      owner_exists ~owner_id ~owner_type >>= fun exists ->
      if not exists then Lwt.return (Error (`Query_error "Owner not found"))
      else
        let id =
          match v7_monotonic () with
          | Some u -> u
          | None ->
              Uuidm.v7_non_monotonic_gen ~now_ms:posix_now_ms rand_state ()
        in
        hash_password ~password:plain_password >>= fun hash_res ->
        match hash_res with
        | Ok encoded -> (
            (* util returns encoded Argon2 string; store it as password_hash.
               Salt is embedded in encoded; use empty string for separate salt column. *)
            let password_hash = Some encoded in
            let salt = Some "" in
            PasswordQ.create ~id ~owner_id:owner_uuid ~owner_type ~password_hash
              ~salt
            >>= function
            | Ok id -> Lwt.return (Ok (Uuidm.to_string id))
            | Error e -> Lwt.return (Error e))
        | Error msg ->
            let error_msg =
              Printf.sprintf "Password hashing error: %s"
                (match msg with
                | Password_hash.Argon2_error s -> s
                | Password_hash.Invalid_encoded -> "invalid encoded"
                | Password_hash.Internal s -> s)
            in
            Lwt.return (Error (`Query_error error_msg)))

let authenticate_by_owner ~owner_id ~owner_type ~plain_password =
  match Uuidm.of_string owner_id with
  | None -> Lwt.return (Error `Not_found)
  | Some owner_uuid -> (
      PasswordQ.find_by_owner ~owner_id:owner_uuid ~owner_type >>= function
      | Ok (id, _owner_id, _owner_type, password_hash_opt, _salt, _created_at)
        -> (
          match password_hash_opt with
          | None -> Lwt.return (Error `Invalid_credentials)
          | Some password_hash -> (
              verify_password ~plain:plain_password ~hash:password_hash
              >>= function
              | Ok true ->
                  PasswordQ.update_last_used ~id ~last_used:None >>= fun _ ->
                  Lwt.return (Ok id)
              | Ok false -> Lwt.return (Error `Invalid_credentials)
              | Error _ -> Lwt.return (Error `Invalid_credentials)))
      | Error _ -> Lwt.return (Error `Not_found))
