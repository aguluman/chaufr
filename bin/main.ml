let () = Dotenv.load ()

let health_routes =
  [
    Dream.get "/health" (fun _ -> Dream.respond ~status:`OK "ok");
    Dream.get "/health/detailed" (fun request ->
        try
          let _pool = Dream.sql request in
          Dream.respond ~status:`OK
            "Database: Connection Pool OK\nStatus: Healthy\nDriver: PostgreSQL"
        with
        | Failure msg ->
            let error_type =
              if msg <> "" then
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
    Dream.get "/diagnostic" (fun _request ->
        let env_vars =
          [
            ("DATABASE_URL", Sys.getenv_opt "DATABASE_URL");
            ("PORT", Sys.getenv_opt "PORT");
            ("ENVIRONMENT", Sys.getenv_opt "ENVIRONMENT");
            ("WEBSITE_SITE_NAME", Sys.getenv_opt "WEBSITE_SITE_NAME");
          ]
        in
        let diagnostics =
          String.concat "\n"
            (List.map
               (fun (k, v) -> k ^ ": " ^ Option.value ~default:"NOT_SET" v)
               env_vars)
        in
        Dream.html
          ("<pre>Azure App Service Diagnostics\n\n" ^ diagnostics ^ "</pre>"));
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
    Dream.get "/" (fun _ ->
        Dream.html
          "Welcome to Chaufr - Azure App Service OCaml Application<br><a \
           href='/diagnostic'>Diagnostics</a> | <a href='/health'>Health</a> | \
           <a href='/status'>Status</a>");
  ]

let get_port () =
  match Sys.getenv_opt "PORT" with
  | Some port -> int_of_string port
  | None -> 8080

let create_app_with_fallback () =
  match Sys.getenv_opt "DATABASE_URL" with
  | Some database_url -> (
      Printf.printf "Connecting to database: %s\n"
        (String.sub database_url 0 (min 30 (String.length database_url)));
      try
        Dream.logger
        @@ Dream.sql_pool database_url
        @@ Dream.router health_routes
      with exn ->
        Printf.printf "Database connection failed: %s\n"
          (Printexc.to_string exn);
        Dream.logger @@ Dream.router health_routes)
  | None ->
      Printf.printf "DATABASE_URL not set, running without database\n";
      Dream.logger @@ Dream.router health_routes

let () =
  try
    let port = get_port () in
    Printf.printf "Starting Azure App Service on 0.0.0.0:%d\n" port;
    Dream.run ~interface:"0.0.0.0" ~port (create_app_with_fallback ())
  with exn ->
    Printf.printf "Failed to start server: %s\n" (Printexc.to_string exn);
    exit 1
