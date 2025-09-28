open Database.Queries
open Repository.Driver_queries
open Database.Model_mappers
open Util

(* module-level helpers for v7 generation *)
let rand_state = Stdlib.Random.State.make_self_init ()
let posix_now_ms () = Int64.of_float (Unix.gettimeofday () *. 1000.0)
let v7_monotonic = Uuidm.v7_monotonic_gen ~now_ms:Time.posix_now_ms rand_state

(* helper: parse UUID string to option *)
let string_to_uuid_opt = Uuidm.of_string

let create_driver ~first_name ~last_name ~license_number ~experience_years
    ~location ~verified : (string, [> query_error ]) result Lwt.t =
  let id =
    match v7_monotonic () with
    | Some u -> u
    | None -> Uuidm.v7_non_monotonic_gen ~now_ms:posix_now_ms rand_state ()
  in
  let params =
    ( id,
      first_name,
      last_name,
      license_number,
      experience_years,
      location,
      verified )
  in
  let* result =
    run_find_one_safe ~query_name:"CREATE_DRIVER" insert_driver_q params
  in
  match result with
  | Ok id -> Lwt.return (Ok (Uuidm.to_string id))
  | Error (`Query_error _) as err -> Lwt.return err

let get_driver_by_id id_str :
    (Models.Driver.t option, [> query_error ]) result Lwt.t =
  match string_to_uuid_opt id_str with
  | None ->
      Lwt.return
        (Error (`Query_error ("Invalid UUID format for id: " ^ id_str)))
  | Some id -> (
      let* result =
        run_find_one_safe ~query_name:"GET_DRIVER_BY_ID" select_driver_by_id_q
          id
      in
      match result with
      | Ok
          ( id',
            first_name,
            last_name,
            license_number,
            experience_years,
            location,
            is_available,
            verified,
            created_at ) ->
          let row =
            {
              id = id';
              first_name;
              last_name;
              license_number;
              experience_years;
              location;
              is_available;
              verified;
              created_at;
            }
          in
          Lwt.return (Ok (Some (driver_row_to_model row)))
      | Error (`Query_error _) as err -> Lwt.return err)

let list_drivers () : (Models.Driver.t list, [> query_error ]) result Lwt.t =
  let* result =
    run_collect_list_safe ~query_name:"LIST_DRIVERS" list_drivers_q ()
  in
  match result with
  | Ok rows ->
      let mapped =
        List.map
          (fun ( id,
                 first_name,
                 last_name,
                 license_number,
                 experience_years,
                 location,
                 is_available,
                 verified,
                 created_at ) ->
            driver_row_to_model
              {
                id;
                first_name;
                last_name;
                license_number;
                experience_years;
                location;
                is_available;
                verified;
                created_at;
              })
          rows
      in
      Lwt.return (Ok mapped)
  | Error (`Query_error _) as err -> Lwt.return err

let update_driver ~id ~first_name ~last_name ~license_number ~experience_years
    ~location ~is_available ~verified : (string, [> query_error ]) result Lwt.t
    =
  match string_to_uuid_opt id with
  | None ->
      Lwt.return (Error (`Query_error ("Invalid UUID format for id: " ^ id)))
  | Some id_uuid -> (
      let params =
        ( id_uuid,
          first_name,
          last_name,
          license_number,
          experience_years,
          location,
          is_available,
          verified )
      in
      let* result =
        run_find_one_safe ~query_name:"UPDATE_DRIVER" update_driver_q params
      in
      match result with
      | Ok id' -> Lwt.return (Ok (Uuidm.to_string id'))
      | Error (`Query_error _) as err -> Lwt.return err)

let delete_driver id_str : (string, [> query_error ]) result Lwt.t =
  match string_to_uuid_opt id_str with
  | None ->
      Lwt.return
        (Error (`Query_error ("Invalid UUID format for id: " ^ id_str)))
  | Some id -> (
      let* result =
        run_find_one_safe ~query_name:"DELETE_DRIVER" delete_driver_q id
      in
      match result with
      | Ok id' -> Lwt.return (Ok (Uuidm.to_string id'))
      | Error (`Query_error _) as err -> Lwt.return err)
