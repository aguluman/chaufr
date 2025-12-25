open Lwt.Syntax

let get_handler request =
  match Util.Session.get_session_info request with
  | Some info -> (
      let* user_result = Services.User_service.get_user_by_id info.user_id in
      match user_result with
      | Ok (Some user) ->
          let has_vehicle =
            match user.vehicle_description with
            | Some desc when String.trim desc <> "" -> true
            | _ -> false
          in
          (* Check if user is a registered driver *)
          let* driver_result =
            Services.Driver_service.get_driver_by_user_id info.user_id
          in
          let is_driver =
            match driver_result with
            | Ok (Some _) -> true
            | _ -> false
          in
          Dream.html
            (Pages.Ride_request.render request ~has_vehicle ~is_driver ())
      | _ ->
          let target = Dream.target request in
          Dream.respond ~status:`Found
            ~headers:[ ("Location", "/auth/login?next=" ^ target) ]
            "")
  | None ->
      let target = Dream.target request in
      Dream.respond ~status:`Found
        ~headers:[ ("Location", "/auth/login?next=" ^ target) ]
        ""
