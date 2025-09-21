open Database.Queries
open Repository.User_queries

(* module-level helpers for v7 generation *)
let rand_state = Stdlib.Random.State.make_self_init ()
let posix_now_ms () = Int64.of_float (Unix.gettimeofday () *. 1000.0)
let v7_monotonic = Uuidm.v7_monotonic_gen ~now_ms:posix_now_ms rand_state

let create_user ~name ~email ~phone : (string, [> query_error ]) result Lwt.t =
  let id =
    match v7_monotonic () with
    | Some u -> u
    | None -> Uuidm.v7_non_monotonic_gen ~now_ms:posix_now_ms rand_state ()
  in
  let params = (id, name, email, phone) in
  let* result =
    run_find_one_safe ~query_name:"CREATE_USER" insert_user_q params
  in
  match result with
  | Ok id -> Lwt.return (Ok (Uuidm.to_string id))
  | Error (`Query_error _) as err -> Lwt.return err

let string_to_uuid_opt s = Uuidm.of_string s

let get_user_by_id id_str :
    (Models.User.t option, [> query_error ]) result Lwt.t =
  match string_to_uuid_opt id_str with
  | None ->
      Lwt.return
        (Error (`Query_error ("Invalid UUID format for id: " ^ id_str)))
  | Some id -> (
      let* result =
        run_find_one_safe ~query_name:"GET_USER_BY_ID" select_user_by_id_q id
      in
      match result with
      | Ok (id', name, email, phone, created_at) ->
          let row = { id = id'; name; email; phone; created_at } in
          Lwt.return (Ok (Some (user_row_to_model row)))
      | Error (`Query_error _) as err -> Lwt.return err)

let get_user_by_email email :
    (Models.User.t option, [> query_error ]) result Lwt.t =
  let* result =
    run_find_one_safe ~query_name:"GET_USER_BY_EMAIL" select_user_by_email_q
      email
  in
  match result with
  | Ok (id, name, email, phone, created_at) ->
      let row = { id; name; email; phone; created_at } in
      Lwt.return (Ok (Some (user_row_to_model row)))
  | Error (`Query_error _) as err -> Lwt.return err

let list_users () : (Models.User.t list, [> query_error ]) result Lwt.t =
  let* result =
    run_collect_list_safe ~query_name:"LIST_USERS" list_users_q ()
  in
  match result with
  | Ok rows ->
      let mapped =
        List.map
          (fun (id, name, email, phone, _created_at) ->
            user_row_to_model
              { id; name; email; phone; created_at = _created_at })
          rows
      in
      Lwt.return (Ok mapped)
  | Error (`Query_error _) as err -> Lwt.return err

let delete_user id_str : (string, [> query_error ]) result Lwt.t =
  match string_to_uuid_opt id_str with
  | None ->
      Lwt.return
        (Error (`Query_error ("Invalid UUID format for id: " ^ id_str)))
  | Some id -> (
      let* result =
        run_find_one_safe ~query_name:"DELETE_USER" delete_user_q id
      in
      match result with
      | Ok deleted_id -> Lwt.return (Ok (Uuidm.to_string deleted_id))
      | Error (`Query_error _) as err -> Lwt.return err)
