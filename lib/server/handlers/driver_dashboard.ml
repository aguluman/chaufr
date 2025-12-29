open Lwt.Syntax

let get_handler request =
  match Util.Session.get_session_info request with
  | None ->
      let target = Dream.target request in
      Dream.respond ~status:`Found
        ~headers:[ ("Location", "/auth/login?next=" ^ target) ]
        ""
  | Some info -> (
      let user_id = info.user_id in
      (* Check if this user is a registered driver *)
      let* driver_result =
        Services.Driver_service.get_driver_by_user_id user_id
      in
      match driver_result with
      | Error err ->
          Dream.error (fun log ->
              log "[driver_dashboard] query failed: %s"
                (Database.Queries.string_of_query_error err));
          Dream.html ~status:`Internal_Server_Error
            "Error loading driver dashboard"
      | Ok None ->
          (* User is not a driver, redirect to driver signup *)
          Dream.respond ~status:`Found
            ~headers:[ ("Location", "/signup/driver") ]
            ""
      | Ok (Some driver) ->
          let driver_name =
            Printf.sprintf "%s %s" driver.first_name driver.last_name
          in
          let driver_id =
            match driver.id with
            | Some id -> id
            | None -> ""
          in
          let* accepted_result =
            if driver_id = "" then Lwt.return (Ok ([], 0))
            else
              Services.Ride_service.list_accepted_rides_by_driver driver_id
                ~limit:1 ~offset:0 ()
          in
          let accepted_count =
            match accepted_result with
            | Ok (_rides, total) -> total
            | Error _ -> 0
          in
          Dream.html
            (Pages.Driver_dashboard.render request ~driver_name ~accepted_count
               ()))
