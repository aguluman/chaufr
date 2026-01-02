(** Handlers for driver profile completion (requires authentication) *)

let get_handler request =
  match Util.Session.get_user_id request with
  | None ->
      let target = Dream.target request in
      Dream.respond ~status:`Found
        ~headers:[ ("Location", "/auth/login?next=" ^ target) ]
        ""
  | Some uid -> (
      match%lwt Services.User_service.get_user_by_id uid with
      | Ok (Some user) ->
          Dream.html
            (Pages.Driver_profile.render request
               ~first_name:user.Models.User.first_name
               ~last_name:user.Models.User.last_name ())
      | Ok None ->
          Dream.respond ~status:`Found
            ~headers:[ ("Location", "/auth/login") ]
            ""
      | Error err ->
          Dream.error (fun log ->
              log "Driver profile GET: user lookup failed: %s"
                (Database.Queries.string_of_query_error err));
          Dream.respond ~status:`Internal_Server_Error "Internal error")

let post_handler request =
  match Util.Session.get_user_id request with
  | None ->
      let target = Dream.target request in
      Dream.respond ~status:`Found
        ~headers:[ ("Location", "/auth/login?next=" ^ target) ]
        ""
  | Some uid -> (
      match%lwt Dream.form request with
      | `Ok fields -> (
          let license = List.assoc_opt "drivers_license_number" fields in
          let exp = List.assoc_opt "experience_years" fields in
          let location = List.assoc_opt "location" fields in
          match (license, exp, location) with
          | Some lic, Some exp_s, Some loc
            when String.trim lic <> ""
                 && String.trim exp_s <> ""
                 && String.trim loc <> "" -> (
              let experience_years_parsed =
                try Some (int_of_string exp_s) with _ -> None
              in
              match experience_years_parsed with
              | None ->
                  Dream.html
                    (Pages.Driver_profile.render request
                       ?error:(Some "Invalid experience years") ())
              | Some years -> (
                  (* Get user names to pass to create_driver *)
                  match%lwt
                    Services.User_service.get_user_by_id uid
                  with
                  | Ok (Some user) -> (
                      match%lwt
                        Services.Driver_service.create_driver
                          ~user_id:(Some uid)
                          ~first_name:user.Models.User.first_name
                          ~last_name:user.Models.User.last_name
                          ~license_number:lic ~experience_years:years
                          ~location:loc ~verified:false
                      with
                      | Ok _driver_id ->
                          Dream.respond ~status:`Found
                            ~headers:[ ("Location", "/driver/dashboard") ]
                            ""
                      | Error e ->
                          Dream.html
                            (Pages.Driver_profile.render request
                               ?error:
                                 (Some
                                    (Database.Queries.string_of_query_error e))
                               ~first_name:user.Models.User.first_name
                               ~last_name:user.Models.User.last_name ()))
                  | Ok None ->
                      Dream.respond ~status:`Found
                        ~headers:[ ("Location", "/auth/login") ]
                        ""
                  | Error _e ->
                      Dream.html
                        (* FIX 3: Passed request here *)
                        (Pages.Driver_profile.render request
                           ?error:(Some "User lookup failed") ())))
          | _ ->
              Dream.html
                (Pages.Driver_profile.render request
                   ?error:(Some "Please complete all required fields") ()))
      | _ ->
          Dream.html
            (Pages.Driver_profile.render request
               ?error:(Some "Invalid form data") ()))
