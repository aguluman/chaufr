(** OpenTelemetry Configuration for Azure Monitor Integration *)

(** Configuration type for OpenTelemetry *)
type config = {
  service_name : string;
  service_version : string;
  environment : string;
  azure_monitor_connection_string : string option;
  otlp_endpoint : string option;
  enable_console_export : bool;
  sample_rate : float;
}

(** Default configuration *)
let default_config =
  {
    service_name = "chaufr";
    service_version = "1.0.0";
    environment = "development";
    azure_monitor_connection_string = None;
    otlp_endpoint = None;
    enable_console_export = true;
    sample_rate = 1.0;
  }

(** Global telemetry state *)
let telemetry_enabled = ref false

let service_config = ref default_config

(** Parse Azure Monitor connection string to extract ingestion endpoint *)
let parse_azure_connection_string conn_str =
  try
    let parts = String.split_on_char ';' conn_str in
    let find_value prefix =
      List.find_map
        (fun part ->
          if String.starts_with ~prefix part then
            Some
              (String.sub part (String.length prefix)
                 (String.length part - String.length prefix))
          else None)
        parts
    in
    let instrumentation_key = find_value "InstrumentationKey=" in
    let ingestion_endpoint = find_value "IngestionEndpoint=" in
    (instrumentation_key, ingestion_endpoint)
  with _ -> (None, None)

(** Get configuration from environment variables *)
let load_config () =
  let service_name =
    match Sys.getenv_opt "OTEL_SERVICE_NAME" with
    | Some name -> name
    | None -> default_config.service_name
  in
  let service_version =
    match Sys.getenv_opt "OTEL_SERVICE_VERSION" with
    | Some version -> version
    | None -> default_config.service_version
  in
  let environment =
    match Sys.getenv_opt "ENVIRONMENT" with
    | Some env -> env
    | None -> (
        match Sys.getenv_opt "WEBSITE_SITE_NAME" with
        | Some _ -> "production"
        | None -> "development")
  in
  let azure_monitor_connection_string =
    Sys.getenv_opt "APPLICATIONINSIGHTS_CONNECTION_STRING"
  in
  let otlp_endpoint = Sys.getenv_opt "OTEL_EXPORTER_OTLP_ENDPOINT" in
  let enable_console_export =
    match Sys.getenv_opt "OTEL_CONSOLE_EXPORT" with
    | Some "false" -> false
    | Some "0" -> false
    | _ -> true
  in
  let sample_rate =
    match Sys.getenv_opt "OTEL_SAMPLE_RATE" with
    | Some rate -> (
        try float_of_string rate with _ -> default_config.sample_rate)
    | None -> default_config.sample_rate
  in
  {
    service_name;
    service_version;
    environment;
    azure_monitor_connection_string;
    otlp_endpoint;
    enable_console_export;
    sample_rate;
  }

