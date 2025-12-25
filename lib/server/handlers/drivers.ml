open Lwt.Syntax

let get_handler request =
  match Util.Session.get_session_info request with
  | None ->
      (* Not authenticated *)
      Dream.html (Pages.Drivers.render ~is_auth:false ~is_driver:false ())
  | Some info ->
      (* Check if user is a registered driver *)
      let* driver_result =
        Services.Driver_service.get_driver_by_user_id info.user_id
      in
      let is_driver =
        match driver_result with
        | Ok (Some _) -> true
        | _ -> false
      in
      Dream.html (Pages.Drivers.render ~is_auth:true ~is_driver ())
