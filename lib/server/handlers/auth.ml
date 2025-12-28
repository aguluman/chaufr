(** Login page handler - renders the login form *)
let login_page_handler request =
  let error_msg = Dream.query request "error" in
  let next_q = Dream.query request "next" in
  Dream.html (Pages.Login.render request ?error:error_msg ?next:next_q ())

(** Signup page handler - renders the signup form *)
let signup_page_handler request =
  let error_msg = Dream.query request "error" in
  let next_q = Dream.query request "next" in
  Dream.html (Pages.Signup.render request ?error:error_msg ?next:next_q ())

(** Signup handler - create user, password, session; branch to driver flow if
    selected *)
let signup_handler request =
  let log_error msg = Dream.error (fun log -> log "[signup] %s" msg) in
  let log_warning msg = Dream.warning (fun log -> log "[signup] %s" msg) in

  try%lwt
    match%lwt Dream.form request with
    | `Ok fields -> (
        let first_name = List.assoc_opt "first_name" fields in
        let last_name = List.assoc_opt "last_name" fields in
        let email = List.assoc_opt "email" fields in
        let password = List.assoc_opt "password" fields in
        let phone = List.assoc_opt "phone" fields in
        let vehicle_description = List.assoc_opt "vehicle_description" fields in
        let role = List.assoc_opt "role" fields in
        let is_driver = List.assoc_opt "is_driver" fields in

        match (first_name, last_name, email, password, phone) with
        | Some fn, Some ln, Some e, Some p, Some phn -> (
            let vehicle_description_opt =
              match vehicle_description with
              | Some s when String.trim s = "" -> None
              | v -> v
            in

            let%lwt user_result =
              Services.User_service.create_user ~first_name:fn ~last_name:ln
                ~email:e ~phone:phn ~vehicle_description:vehicle_description_opt
            in
            match user_result with
            | Ok user_id -> (
                let%lwt pass_result =
                  Services.Password_service.create_password ~owner_id:user_id
                    ~owner_type:"user" ~plain_password:p
                in

                match pass_result with
                | Ok _ -> (
                    let%lwt session_result =
                      Util.Session.create_session request user_id
                    in

                    match session_result with
                    | Ok _session_info -> (
                        Dream.info (fun log ->
                            log
                              "[signup] User created successfully: user_id=%s \n\
                              \                               email=%s"
                              user_id e);
                        (* Determine if this is a driver onboarding flow *)
                        let role_is_driver =
                          match role with
                          | Some r ->
                              String.lowercase_ascii (String.trim r) = "driver"
                          | None -> false
                        in
                        let is_driver_flag =
                          match is_driver with
                          | Some v ->
                              let v' = String.lowercase_ascii (String.trim v) in
                              v' = "true" || v' = "1" || v' = "on" || v' = "yes"
                          | None -> false
                        in
                        (* Driver flow: explicitly selected by role/is_driver. *)
                        let driver_flow = role_is_driver || is_driver_flag in
                        if driver_flow then
                          (* Always route driver to complete driver profile *)
                          Dream.respond ~status:`Found
                            ~headers:[ ("Location", "/signup/driver") ]
                            ""
                        else
                          (* If the signup form included a `next` field, redirect there; otherwise return JSON. *)
                          let next_opt = List.assoc_opt "next" fields in
                          match next_opt with
                          | Some _next ->
                              Dream.respond ~status:`Found
                                ~headers:[ ("Location", "/") ]
                                ""
                          | None ->
                              Dream.json ~status:`Created
                                (Printf.sprintf
                                   {|{"success":true,"message":"User created and logged in","user_id":"%s"}|}
                                   user_id))
                    | Error err ->
                        log_error
                          (Printf.sprintf
                             "Session creation failed for user_id=%s: %s"
                             user_id err);
                        Dream.json ~status:`Internal_Server_Error
                          {|{"success":false,"message":"Failed to create session"}|}
                    )
                | Error err ->
                    log_error
                      (Printf.sprintf
                         "Password creation failed for user_id=%s: %s" user_id
                         (Database.Queries.string_of_query_error err));
                    Dream.json ~status:`Internal_Server_Error
                      {|{"success":false,"message":"Failed to create password"}|}
                )
            | Error err ->
                log_warning
                  (Printf.sprintf "User creation failed for email=%s: %s" e
                     (Database.Queries.string_of_query_error err));
                Dream.json ~status:`Bad_Request
                  {|{"success":false,"message":"Failed to create user"}|})
        | _ ->
            log_warning "Missing required fields in signup request";
            Dream.json ~status:`Bad_Request
              {|{"success":false,"message":"Missing required fields"}|})
    | _ ->
        log_warning "Invalid form data in signup request";
        Dream.json ~status:`Bad_Request
          {|{"success":false,"message":"Invalid form data"}|}
  with exn ->
    let backtrace = Printexc.get_backtrace () in
    log_error
      (Printf.sprintf "Unexpected error: %s\n%s" (Printexc.to_string exn)
         backtrace);
    Dream.json ~status:`Internal_Server_Error
      {|{"success":false,"message":"Internal server error"}|}

