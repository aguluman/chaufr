open Lwt.Syntax

let create_handler request =
  let log_error msg = Dream.error (fun log -> log "[rides.create] %s" msg) in
  match Util.Session.get_session_info request with
  | None ->
      Dream.json ~status:`Unauthorized
        {|{"success":false,"message":"Authentication required"}|}
  | Some info -> (
      let user_id = info.user_id in
      let* user_result = Services.User_service.get_user_by_id user_id in
      match user_result with
      | Ok (Some user) -> (
          let has_vehicle =
            match user.vehicle_description with
            | Some desc when String.trim desc <> "" -> true
            | _ -> false
          in
          if not has_vehicle then
            Dream.json ~status:`Forbidden
              {|{"success":false,"message":"Vehicle description required to request a ride"}|}
          else
            match%lwt Dream.form request with
            | `Ok fields -> (
                let pickup_location = List.assoc_opt "pickup_location" fields in
                let dropoff_location =
                  List.assoc_opt "dropoff_location" fields
                in
                let requested_time = List.assoc_opt "requested_time" fields in
                let vehicle_notes = List.assoc_opt "vehicle_notes" fields in

                match (pickup_location, dropoff_location, requested_time) with
                | Some pickup, Some dropoff, Some time -> (
                    let* result =
                      Services.Ride_service.create_ride ~user_id ~driver_id:None
                        ~pickup_location:pickup ~dropoff_location:dropoff
                        ~requested_time:time ~reason:None ~vehicle_notes
                    in
                    match result with
                    | Ok ride_id ->
                        Dream.json ~status:`Created
                          (Printf.sprintf
                             {|{"success":true,"message":"Ride request created","ride_id":"%s"}|}
                             ride_id)
                    | Error err ->
                        let err_msg =
                          Database.Queries.string_of_query_error err
                        in
                        log_error err_msg;
                        Dream.json ~status:`Internal_Server_Error
                          (Printf.sprintf {|{"success":false,"message":"%s"}|}
                             err_msg))
                | _ ->
                    Dream.json ~status:`Bad_Request
                      {|{"success":false,"message":"Missing required fields"}|})
            | `Expired _ ->
                Dream.json ~status:`Bad_Request
                  {|{"success":false,"message":"Session expired, please refresh the page"}|}
            | `Wrong_session _ ->
                Dream.json ~status:`Bad_Request
                  {|{"success":false,"message":"Invalid session, please login again"}|}
            | `Invalid_token _ ->
                Dream.json ~status:`Bad_Request
                  {|{"success":false,"message":"Invalid security token"}|}
            | `Missing_token _ ->
                Dream.json ~status:`Bad_Request
                  {|{"success":false,"message":"Security token missing"}|}
            | `Many_tokens _ ->
                Dream.json ~status:`Bad_Request
                  {|{"success":false,"message":"Too many security tokens"}|}
            | `Wrong_content_type ->
                Dream.json ~status:`Bad_Request
                  {|{"success":false,"message":"Invalid content type"}|})
      | _ ->
          Dream.json ~status:`Internal_Server_Error
            {|{"success":false,"message":"Failed to verify user eligibility"}|})

let get_handler request =
  let id = Dream.param request "id" in
  let* result = Services.Ride_service.get_ride_by_id id in
  match result with
  | Ok (Some ride) ->
      Dream.json
        (Yojson.Safe.to_string
           (`Assoc
              [ ("success", `Bool true); ("ride", Models.Ride.to_yojson ride) ]))
  | Ok None ->
      Dream.json ~status:`Not_Found
        {|{"success":false,"message":"Ride not found"}|}
  | Error err ->
      let err_msg = Database.Queries.string_of_query_error err in
      Dream.error (fun log -> log "[rides.get] %s" err_msg);
      Dream.json ~status:`Internal_Server_Error
        (Printf.sprintf {|{"success":false,"message":"%s"}|} err_msg)

let list_handler request =
  match Util.Session.get_session_info request with
  | None ->
      Dream.json ~status:`Unauthorized
        {|{"success":false,"message":"Authentication required"}|}
  | Some info -> (
      let user_id = info.user_id in
      let* result = Services.Ride_service.list_rides_by_user user_id in
      match result with
      | Ok rides ->
          let rides_json = `List (List.map Models.Ride.to_yojson rides) in
          Dream.json
            (Yojson.Safe.to_string
               (`Assoc
                  [
                    ("success", `Bool true);
                    ("count", `Int (List.length rides));
                    ("rides", rides_json);
                  ]))
      | Error err ->
          let err_msg = Database.Queries.string_of_query_error err in
          Dream.error (fun log -> log "[rides.list] %s" err_msg);
          Dream.json ~status:`Internal_Server_Error
            (Printf.sprintf {|{"success":false,"message":"%s"}|} err_msg))

let cancel_handler request =
  let id = Dream.param request "id" in
  let* result = Services.Ride_service.cancel_ride id in
  match result with
  | Ok _ -> Dream.json {|{"success":true,"message":"Ride cancelled"}|}
  | Error err ->
      let err_msg = Database.Queries.string_of_query_error err in
      Dream.error (fun log -> log "[rides.cancel] %s" err_msg);
      Dream.json ~status:`Internal_Server_Error
        (Printf.sprintf {|{"success":false,"message":"%s"}|} err_msg)

let list_pending_handler request =
  (* Parse pagination query params *)
  let page =
    match Dream.query request "page" with
    | Some p -> (
        match int_of_string_opt p with
        | Some n when n > 0 -> n
        | _ -> 1)
    | None -> 1
  in
  let limit =
    match Dream.query request "limit" with
    | Some l -> (
        match int_of_string_opt l with
        | Some n when n > 0 && n <= 50 -> n
        | _ -> 10)
    | None -> 10
  in
  let offset = (page - 1) * limit in
  let* result = Services.Ride_service.list_pending_rides ~limit ~offset () in
  match result with
  | Ok (rides, total) ->
      let total_pages = (total + limit - 1) / limit in
      let has_more = page < total_pages in
      let rides_json = `List (List.map Models.Ride.to_yojson rides) in
      Dream.json
        (Yojson.Safe.to_string
           (`Assoc
              [
                ("success", `Bool true);
                ("count", `Int (List.length rides));
                ("total", `Int total);
                ("page", `Int page);
                ("limit", `Int limit);
                ("total_pages", `Int total_pages);
                ("has_more", `Bool has_more);
                ("rides", rides_json);
              ]))
  | Error err ->
      let err_msg = Database.Queries.string_of_query_error err in
      Dream.error (fun log -> log "[rides.list_pending] %s" err_msg);
      Dream.json ~status:`Internal_Server_Error
        (Printf.sprintf {|{"success":false,"message":"%s"}|} err_msg)

let accept_handler request =
  let ride_id = Dream.param request "id" in
  match Util.Session.get_session_info request with
  | None ->
      Dream.json ~status:`Unauthorized
        {|{"success":false,"message":"Authentication required"}|}
  | Some info -> (
      let user_id = info.user_id in
      (* Check if this user is a driver *)
      let* driver_result =
        Services.Driver_service.get_driver_by_user_id user_id
      in
      match driver_result with
      | Error err ->
          let err_msg = Database.Queries.string_of_query_error err in
          Dream.error (fun log -> log "[rides.accept] %s" err_msg);
          Dream.json ~status:`Internal_Server_Error
            (Printf.sprintf {|{"success":false,"message":"%s"}|} err_msg)
      | Ok None ->
          Dream.json ~status:`Forbidden
            {|{"success":false,"message":"Only registered drivers can accept rides"}|}
      | Ok (Some driver) -> (
          let driver_id =
            match driver.id with
            | Some id -> id
            | None -> ""
          in
          if driver_id = "" then
            Dream.json ~status:`Internal_Server_Error
              {|{"success":false,"message":"Driver ID not found"}|}
          else
            let* result =
              Services.Ride_service.accept_ride ~ride_id ~driver_id
            in
            match result with
            | Ok _ ->
                Dream.json
                  (Printf.sprintf {|{"success":true,"redirect":"%s"}|}
                     "/driver/accepted")
            | Error err ->
                let err_msg = Database.Queries.string_of_query_error err in
                Dream.error (fun log -> log "[rides.accept] %s" err_msg);
                Dream.html ~status:`Internal_Server_Error
                  (Printf.sprintf {|{"success":false,"message":"%s"}|} err_msg))
      )

let list_accepted_handler request =
  match Util.Session.get_session_info request with
  | None ->
      Dream.json ~status:`Unauthorized
        {|{"success":false,"message":"Authentication required"}|}
  | Some info -> (
      let user_id = info.user_id in
      let* driver_result =
        Services.Driver_service.get_driver_by_user_id user_id
      in
      match driver_result with
      | Error err ->
          let err_msg = Database.Queries.string_of_query_error err in
          Dream.error (fun log -> log "[rides.list_accepted] %s" err_msg);
          Dream.json ~status:`Internal_Server_Error
            (Printf.sprintf {|{"success":false,"message":"%s"}|} err_msg)
      | Ok None ->
          Dream.json ~status:`Forbidden
            {|{"success":false,"message":"Only registered drivers can view accepted rides"}|}
      | Ok (Some driver) -> (
          let driver_id =
            match driver.id with
            | Some id -> id
            | None -> ""
          in
          if driver_id = "" then
            Dream.json ~status:`Internal_Server_Error
              {|{"success":false,"message":"Driver ID not found"}|}
          else
            (* Parse pagination params *)
            let page =
              match Dream.query request "page" with
              | Some p -> (
                  match int_of_string_opt p with
                  | Some n when n > 0 -> n
                  | _ -> 1)
              | None -> 1
            in
            let limit =
              match Dream.query request "limit" with
              | Some l -> (
                  match int_of_string_opt l with
                  | Some n when n > 0 && n <= 50 -> n
                  | _ -> 10)
              | None -> 10
            in
            let offset = (page - 1) * limit in
            let* result =
              Services.Ride_service.list_accepted_rides_by_driver driver_id
                ~limit ~offset ()
            in
            match result with
            | Ok (rides, total) ->
                let total_pages = (total + limit - 1) / limit in
                let has_more = page < total_pages in
                let rides_json = `List (List.map Models.Ride.to_yojson rides) in
                Dream.json
                  (Yojson.Safe.to_string
                     (`Assoc
                        [
                          ("success", `Bool true);
                          ("count", `Int (List.length rides));
                          ("total", `Int total);
                          ("page", `Int page);
                          ("limit", `Int limit);
                          ("total_pages", `Int total_pages);
                          ("has_more", `Bool has_more);
                          ("rides", rides_json);
                        ]))
            | Error err ->
                let err_msg = Database.Queries.string_of_query_error err in
                Dream.error (fun log -> log "[rides.list_accepted] %s" err_msg);
                Dream.json ~status:`Internal_Server_Error
                  (Printf.sprintf {|{"success":false,"message":"%s"}|} err_msg))
      )
