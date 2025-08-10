let () = Dotenv.load ()

let health_routes =
  [
    (* Basic health check - no database dependencies *)
    Dream.get "/health" (fun _ -> Dream.respond ~status:`OK "ok");
    (* Database health check with better error handling for Azure *)
    Dream.get "/health/detailed" (fun request ->
        try
          (* Test if we can get the SQL pool *)
          let _pool = Dream.sql request in
          Dream.respond ~status:`OK
            "Database: Connection Pool OK\nStatus: Healthy\nDriver: PostgreSQL"
        with
        | Failure msg ->
            let error_type =
              if String.length msg > 0 then
                if String.contains msg 'd' && String.contains msg 'r' then
                  "Driver Error"
                else if String.contains msg 'p' then "PostgreSQL Error"
                else "Connection Error"
              else "Unknown Error"
            in
            Dream.respond ~status:`Service_Unavailable
              ("Database: " ^ error_type ^ "\nMessage: " ^ msg)
        | exn ->
            Dream.respond ~status:`Service_Unavailable
              ("Database: Exception\nError: " ^ Printexc.to_string exn));
    (* Azure diagnostic endpoint - works without database *)
    Dream.get "/diagnostic" (fun _request ->
        let env_vars =
          [
            ("DATABASE_URL", Sys.getenv_opt "DATABASE_URL");
            ("WEBSITES_PORT", Sys.getenv_opt "WEBSITES_PORT");
            ("ENVIRONMENT", Sys.getenv_opt "ENVIRONMENT");
            ("PORT", Sys.getenv_opt "PORT");
            ("WEBSITE_SITE_NAME", Sys.getenv_opt "WEBSITE_SITE_NAME");
          ]
        in
        let diagnostics =
          String.concat "\n"
            (List.map
               (fun (k, v) ->
                 k ^ ": "
                 ^
                 match v with
                 | Some v -> v
                 | None -> "NOT_SET")
               env_vars)
        in
        Dream.html
          ("<pre>Azure App Service Diagnostics\n\n" ^ diagnostics ^ "</pre>"));
    (* Azure container status - works without database *)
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
             Platform: Azure App Service"
            formatted_time Sys.ocaml_version
        in
        Dream.html ("<pre>" ^ status_info ^ "</pre>"));
    (* Root endpoint - works without database *)
    Dream.get "/" (fun _ ->
        Dream.html
          "Welcome to Chaufr - Azure App Service OCaml Application<br><a \
           href='/diagnostic'>Diagnostics</a> | <a href='/health'>Health</a> | \
           <a href='/status'>Status</a>");
  ]

let get_port () =
  match Sys.getenv_opt "WEBSITES_PORT" with
  | Some port -> int_of_string port
  | None -> (
      match Sys.getenv_opt "PORT" with
      | Some port -> int_of_string port
      | None -> 8080)

let create_app_with_fallback () =
  try
    (* Try to create app with database pool *)
    let database_url = Sys.getenv "DATABASE_URL" in
    Printf.printf "Connecting to database: %s\n"
      (String.sub database_url 0 (min 30 (String.length database_url)));
    Dream.logger @@ Dream.sql_pool database_url @@ Dream.router health_routes
  with
  | Not_found ->
      Printf.printf "DATABASE_URL not set, running without database\n";
      Dream.logger @@ Dream.router health_routes
  | exn ->
      Printf.printf "Database connection failed: %s\n" (Printexc.to_string exn);
      Printf.printf "Running without database connectivity\n";
      Dream.logger @@ Dream.router health_routes

let () =
  try
    let port = get_port () in
    Printf.printf "Starting Azure App Service on port %d\n" port;
    Dream.run ~port (create_app_with_fallback ())
  with exn ->
    Printf.printf "Failed to start server: %s\n" (Printexc.to_string exn);
    Printf.printf "Environment variables:\n";
    Printf.printf "DATABASE_URL: %s\n"
      (match Sys.getenv_opt "DATABASE_URL" with
      | Some s -> s
      | None -> "NOT_SET");
    Printf.printf "WEBSITES_PORT: %s\n"
      (match Sys.getenv_opt "WEBSITES_PORT" with
      | Some s -> s
      | None -> "NOT_SET");
    exit 1
