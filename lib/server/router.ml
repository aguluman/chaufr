(* Router - Connects frontend pages to backend handlers *)

(* Allow overriding static directory at runtime via STATIC_DIR env var.
   If not set, fall back to the source-tree path used in development. *)
let static_dir =
  match Sys.getenv_opt "STATIC_DIR" with
  | Some p -> p
  | None -> "static"

let strict_rate_limit = Util.Rate_limit.create_middleware ~max_requests:20 ()

let routes =
  [
    (* Static assets *)
    Dream.get "/static/**" (Dream.static static_dir);
    (* Public pages *)
    Dream.get "/" (fun _ -> Dream.html (Pages.Home.render ()));
    (* Auth pages - GET requests show the forms *)
    Dream.get "/auth/login" (fun request ->
        let error_msg = Dream.query request "error" in
        let next_q = Dream.query request "next" in
        Dream.html (Pages.Login.render ?error:error_msg ?next:next_q ()));
    Dream.get "/auth/signup" (fun request ->
        let error_msg = Dream.query request "error" in
        let next_q = Dream.query request "next" in
        Dream.html (Pages.Signup.render ?error:error_msg ?next:next_q ()));
    (* Passkey test page *)
    Dream.get "/auth/passkey-test" (fun request ->
        let error_msg = Dream.query request "error" in
        Dream.html (Pages.Passkey_test.render ?error:error_msg ()));
    (* Auth API - POST requests go to your handlers/auth.ml *)
    Dream.post "/auth/login" (strict_rate_limit Handlers.Auth.login_handler);
    Dream.post "/auth/signup" (strict_rate_limit Handlers.Auth.signup_handler);
    (* Logout - accept both GET and POST for convenience *)
    Dream.get "/auth/logout" (strict_rate_limit Handlers.Auth.logout_handler);
    Dream.post "/auth/logout" (strict_rate_limit Handlers.Auth.logout_handler);
    (* WebAuthn API - Your existing handlers *)
    Dream.post "/auth/webauthn/register/start"
      (strict_rate_limit Handlers.Auth.webauthn_register_start_handler);
    Dream.post "/auth/webauthn/register/finish"
      (strict_rate_limit Handlers.Auth.webauthn_register_finish_handler);
    Dream.get "/auth/webauthn/authenticate/start"
      (strict_rate_limit Handlers.Auth.webauthn_authenticate_start_handler);
    Dream.post "/auth/webauthn/authenticate/finish"
      (strict_rate_limit Handlers.Auth.webauthn_authenticate_finish_handler);
    (* Passkey management *)
    Dream.get "/api/passkeys"
      (strict_rate_limit Handlers.Auth.list_passkeys_handler);
    Dream.delete "/api/passkeys/:id"
      (strict_rate_limit Handlers.Auth.delete_passkey_handler);
    (* Session status *)
    Dream.get "/api/session"
      (strict_rate_limit Handlers.Auth.session_status_handler);
    Dream.get "/dashboard" (fun _ -> Dream.html "Dashboard coming soon");
    Dream.get "/request" (fun request ->
        (* If user authenticated, render the request page;
         otherwise redirect to login with next param *)
        match Util.Session.get_session_info request with
        | Some _info -> Dream.html (Pages.Request.render ())
        | None ->
            let target = Dream.target request in
            Dream.respond ~status:`Found
              ~headers:[ ("Location", "/auth/login?next=" ^ target) ]
              "");
    (* Driver onboarding flow *)
    Dream.get "/drivers" (fun _ -> Dream.html (Pages.Drivers.render ()));
    Dream.get "/signup/driver"
      (strict_rate_limit Handlers.Driver_profile.get_handler);
    Dream.post "/signup/driver"
      (strict_rate_limit Handlers.Driver_profile.post_handler);
    (* Drivers API *)
    Dream.get "/api/drivers" (strict_rate_limit Handlers.Drivers.list_handler);
    Dream.get "/api/drivers/search"
      (strict_rate_limit Handlers.Drivers.search_handler);
    (* TODO: API endpoints - implement handlers *)
    (* Dream.post "/api/rides" Handlers.Rides.create_handler; *)
    (* Dream.get "/api/rides" Handlers.Rides.list_handler; *)
  ]
