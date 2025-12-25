open Database.Queries
open Repository.Driver_queries
open Database.Model_mappers
open Util

(* module-level helpers for v7 generation *)
let rand_state = Stdlib.Random.State.make_self_init ()
let v7_monotonic = Uuidm.v7_monotonic_gen ~now_ms:Time.posix_now_ms rand_state

(* helper: parse UUID string to option *)
let string_to_uuid_opt = Uuidm.of_string

let create_driver ~user_id ~first_name ~last_name ~license_number
    ~experience_years ~location ~verified :
    (string, [> query_error ]) result Lwt.t =
  (* Require user_id for driver creation *)
  match user_id with
  | None ->
      Lwt.return (Error (`Query_error "user_id is required to create a driver"))
  | Some uid_str -> (
      match Uuidm.of_string uid_str with
      | None ->
          Lwt.return
            (Error
               (`Query_error ("Invalid UUID format for user_id: " ^ uid_str)))
      | Some user_uuid -> (
          let* user_res = User_service.get_user_by_id uid_str in
          match user_res with
          | Error (`Query_error _) as err -> Lwt.return err
          | Ok None -> Lwt.return (Error (`Query_error "User not found"))
          | Ok (Some user_model) -> (
              (* Prevent creating multiple driver rows for same user *)
              let* count_res =
                run_find_one_safe ~query_name:"COUNT_DRIVERS_BY_USER"
                  count_drivers_by_user_id_q user_uuid
              in
              match count_res with
              | Error (`Query_error _) as err -> Lwt.return err
              | Ok count when count > 0 ->
                  Lwt.return
                    (Error
                       (`Query_error
                          "Driver profile already exists for this user"))
              | Ok _ -> (
                  (* Fill names from user if not provided *)
                  let final_first =
                    if String.trim first_name = "" then user_model.first_name
                    else first_name
                  in
                  let final_last =
                    if String.trim last_name = "" then user_model.last_name
                    else last_name
                  in
                  (* Build a Driver.t for validation using registration rules *)
                  let driver_model : Models.Driver.t =
                    {
                      id = None;
                      user_id = Some uid_str;
                      first_name = final_first;
                      last_name = final_last;
                      drivers_license_number = license_number;
                      experience_years;
                      location;
                      is_available = true;
                      verified;
                    }
                  in
                  match Models.Driver.validate driver_model with
                  | Error errs ->
                      Lwt.return
                        (Error (`Query_error (String.concat "; " errs)))
                  | Ok () -> (
                      (* Insert driver *)
                      let id =
                        match v7_monotonic () with
                        | Some u -> u
                        | None ->
                            Uuidm.v7_non_monotonic_gen ~now_ms:Time.posix_now_ms
                              rand_state ()
                      in
                      let params =
                        ( id,
                          Some user_uuid,
                          final_first,
                          final_last,
                          license_number,
                          experience_years,
                          location,
                          verified )
                      in
                      let* insert_res =
                        run_find_one_safe ~query_name:"CREATE_DRIVER"
                          insert_driver_q params
                      in
                      match insert_res with
                      | Ok id' -> Lwt.return (Ok (Uuidm.to_string id'))
                      | Error (`Query_error _) as err -> Lwt.return err)))))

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
            user_id_opt,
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
              user_id = user_id_opt;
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
                 user_id_opt,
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
                user_id = user_id_opt;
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

let list_available_drivers_by_location ~location :
    (Models.Driver.t list, [> query_error ]) result Lwt.t =
  let* result =
    run_collect_list_safe ~query_name:"LIST_AVAILABLE_DRIVERS_BY_LOCATION"
      list_available_drivers_by_location_q location
  in
  match result with
  | Ok rows ->
      let mapped =
        List.map
          (fun ( id,
                 user_id_opt,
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
                user_id = user_id_opt;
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

let update_driver ~id ~user_id ~first_name ~last_name ~license_number
    ~experience_years ~location ~is_available ~verified :
    (string, [> query_error ]) result Lwt.t =
  match string_to_uuid_opt id with
  | None ->
      Lwt.return (Error (`Query_error ("Invalid UUID format for id: " ^ id)))
  | Some id_uuid -> (
      let user_uuid_opt =
        match user_id with
        | None -> None
        | Some s -> Uuidm.of_string s
      in
      let params =
        ( id_uuid,
          user_uuid_opt,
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

let get_driver_by_user_id user_id_str :
    (Models.Driver.t option, [> query_error ]) result Lwt.t =
  match string_to_uuid_opt user_id_str with
  | None ->
      Lwt.return
        (Error
           (`Query_error ("Invalid UUID format for user_id: " ^ user_id_str)))
  | Some user_id -> (
      let* result =
        run_find_opt_safe ~query_name:"GET_DRIVER_BY_USER_ID"
          select_driver_by_user_id_q user_id
      in
      match result with
      | Ok None -> Lwt.return (Ok None)
      | Ok
          (Some
             ( id',
               user_id_opt,
               first_name,
               last_name,
               license_number,
               experience_years,
               location,
               is_available,
               verified,
               created_at )) ->
          let row =
            {
              id = id';
              user_id = user_id_opt;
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
