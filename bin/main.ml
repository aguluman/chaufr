(* Initialize the RNG for mirage-crypto BEFORE anything else *)
let () = Mirage_crypto_rng_unix.use_default ()
let () = Dotenv.load ()

(* Import the database connection module *)
module Connection = Database.Connection

(* Import telemetry modules *)
module Telemetry = Config.Telemetry
module Telemetry_middleware = Config.Telemetry_middleware

(* Helper function to mask sensitive information *)
let mask_database_url url =
  try
    let protocol_end = String.index url '@' in
    let colon_pos = String.rindex_from url protocol_end ':' in
    let masked_part = String.sub url 0 (colon_pos + 1) ^ "***@" in
    let remaining =
      String.sub url (protocol_end + 1) (String.length url - protocol_end - 1)
    in
    masked_part ^ remaining
  with
  | Not_found -> "postgresql://***:***@***"
  | Invalid_argument _ -> "postgresql://***:***@***"

let health_routes =
  [
    Dream.get "/health" (fun _ -> Dream.respond ~status:`OK "ok");
    Dream.get "/health/detailed" (fun _request ->
        (* Use the new health check from Connection module *)
        let open Lwt.Syntax in
        let* health_result = Connection.get_health_status () in
        match health_result with
        | Ok status -> Dream.respond ~status:`OK status
        | Error err ->
            let error_msg = Connection.error_to_string err in
            Dream.respond ~status:`Service_Unavailable
              ("Database Health Check Failed\n" ^ error_msg));
    Dream.get "/diagnostic" (fun _request ->
        let env_vars =
          [
            ( "DATABASE_URL",
              match Sys.getenv_opt "DATABASE_URL" with
              | Some url -> Some (mask_database_url url)
              | None -> None );
            ("PORT", Sys.getenv_opt "PORT");
            ("POSTGRESQL_ADDON_HOST", Sys.getenv_opt "POSTGRESQL_ADDON_HOST");
            ("POSTGRESQL_ADDON_PORT", Sys.getenv_opt "POSTGRESQL_ADDON_PORT");
            ("POSTGRESQL_ADDON_DB", Sys.getenv_opt "POSTGRESQL_ADDON_DB");
            ("POSTGRESQL_ADDON_USER", Sys.getenv_opt "POSTGRESQL_ADDON_USER");
            ( "POSTGRESQL_ADDON_CONNECTION_POOL",
              Sys.getenv_opt "POSTGRESQL_ADDON_CONNECTION_POOL" );
            ("LOG_LEVEL", Sys.getenv_opt "LOG_LEVEL");
            ("ENVIRONMENT", Sys.getenv_opt "ENVIRONMENT");
            ("WEBSITE_SITE_NAME", Sys.getenv_opt "WEBSITE_SITE_NAME");
            ("WEBSITES_PORT", Sys.getenv_opt "WEBSITES_PORT");
          ]
        in
        let diagnostics =
          String.concat "\n"
            (List.map
               (fun (k, v) -> k ^ ": " ^ Option.value ~default:"NOT_SET" v)
               env_vars)
        in
        Dream.html
          ("<pre>Azure App Service Diagnostics (Secured)\n\n" ^ diagnostics
         ^ "</pre>"));
    Dream.get "/status" (fun _request ->
        let tm = Unix.localtime (Unix.time ()) in
        let formatted_time =
          Printf.sprintf "%04d-%02d-%02d %02d:%02d:%02d" (tm.tm_year + 1900)
            (tm.tm_mon + 1) tm.tm_mday tm.tm_hour tm.tm_min tm.tm_sec
        in
        let status_info =
          Printf.sprintf
            "Container Status: Running\n\
             Timestamp: %s\n\
             OCaml Version: %s\n\
             Platform: Azure App Service\n\
             Region: UK South"
            formatted_time Sys.ocaml_version
        in
        Dream.html ("<pre>" ^ status_info ^ "</pre>"));
    Dream.get "/" (fun _ ->
        Dream.html
          "Welcome to Chaufr - Azure App Service OCaml Application<br><a \
           href='/diagnostic'>Diagnostics</a> | <a href='/health'>Health</a> | \
           <a href='/status'>Status</a>");
  ]

let get_interface () =
  match Sys.getenv_opt "INTERFACE" with
  | Some interface -> interface
  | None -> (
      match Sys.getenv_opt "WEBSITE_SITE_NAME" with
      | Some _ -> "0.0.0.0" (* Azure App Service *)
      | None -> "127.0.0.1" (* Local development *))

let get_port () =
  match Sys.getenv_opt "PORT" with
  | Some port -> int_of_string port
  | None -> 8080

let get_session_secret () =
  match Sys.getenv_opt "SESSION_SECRET" with
  | Some secret when String.length secret >= 32 -> secret
  | Some _ ->
      Printf.eprintf
        "Error: SESSION_SECRET is set but too short (minimum 32 characters).\n";
      exit 1
  | None ->
      Printf.eprintf
        "Error: SESSION_SECRET is not set. Please configure it in your \
         environment.\n";
      exit 1

let create_app_with_db () =
  Dream.logger
  @@ Dream.set_secret (get_session_secret ())
  @@ Dream.cookie_sessions @@ Telemetry_middleware.telemetry_middleware
  @@ Dream.router (Server.Router.routes @ health_routes)

let () =
  let open Lwt.Syntax in
  (* Run DB and telemetry initialization inside Lwt *)
  let init_result =
    Lwt_main.run
      (let* telemetry_result = Telemetry.initialize () in
       match telemetry_result with
       | Error _err ->
           Printf.printf
             "Warning: Failed to initialize telemetry, continuing without it\n";
           Connection.init ()
       | Ok () ->
           Printf.printf "Telemetry initialized successfully\n";
           Connection.init ())
  in
  match init_result with
  | Error err ->
      Printf.printf "Failed to initialize database: %s\n"
        (Connection.error_to_string err);
      Printf.printf "Starting server without database connection\n";
      let interface = get_interface () in
      let port = get_port () in
      Printf.printf "Starting server on %s:%d\n" interface port;
      Dream.run ~interface ~port (create_app_with_db ())
  | Ok () -> (
      try
        let interface = get_interface () in
        let port = get_port () in
        Printf.printf "Starting server with database on %s:%d\n" interface port;
        (* Setup graceful shutdown *)
        Sys.(
          set_signal sigterm
            (Signal_handle
               (fun _ ->
                 Printf.printf "Received SIGTERM, shutting down gracefully...\n";
                 Lwt.async (fun () ->
                     let* () = Telemetry.shutdown () in
                     Connection.close ()))));
        Dream.run ~interface ~port (create_app_with_db ())
      with exn ->
        Printf.printf "Failed to start server: %s\n" (Printexc.to_string exn);
        (* Ensure resources are closed before exiting *)
        let () =
          Lwt_main.run
            (let* () = Telemetry.shutdown () in
             Connection.close ())
        in
        exit 1)
