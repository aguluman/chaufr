open Database.Queries
open Repository.Ride_queries

(* module-level helpers for v7 generation *)
let rand_state = Stdlib.Random.State.make_self_init ()
let posix_now_ms () = Int64.of_float (Unix.gettimeofday () *. 1000.0)
let v7_monotonic = Uuidm.v7_monotonic_gen ~now_ms:posix_now_ms rand_state

(* helper: parse UUID string to option *)
let string_to_uuid_opt = Uuidm.of_string

let create_ride ~user_id ~driver_id_opt ~pickup ~dropoff ~requested_time ~reason
    : (string, [> query_error ]) result Lwt.t =
  let ride_id =
    match v7_monotonic () with
    | Some u -> u
    | None -> Uuidm.v7_non_monotonic_gen ~now_ms:posix_now_ms rand_state ()
  in
  match
    ( string_to_uuid_opt user_id,
      Option.map string_to_uuid_opt driver_id_opt |> Option.join )
  with
  | Some user_id_uuid, driver_id_uuid_opt -> (
      let params =
        ( ride_id,
          user_id_uuid,
          driver_id_uuid_opt,
          pickup,
          dropoff,
          requested_time,
          reason )
      in
      let* result =
        run_find_one_safe ~query_name:"CREATE_RIDE" insert_ride_q params
      in
      match result with
      | Ok id -> Lwt.return (Ok (Uuidm.to_string id))
      | Error (`Query_error _) as err -> Lwt.return err)
  | _, _ ->
      Lwt.return
        (Error (`Query_error "Invalid user_id or driver_id UUID format"))

let get_ride_by_id id_str :
    (Models.Ride.t option, [> query_error ]) result Lwt.t =
  match string_to_uuid_opt id_str with
  | None ->
      Lwt.return
        (Error (`Query_error ("Invalid UUID format for id: " ^ id_str)))
  | Some id -> (
      let* result =
        run_find_one_safe ~query_name:"GET_RIDE_BY_ID" select_ride_by_id_q id
      in
      match result with
      | Ok
          ( id',
            user_id,
            driver_id,
            pickup_location,
            dropoff_location,
            requested_time,
            status,
            reason,
            created_at ) ->
          let row =
            {
              id = id';
              user_id;
              driver_id;
              pickup_location;
              dropoff_location;
              requested_time;
              status;
              reason;
              created_at;
            }
          in
          Lwt.return (Ok (Some (ride_row_to_model row)))
      | Error (`Query_error _) as err -> Lwt.return err)

let list_rides_by_user_model user_id_str :
    (Models.Ride.t list, [> query_error ]) result Lwt.t =
  match string_to_uuid_opt user_id_str with
  | None ->
      Lwt.return
        (Error
           (`Query_error ("Invalid UUID format for user_id: " ^ user_id_str)))
  | Some user_id -> (
      let* result =
        run_collect_list_safe ~query_name:"LIST_RIDES_BY_USER"
          list_rides_by_user_q user_id
      in
      match result with
      | Ok rows ->
          let mapped =
            List.map
              (fun ( id,
                     user_id,
                     driver_id,
                     pickup_location,
                     dropoff_location,
                     requested_time,
                     status,
                     reason,
                     _created_at ) ->
                ride_row_to_model
                  {
                    id;
                    user_id;
                    driver_id;
                    pickup_location;
                    dropoff_location;
                    requested_time;
                    status;
                    reason;
                    created_at = _created_at;
                  })
              rows
          in
          Lwt.return (Ok mapped)
      | Error (`Query_error _) as err -> Lwt.return err)

let update_ride_status_model ~id ~status_str :
    (string, [> query_error ]) result Lwt.t =
  match string_to_uuid_opt id with
  | None ->
      Lwt.return (Error (`Query_error ("Invalid UUID format for id: " ^ id)))
  | Some id_uuid -> (
      let* result =
        run_find_one_safe ~query_name:"UPDATE_RIDE_STATUS" update_ride_status_q
          (id_uuid, status_str)
      in
      match result with
      | Ok id' -> Lwt.return (Ok (Uuidm.to_string id'))
      | Error (`Query_error _) as err -> Lwt.return err)

let assign_driver_model ~ride_id ~driver_id_opt :
    (string, [> query_error ]) result Lwt.t =
  match
    ( string_to_uuid_opt ride_id,
      Option.map string_to_uuid_opt driver_id_opt |> Option.join )
  with
  | Some ride_id_uuid, driver_id_uuid_opt -> (
      let* result =
        run_find_one_safe ~query_name:"ASSIGN_DRIVER" assign_driver_q
          (ride_id_uuid, driver_id_uuid_opt)
      in
      match result with
      | Ok id' -> Lwt.return (Ok (Uuidm.to_string id'))
      | Error (`Query_error _) as err -> Lwt.return err)
  | _, _ ->
      Lwt.return
        (Error (`Query_error "Invalid ride_id or driver_id UUID format"))

let cancel_ride_model ride_id_str : (string, [> query_error ]) result Lwt.t =
  match string_to_uuid_opt ride_id_str with
  | None ->
      Lwt.return
        (Error
           (`Query_error ("Invalid UUID format for ride_id: " ^ ride_id_str)))
  | Some ride_id -> (
      let* result =
        run_find_one_safe ~query_name:"CANCEL_RIDE" cancel_ride_q ride_id
      in
      match result with
      | Ok id' -> Lwt.return (Ok (Uuidm.to_string id'))
      | Error (`Query_error _) as err -> Lwt.return err)