(** Login handler - password authentication *)
let login_handler request =
  let log_error msg = Dream.error (fun log -> log "[login] %s" msg) in
  let log_warning msg = Dream.warning (fun log -> log "[login] %s" msg) in

  try%lwt
    match%lwt Dream.form request with
    | `Ok fields -> (
        let email = List.assoc_opt "email" fields in
        let password = List.assoc_opt "password" fields in

        match (email, password) with
        | Some e, Some p -> (
            let%lwt user_result = Services.User_service.get_user_by_email e in

            match user_result with
            | Ok (Some user) -> (
                match user.Models.User.id with
                | None ->
                    log_error
                      (Printf.sprintf "User found but ID missing for email=%s" e);
                    Dream.json ~status:`Internal_Server_Error
                      {|{"success":false,"message":"User ID missing"}|}
                | Some user_id -> (
                    let%lwt auth_result =
                      Services.Password_service.authenticate_by_owner
                        ~owner_id:user_id ~owner_type:"user" ~plain_password:p
                    in

                    match auth_result with
                    | Ok _password_id -> (
                        let%lwt session_result =
                          Util.Session.create_session request user_id
                        in

                        match session_result with
                        | Ok _session_info -> (
                            Dream.info (fun log ->
                                log
                                  "[login] Successful login: user_id=%s \n\
                                  \                                   email=%s"
                                  user_id e);
                            let%lwt driver_result =
                              Services.Driver_service.get_driver_by_user_id
                                user_id
                            in
                            let is_driver =
                              match driver_result with
                              | Ok (Some _) -> true
                              | _ -> false
                            in
                            let next_opt = List.assoc_opt "next" fields in
                            match next_opt with
                            | Some next when next <> "" ->
                                Dream.redirect request next
                            | _ ->
                                if is_driver then
                                  Dream.redirect request "/driver/dashboard"
                                else Dream.redirect request "/request")
                        | Error err ->
                            log_error
                              (Printf.sprintf
                                 "Session creation failed for user_id=%s: %s"
                                 user_id err);
                            Dream.json ~status:`Internal_Server_Error
                              {|{"success":false,"message":"Failed to create session"}|}
                        )
                    | Error `Invalid_credentials ->
                        log_warning
                          (Printf.sprintf "Invalid credentials for email=%s" e);
                        Dream.json ~status:`Unauthorized
                          {|{"success":false,"message":"Invalid credentials"}|}
                    | Error `Not_found ->
                        log_warning
                          (Printf.sprintf "Password not found for email=%s" e);
                        Dream.json ~status:`Unauthorized
                          {|{"success":false,"message":"Invalid credentials"}|})
                )
            | Ok None ->
                log_warning (Printf.sprintf "User not found for email=%s" e);
                Dream.json ~status:`Unauthorized
                  {|{"success":false,"message":"Invalid credentials"}|}
            | Error err ->
                log_error
                  (Printf.sprintf "User lookup error for email=%s: %s" e
                     (Database.Queries.string_of_query_error err));
                Dream.json ~status:`Internal_Server_Error
                  {|{"success":false,"message":"User lookup error"}|})
        | _ ->
            log_warning "Missing email or password in login request";
            Dream.json ~status:`Bad_Request
              {|{"success":false,"message":"Missing email or password"}|})
    | _ ->
        log_warning "Invalid form data in login request";
        Dream.json ~status:`Bad_Request
          {|{"success":false,"message":"Invalid form data"}|}
  with exn ->
    let backtrace = Printexc.get_backtrace () in
    log_error
      (Printf.sprintf "Unexpected error: %s\n%s" (Printexc.to_string exn)
         backtrace);
    Dream.json ~status:`Internal_Server_Error
      {|{"success":false,"message":"Internal server error"}|}

(** Logout handler - invalidates session and redirects to home *)
let logout_handler request =
  let user_id =
    match Util.Session.get_session_info request with
    | Some info -> Some info.user_id
    | None -> None
  in

  let%lwt () = Util.Session.invalidate_session request in

  (match user_id with
  | Some id ->
      Dream.info (fun log -> log "[logout] User logged out: user_id=%s" id)
  | None ->
      Dream.info (fun log ->
          log "[logout] Logout attempt without active session"));

  (* Redirect to home page *)
  Dream.redirect request "/"

(** Session status handler - checks if user is authenticated *)
let session_status_handler request =
  match Util.Session.get_session_info request with
  | Some info ->
      let age =
        Util.Session.get_session_age request |> Option.value ~default:0.0
      in
      let idle =
        Util.Session.get_session_idle_time request |> Option.value ~default:0.0
      in
      Dream.html
        (Printf.sprintf
           {|{"authenticated":true,"user_id":"%s","session_age":%.0f,"idle_time":%.0f}|}
           info.user_id age idle)
  | None -> Dream.json {|{"authenticated":false}|}