(** Initialize OpenTelemetry with the given configuration *)
let initialize ?(config = None) () =
  let cfg =
    match config with
    | Some c -> c
    | None -> load_config ()
  in
  service_config := cfg;

  Printf.printf
    "[Telemetry] Initializing OpenTelemetry for service: %s (v%s) in %s \
     environment\n"
    cfg.service_name cfg.service_version cfg.environment;

  (* Determine the appropriate endpoint based on environment *)
  let export_endpoint =
    match cfg.environment with
    | "production" | "staging" -> (
        (* Production/Staging: Use Azure Monitor direct OTLP endpoint *)
        match cfg.azure_monitor_connection_string with
        | Some conn_str -> (
            let _, ingestion_endpoint_opt =
              parse_azure_connection_string conn_str
            in
            match ingestion_endpoint_opt with
            | Some endpoint ->
                (* Azure Monitor OTLP endpoint for direct ingestion *)
                let otlp_endpoint = endpoint ^ "/v1/traces" in
                Printf.printf
                  "[Telemetry] Production mode: Using Azure Monitor direct \
                   OTLP endpoint: %s\n"
                  otlp_endpoint;
                Some otlp_endpoint
            | None ->
                Printf.printf
                  "[Telemetry] Warning: Azure Monitor connection string found \
                   but no ingestion endpoint\n";
                Printf.printf
                  "[Telemetry] Falling back to local collector: \
                   http://localhost:4318/v1/traces\n";
                Some "http://localhost:4318/v1/traces")
        | None ->
            Printf.printf
              "[Telemetry] Warning: No Azure Monitor connection string in \
               production mode\n";
            Printf.printf
              "[Telemetry] Falling back to local collector: \
               http://localhost:4318/v1/traces\n";
            Some "http://localhost:4318/v1/traces")
    | _ -> (
        (* Development: Use local OpenTelemetry Collector *)
        match cfg.otlp_endpoint with
        | Some endpoint ->
            Printf.printf
              "[Telemetry] Development mode: Using custom OTLP endpoint: %s\n"
              endpoint;
            Some endpoint
        | None ->
            let default_endpoint = "http://localhost:4318/v1/traces" in
            Printf.printf
              "[Telemetry] Development mode: Using local OpenTelemetry \
               Collector: %s\n"
              default_endpoint;
            Some default_endpoint)
  in

  (match export_endpoint with
  | Some url -> (
      try
        let config = Opentelemetry_client_ocurl.Config.make ~url () in
        (* _backend is Un-used*)
        let _backend = Opentelemetry_client_ocurl.create_backend ~config () in
        telemetry_enabled := true;
        Printf.printf
          "[Telemetry] OpenTelemetry backend configured with endpoint: %s\n" url
      with exn ->
        Printf.printf "[Telemetry] Failed to setup OTLP exporter: %s\n"
          (Printexc.to_string exn);
        Printf.printf "[Telemetry] Continuing with console-only logging\n";
        telemetry_enabled := false)
  | None -> telemetry_enabled := false);

  (match Sys.getenv_opt "WEBSITE_SITE_NAME" with
  | Some site_name ->
      Printf.printf "[Telemetry] Running on Azure App Service: %s\n" site_name;
      Printf.printf "[Telemetry] Cloud Provider: azure\n";
      Printf.printf "[Telemetry] Platform: azure_app_service\n"
  | None -> Printf.printf "[Telemetry] Running in local development\n");

  Printf.printf "[Telemetry] OpenTelemetry initialized successfully\n";
  Lwt.return_ok ()

(** Create a trace span with automatic timing and error handling *)
let with_span ~name ?(attrs = []) f =
  if not !telemetry_enabled then f ()
  else
    let cfg = !service_config in
    Opentelemetry.Trace.with_ ~service_name:cfg.service_name ~attrs name
      (fun scope ->
        Lwt.catch
          (fun () -> f ())
          (fun exn ->
            let event_fn () =
              Opentelemetry.Event.make "exception"
                ~attrs:
                  [
                    ("exception.type", `String (Printexc.to_string exn));
                    ("exception.message", `String (Printexc.to_string exn));
                    ("exception.stacktrace", `String (Printexc.get_backtrace ()));
                  ]
            in
            Opentelemetry.Scope.add_event scope event_fn;
            Lwt.fail exn))

(** Log an event *)
let log_event ~name ?(attrs = []) () =
  if !telemetry_enabled then
    let cfg = !service_config in
    Opentelemetry.Trace.with_ ~service_name:cfg.service_name ~attrs name
      (fun _scope -> Lwt.return_unit)
    |> ignore

(** Sync version of with_span for non-Lwt code *)
let with_span_sync ~name ?(attrs = []) f =
  if not !telemetry_enabled then f ()
  else
    let cfg = !service_config in
    let start_time = Unix.gettimeofday () in
    try
      let result = f () in
      let duration = Unix.gettimeofday () -. start_time in
      let attrs_with_duration =
        attrs @ [ ("duration_ms", `Float (duration *. 1000.0)) ]
      in
      Opentelemetry.Trace.with_ ~service_name:cfg.service_name
        ~attrs:attrs_with_duration name (fun _scope -> Lwt.return_unit)
      |> ignore;
      result
    with exn ->
      let duration = Unix.gettimeofday () -. start_time in
      let attrs_with_err =
        attrs
        @ [
            ("duration_ms", `Float (duration *. 1000.0));
            ("error", `Bool true);
            ("exception.type", `String (Printexc.to_string exn));
          ]
      in
      Opentelemetry.Trace.with_ ~service_name:cfg.service_name
        ~attrs:attrs_with_err name (fun _scope -> Lwt.return_unit)
      |> ignore;
      raise exn

(** Shutdown OpenTelemetry gracefully *)
let shutdown () =
  Printf.printf "[Telemetry] Shutting down OpenTelemetry...\n";
  if !telemetry_enabled then begin
    telemetry_enabled := false;
    Printf.printf "[Telemetry] OpenTelemetry shutdown complete\n"
  end
  else Printf.printf "[Telemetry] OpenTelemetry was not enabled\n";
  Lwt.return_unit

(** Check if OpenTelemetry is initialized *)
let is_initialized () = !telemetry_enabled

(** Get current configuration *)
let get_config () = !service_config
