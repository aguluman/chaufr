type config = {
  service_name : string;
  service_version : string;
  environment : string;
  otlp_endpoint : string option;
  sample_rate : float;
}

let default_config =
  {
    service_name = "chaufr";
    service_version = "2.0.0";
    environment = "production_with_telemetry";
    otlp_endpoint = None;
    sample_rate = 1.0;
  }

let telemetry_enabled = ref false
let service_config = ref default_config

let load_config () =
  let service_name =
    Option.value
      (Sys.getenv_opt "OTEL_SERVICE_NAME")
      ~default:default_config.service_name
  in
  let service_version =
    Option.value
      (Sys.getenv_opt "OTEL_SERVICE_VERSION")
      ~default:default_config.service_version
  in
  let environment =
    Option.value
      (Sys.getenv_opt "ENVIRONMENT")
      ~default:default_config.environment
  in
  let otlp_endpoint = Sys.getenv_opt "OTEL_EXPORTER_OTLP_ENDPOINT" in
  let sample_rate =
    match Sys.getenv_opt "OTEL_SAMPLE_RATE" with
    | Some rate -> (
        try float_of_string rate with _ -> default_config.sample_rate)
    | None -> default_config.sample_rate
  in
  { service_name; service_version; environment; otlp_endpoint; sample_rate }

let initialize ?(config = None) () =
  let cfg = Option.value config ~default:(load_config ()) in
  service_config := cfg;

  Printf.printf "[Telemetry] Initializing for service: %s (v%s) [%s]\n"
    cfg.service_name cfg.service_version cfg.environment;

  if cfg.environment = "development" || cfg.environment = "production" then begin
    Printf.printf
      "[Telemetry] Exporter disabled for environment '%s'. Relying on Dream \
       logs.\n"
      cfg.environment;
    telemetry_enabled := false;
    Lwt.return_ok ()
  end
  else begin
    (* We only reach here if ENVIRONMENT="production_with_telemetry" or similar *)
    let export_endpoint =
      match cfg.otlp_endpoint with
      | Some endpoint ->
          Printf.printf "[Telemetry] Using custom OTLP endpoint: %s\n" endpoint;
          Some endpoint
      | None ->
          let default_endpoint = "http://localhost:4318/v1/traces" in
          Printf.printf "[Telemetry] Using default local OTLP Collector: %s\n"
            default_endpoint;
          Some default_endpoint
    in

    (match export_endpoint with
    | Some _url -> (
        try
          Opentelemetry_client_cohttp_lwt.setup ();
          telemetry_enabled := true;
          Printf.printf
            "[Telemetry] OpenTelemetry backend configured successfully.\n"
        with exn ->
          Printf.printf "[Telemetry] Failed to setup OTLP exporter: %s\n"
            (Printexc.to_string exn);
          Printf.printf
            "[Telemetry] Tracing disabled. Relying on standard journalctl logs.\n";
          telemetry_enabled := false)
    | None -> telemetry_enabled := false);


    Lwt.return_ok ()
  end

let with_span ~name ?(attrs = []) f =
  if not !telemetry_enabled then f ()
  else
    Opentelemetry.Tracer.with_ name ~attrs (fun span ->
        Lwt.catch
          (fun () -> f ())
          (fun exn ->
            let event =
              Opentelemetry.Event.make "exception"
                ~attrs:
                  [
                    ("exception.type", `String (Printexc.to_string exn));
                    ("exception.message", `String (Printexc.to_string exn));
                  ]
            in
            Opentelemetry.Span.add_event span event;
            Lwt.fail exn))

let log_event ~name ?(attrs = []) () =
  if !telemetry_enabled then
    Opentelemetry.Tracer.with_ name ~attrs (fun _span -> Lwt.return_unit)
    |> ignore

let shutdown () =
  Printf.printf "[Telemetry] Shutting down OpenTelemetry...\n";
  telemetry_enabled := false;
  Lwt.return_unit

let is_initialized () = !telemetry_enabled
let get_config () = !service_config
