(* Router - Connects frontend pages to backend handlers *)

let static_dir =
  match Sys.getenv_opt "STATIC_DIR" with
  | Some p -> p
  | None -> "static"

(* Rate limit: 20 req/window for sensitive endpoints *)
let strict_rate_limit = Util.Rate_limit.create_middleware ~max_requests:100 ()

let routes =
  [
    (* ── Static ─────────────────────────────────────────── *)
    Dream.get "/static/**" (Dream.static static_dir);

    (* ── Public Pages ───────────────────────────────────── *)
    Dream.get "/" Handlers.Home.get_handler;
    Dream.get "/drivers" Handlers.Drivers.get_handler;
    Dream.get "/request" (strict_rate_limit Handlers.Ride_request.get_handler);

    (* ── Auth (pages + API) ─────────────────────────────── *)
    Dream.get  "/auth/login"  Handlers.Auth.login_page_handler;
    Dream.get  "/auth/signup" Handlers.Auth.signup_page_handler;
    Dream.post "/auth/login"  (strict_rate_limit Handlers.Auth.login_handler);
    Dream.post "/auth/signup" (strict_rate_limit Handlers.Auth.signup_handler);
    Dream.get  "/auth/logout" (strict_rate_limit Handlers.Auth.logout_handler);
    Dream.post "/auth/logout" (strict_rate_limit Handlers.Auth.logout_handler);

    (* ── Session API ────────────────────────────────────── *)
    Dream.get "/api/session" (strict_rate_limit Handlers.Auth.session_status_handler);

    (* ── Driver Onboarding ──────────────────────────────── *)
    Dream.get  "/signup/driver" (strict_rate_limit Handlers.Driver_profile.get_handler);
    Dream.post "/signup/driver" (strict_rate_limit Handlers.Driver_profile.post_handler);
    Dream.get  "/driver/dashboard" (strict_rate_limit Handlers.Driver_dashboard.get_handler);
    Dream.get "/driver/accepted" (strict_rate_limit Handlers.Driver_accepted.get_handler);

    (* ── Drivers API ────────────────────────────────────── *)
    Dream.get "/api/drivers" (strict_rate_limit Handlers.Drivers_api.list_handler);
    Dream.get "/api/drivers/search" (strict_rate_limit Handlers.Drivers_api.search_handler);

    (* ── Rides API ──────────────────────────────────────── *)
    (* Order matters: /pending before /:id to avoid param capture *)
    Dream.post "/api/rides" (strict_rate_limit Handlers.Rides.create_handler);
    Dream.get  "/api/rides" (strict_rate_limit Handlers.Rides.list_handler);
    Dream.get  "/api/rides/pending" (strict_rate_limit Handlers.Rides.list_pending_handler);
    Dream.get  "/api/rides/accepted" (strict_rate_limit Handlers.Rides.list_accepted_handler);
    Dream.get  "/api/rides/:id" (strict_rate_limit Handlers.Rides.get_handler);
    Dream.post "/api/rides/:id/cancel" (strict_rate_limit Handlers.Rides.cancel_handler);
    Dream.post "/api/rides/:id/accept" (strict_rate_limit Handlers.Rides.accept_handler);
  ]
