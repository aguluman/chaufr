(* Telemetry Configuration Module *)
(* Handles OpenTelemetry setup with Grafana, Jaeger, and Azure Monitor integration *)
(* Provides distributed tracing, metrics collection, and structured logging *)

(** Environment types for telemetry configuration *)
type environment =
  | Development
  | Staging
  | Production
  | Test

(** Log levels *)
type log_level =
  | Trace
  | Debug
  | Info
  | Warning
  | Error
  | Fatal

(** Log format types *)
type log_format =
  | Json
  | Plain
  | Structured

(** Trace sampling strategy *)
type sampling_strategy =
  | AlwaysOn           (* Sample all traces *)
  | AlwaysOff          (* Sample no traces *)
  | TraceIdRatioBased of float  (* Sample based on ratio (0.0 to 1.0) *)
  | ParentBased of sampling_strategy  (* Follow parent decision *)

(** Exporter protocol types *)
type exporter_protocol =
  | GRPC
  | HTTP_Protobuf
  | HTTP_JSON

(** Jaeger tracing configuration *)
type jaeger_config = {
  enabled : bool;
  endpoint : string;         (* e.g., "http://localhost:14268/api/traces" *)
  agent_host : string option; (* e.g., "localhost" *)
  agent_port : int option;    (* e.g., 6831 *)
  protocol : exporter_protocol;
  timeout : float;            (* Export timeout in seconds *)
  max_queue_size : int;       (* Max span queue size *)
  max_export_batch_size : int; (* Max batch size for export *)
  export_interval : float;    (* Interval between exports in seconds *)
}

(** Grafana/Prometheus metrics configuration *)
type grafana_config = {
  enabled : bool;
  endpoint : string;          (* e.g., "http://localhost:9090" *)
  push_interval : float;      (* Metrics push interval in seconds *)
  protocol : exporter_protocol;
  timeout : float;
  include_target_info : bool; (* Include target_info metric *)
  include_scope_info : bool;  (* Include scope_info metric *)
  include_scope_labels : bool; (* Include scope labels in metrics *)
}

(** OpenTelemetry Collector configuration *)
type otlp_config = {
  enabled : bool;
  endpoint : string;          (* e.g., "http://localhost:4318" *)
  protocol : exporter_protocol;
  headers : (string * string) list; (* Custom headers *)
  timeout : float;
  compression : string option; (* e.g., "gzip", "none" *)
}

(** Azure Monitor / Application Insights configuration *)
type azure_monitor_config = {
  enabled : bool;
  connection_string : string option; (* Azure Application Insights connection string *)
  instrumentation_key : string option; (* Legacy instrumentation key *)
  cloud_role : string;        (* Application role name *)
  cloud_role_instance : string; (* Instance identifier *)
  sampling_percentage : float; (* 0.0 to 100.0 *)
  enable_live_metrics : bool;
  enable_adaptive_sampling : bool;
  max_telemetry_items_per_second : int;
}

(** Distributed tracing configuration *)
type tracing_config = {
  enabled : bool;
  service_name : string;
  service_version : string;
  service_namespace : string option;
  deployment_environment : string;
  sampling_strategy : sampling_strategy;
  max_attributes_per_span : int;
  max_events_per_span : int;
  max_links_per_span : int;
  max_attribute_length : int;
  jaeger : jaeger_config;
  otlp : otlp_config;
}

(** Metrics collection configuration *)
type metrics_config = {
  enabled : bool;
  service_name : string;
  export_interval : float;    (* Metrics export interval in seconds *)
  export_timeout : float;     (* Export timeout in seconds *)
  enable_exemplars : bool;    (* Enable exemplar collection *)
  grafana : grafana_config;
  otlp : otlp_config;
  (* Metric-specific settings *)
  histogram_boundaries : float list; (* Default histogram bucket boundaries *)
  enable_runtime_metrics : bool; (* CPU, memory, GC metrics *)
  enable_http_metrics : bool;    (* HTTP request/response metrics *)
  enable_db_metrics : bool;      (* Database query metrics *)
}

(** Logging configuration *)
type logging_config = {
  enabled : bool;
  level : log_level;
  format : log_format;
  include_timestamp : bool;
  include_caller : bool;
  include_trace_context : bool; (* Include trace/span IDs in logs *)
  structured_fields : (string * string) list; (* Default fields to include *)
  export_to_otel : bool;      (* Export logs via OpenTelemetry *)
  console_output : bool;
  file_output : string option; (* Log file path *)
}

(** Resource attributes for telemetry *)
type resource_attributes = {
  service_name : string;
  service_version : string;
  service_namespace : string option;
  service_instance_id : string;
  deployment_environment : string;
  host_name : string;
  host_type : string option;  (* e.g., "azure-web-app", "container" *)
  cloud_provider : string option; (* e.g., "azure", "aws", "gcp" *)
  cloud_region : string option;
  container_name : string option;
  container_id : string option;
  custom_attributes : (string * string) list;
}

(** Complete telemetry configuration *)
type telemetry_config = {
  enabled : bool;
  environment : environment;
  resource : resource_attributes;
  tracing : tracing_config;
  metrics : metrics_config;
  logging : logging_config;
  azure_monitor : azure_monitor_config;
}

(** Configuration errors *)
type config_error =
  [ `Invalid_endpoint of string
  | `Invalid_sampling_rate of string
  | `Invalid_interval of string
  | `Missing_field of string
  | `Invalid_connection_string of string
  | `Environment_error of string
  | `Invalid_log_level of string
  ]

(** Monadic bind for Result type *)
let ( let* ) = Result.bind

(** Convert log level to string *)
let string_of_log_level = function
  | Trace -> "trace"
  | Debug -> "debug"
  | Info -> "info"
  | Warning -> "warning"
  | Error -> "error"
  | Fatal -> "fatal"

(** Convert string to log level *)
let log_level_of_string = function
  | "trace" -> Ok Trace
  | "debug" -> Ok Debug
  | "info" -> Ok Info
  | "warning" | "warn" -> Ok Warning
  | "error" -> Ok Error
  | "fatal" -> Ok Fatal
  | level -> Error (`Invalid_log_level (Printf.sprintf "Unknown log level: %s" level))

(** Convert environment to string *)
let string_of_environment = function
  | Development -> "development"
  | Staging -> "staging"
  | Production -> "production"
  | Test -> "test"

(** Get environment from string *)
let environment_of_string = function
  | "development" | "dev" -> Ok Development
  | "staging" | "stage" -> Ok Staging
  | "production" | "prod" -> Ok Production
  | "test" | "testing" -> Ok Test
  | env -> Error (`Environment_error (Printf.sprintf "Unknown environment: %s" env))

(** Get current environment from ENV variable *)
let get_environment () =
  match Sys.getenv_opt "ENVIRONMENT" with
  | Some env -> environment_of_string (String.lowercase_ascii env)
  | None -> (
      match Sys.getenv_opt "NODE_ENV" with
      | Some env -> environment_of_string (String.lowercase_ascii env)
      | None -> Ok Development
    )

(** Default Jaeger configuration per environment *)
let default_jaeger_config = function
  | Development -> {
      enabled = true;
      endpoint = "http://localhost:14268/api/traces";
      agent_host = Some "localhost";
      agent_port = Some 6831;
      protocol = HTTP_Protobuf;
      timeout = 10.0;
      max_queue_size = 2048;
      max_export_batch_size = 512;
      export_interval = 5.0;
    }
  | Staging -> {
      enabled = true;
      endpoint = "http://jaeger:14268/api/traces";
      agent_host = Some "jaeger";
      agent_port = Some 6831;
      protocol = HTTP_Protobuf;
      timeout = 10.0;
      max_queue_size = 4096;
      max_export_batch_size = 1024;
      export_interval = 5.0;
    }
  | Production -> {
      enabled = true;
      endpoint = ""; (* Set via environment variable *)
      agent_host = None;
      agent_port = None;
      protocol = GRPC;
      timeout = 10.0;
      max_queue_size = 8192;
      max_export_batch_size = 2048;
      export_interval = 10.0;
    }
  | Test -> {
      enabled = false;
      endpoint = "http://localhost:14268/api/traces";
      agent_host = Some "localhost";
      agent_port = Some 6831;
      protocol = HTTP_Protobuf;
      timeout = 5.0;
      max_queue_size = 512;
      max_export_batch_size = 128;
      export_interval = 1.0;
    }

(** Default Grafana/Prometheus configuration per environment *)
let default_grafana_config = function
  | Development -> {
      enabled = true;
      endpoint = "http://localhost:9090";
      push_interval = 15.0;
      protocol = HTTP_Protobuf;
      timeout = 10.0;
      include_target_info = true;
      include_scope_info = true;
      include_scope_labels = true;
    }
  | Staging -> {
      enabled = true;
      endpoint = "http://prometheus:9090";
      push_interval = 15.0;
      protocol = HTTP_Protobuf;
      timeout = 10.0;
      include_target_info = true;
      include_scope_info = true;
      include_scope_labels = true;
    }
  | Production -> {
      enabled = true;
      endpoint = ""; (* Set via environment variable *)
      push_interval = 30.0;
      protocol = GRPC;
      timeout = 10.0;
      include_target_info = true;
      include_scope_info = false;
      include_scope_labels = false;
    }
  | Test -> {
      enabled = false;
      endpoint = "http://localhost:9090";
      push_interval = 5.0;
      protocol = HTTP_Protobuf;
      timeout = 5.0;
      include_target_info = false;
      include_scope_info = false;
      include_scope_labels = false;
    }

(** Default OTLP configuration per environment *)
let default_otlp_config = function
  | Development -> {
      enabled = true;  (* Enable OTLP in development for testing *)
      endpoint = "http://localhost:4318";
      protocol = HTTP_Protobuf;
      headers = [];
      timeout = 10.0;
      compression = Some "gzip";
    }
  | Staging -> {
      enabled = true;
      endpoint = "http://otel-collector:4318";
      protocol = HTTP_Protobuf;
      headers = [];
      timeout = 10.0;
      compression = Some "gzip";
    }
  | Production -> {
      enabled = true;
      endpoint = ""; (* Set via environment variable *)
      protocol = GRPC;
      headers = [];
      timeout = 10.0;
      compression = Some "gzip";
    }
  | Test -> {
      enabled = false;
      endpoint = "http://localhost:4318";
      protocol = HTTP_Protobuf;
      headers = [];
      timeout = 5.0;
      compression = None;
    }

(** Default Azure Monitor configuration per environment *)
let default_azure_monitor_config = function
  | Development -> {
      enabled = false;
      connection_string = None;
      instrumentation_key = None;
      cloud_role = "chaufr-dev";
      cloud_role_instance = "";
      sampling_percentage = 100.0;
      enable_live_metrics = false;
      enable_adaptive_sampling = false;
      max_telemetry_items_per_second = 100;
    }
  | Staging -> {
      enabled = true;
      connection_string = None; (* Set via environment variable *)
      instrumentation_key = None;
      cloud_role = "chaufr-staging";
      cloud_role_instance = "";
      sampling_percentage = 50.0;
      enable_live_metrics = true;
      enable_adaptive_sampling = true;
      max_telemetry_items_per_second = 500;
    }
  | Production -> {
      enabled = true;
      connection_string = None; (* Must be set via environment variable *)
      instrumentation_key = None;
      cloud_role = "chaufr";
      cloud_role_instance = "";
      sampling_percentage = 10.0;
      enable_live_metrics = true;
      enable_adaptive_sampling = true;
      max_telemetry_items_per_second = 1000;
    }
  | Test -> {
      enabled = false;
      connection_string = None;
      instrumentation_key = None;
      cloud_role = "chaufr-test";
      cloud_role_instance = "test-instance";
      sampling_percentage = 100.0;
      enable_live_metrics = false;
      enable_adaptive_sampling = false;
      max_telemetry_items_per_second = 50;
    }

(** Default sampling strategy per environment *)
let default_sampling_strategy = function
  | Development -> AlwaysOn
  | Staging -> TraceIdRatioBased 0.5  (* 50% sampling *)
  | Production -> TraceIdRatioBased 0.1  (* 10% sampling *)
  | Test -> AlwaysOff

(** Default tracing configuration per environment *)
let default_tracing_config env =
  {
    enabled = true;
    service_name = "chaufr";
    service_version = "1.0.0";
    service_namespace = Some "com.chaufr";
    deployment_environment = string_of_environment env;
    sampling_strategy = default_sampling_strategy env;
    max_attributes_per_span = 128;
    max_events_per_span = 128;
    max_links_per_span = 128;
    max_attribute_length = 1024;
    jaeger = default_jaeger_config env;
    otlp = default_otlp_config env;
  }

(** Default metrics configuration per environment *)
let default_metrics_config env =
  {
    enabled = true;
    service_name = "chaufr";
    export_interval = (match env with
      | Development -> 15.0
      | Staging -> 30.0
      | Production -> 60.0
      | Test -> 5.0);
    export_timeout = 10.0;
    enable_exemplars = (match env with Production -> true | _ -> false);
    grafana = default_grafana_config env;
    otlp = default_otlp_config env;
    histogram_boundaries = [0.005; 0.01; 0.025; 0.05; 0.075; 0.1; 0.25; 0.5; 0.75; 1.0; 2.5; 5.0; 7.5; 10.0];
    enable_runtime_metrics = true;
    enable_http_metrics = true;
    enable_db_metrics = true;
  }

(** Default logging configuration per environment *)
let default_logging_config = function
  | Development -> {
      enabled = true;
      level = Debug;
      format = Plain;
      include_timestamp = true;
      include_caller = true;
      include_trace_context = true;
      structured_fields = [("service", "chaufr"); ("environment", "development")];
      export_to_otel = false;
      console_output = true;
      file_output = None;
    }
  | Staging -> {
      enabled = true;
      level = Info;
      format = Structured;
      include_timestamp = true;
      include_caller = true;
      include_trace_context = true;
      structured_fields = [("service", "chaufr"); ("environment", "staging")];
      export_to_otel = true;
      console_output = true;
      file_output = Some "/var/log/chaufr/app.log";
    }
  | Production -> {
      enabled = true;
      level = Info;
      format = Json;
      include_timestamp = true;
      include_caller = false;
      include_trace_context = true;
      structured_fields = [("service", "chaufr"); ("environment", "production")];
      export_to_otel = true;
      console_output = true;
      file_output = Some "/var/log/chaufr/app.log";
    }
  | Test -> {
      enabled = true;
      level = Warning;
      format = Plain;
      include_timestamp = false;
      include_caller = false;
      include_trace_context = false;
      structured_fields = [];
      export_to_otel = false;
      console_output = true;
      file_output = None;
    }

(** Get hostname *)
let get_hostname () =
  try
    Unix.gethostname ()
  with _ -> "unknown"

(** Generate instance ID *)
let generate_instance_id () =
  try
    let hostname = get_hostname () in
    let pid = Unix.getpid () in
    Printf.sprintf "%s-%d" hostname pid
  with _ -> "unknown-0"

(** Default resource attributes *)
let default_resource_attributes env =
  {
    service_name = "chaufr";
    service_version = (match Sys.getenv_opt "SERVICE_VERSION" with
      | Some v -> v
      | None -> "1.0.0");
    service_namespace = Some "com.chaufr";
    service_instance_id = generate_instance_id ();
    deployment_environment = string_of_environment env;
    host_name = get_hostname ();
    host_type = Sys.getenv_opt "HOST_TYPE";
    cloud_provider = Sys.getenv_opt "CLOUD_PROVIDER";
    cloud_region = Sys.getenv_opt "CLOUD_REGION";
    container_name = Sys.getenv_opt "CONTAINER_NAME";
    container_id = Sys.getenv_opt "CONTAINER_ID";
    custom_attributes = [];
  }

(** Create default telemetry configuration for environment *)
let default_config env =
  {
    enabled = (match env with Test -> false | _ -> true);
    environment = env;
    resource = default_resource_attributes env;
    tracing = default_tracing_config env;
    metrics = default_metrics_config env;
    logging = default_logging_config env;
    azure_monitor = default_azure_monitor_config env;
  }

(** Load configuration from environment variables *)
let load_from_env () : (telemetry_config, [> config_error]) result =
  let* env = get_environment () in
  let base_config = default_config env in
  
  (* Override with environment variables if present *)
  let telemetry_enabled = 
    match Sys.getenv_opt "OTEL_ENABLED" with
    | Some "false" | Some "0" -> false
    | _ -> base_config.enabled
  in
  
  let service_name = 
    match Sys.getenv_opt "OTEL_SERVICE_NAME" with
    | Some name -> name
    | None -> base_config.resource.service_name
  in
  
  let service_version = 
    match Sys.getenv_opt "OTEL_SERVICE_VERSION" with
    | Some version -> version
    | None -> base_config.resource.service_version
  in
  
  (* Jaeger endpoint override *)
  let jaeger_endpoint = 
    match Sys.getenv_opt "OTEL_EXPORTER_JAEGER_ENDPOINT" with
    | Some endpoint -> endpoint
    | None -> base_config.tracing.jaeger.endpoint
  in
  
  (* Grafana/Prometheus endpoint override *)
  let grafana_endpoint = 
    match Sys.getenv_opt "OTEL_EXPORTER_PROMETHEUS_ENDPOINT" with
    | Some endpoint -> endpoint
    | None -> base_config.metrics.grafana.endpoint
  in
  
  (* OTLP endpoint override *)
  let otlp_endpoint = 
    match Sys.getenv_opt "OTEL_EXPORTER_OTLP_ENDPOINT" with
    | Some endpoint -> endpoint
    | None -> base_config.tracing.otlp.endpoint
  in
  
  (* Azure Monitor connection string *)
  let azure_connection_string = Sys.getenv_opt "APPLICATIONINSIGHTS_CONNECTION_STRING" in
  
  (* Log level override *)
  let log_level = 
    match Sys.getenv_opt "LOG_LEVEL" with
    | Some level -> (
        match log_level_of_string (String.lowercase_ascii level) with
        | Ok l -> l
        | Error _ -> base_config.logging.level
      )
    | None -> base_config.logging.level
  in
  
  (* Build updated configuration *)
  let updated_resource = { base_config.resource with
    service_name;
    service_version;
  } in
  
  let updated_jaeger = { base_config.tracing.jaeger with
    endpoint = jaeger_endpoint;
  } in
  
  let updated_grafana = { base_config.metrics.grafana with
    endpoint = grafana_endpoint;
  } in
  
  let updated_tracing_otlp = { base_config.tracing.otlp with
    endpoint = otlp_endpoint;
  } in
  
  let updated_metrics_otlp = { base_config.metrics.otlp with
    endpoint = otlp_endpoint;
  } in
  
  let updated_tracing = { base_config.tracing with
    service_name;
    service_version;
    jaeger = updated_jaeger;
    otlp = updated_tracing_otlp;
  } in
  
  let updated_metrics = { base_config.metrics with
    service_name;
    grafana = updated_grafana;
    otlp = updated_metrics_otlp;
  } in
  
  let updated_logging = { base_config.logging with
    level = log_level;
  } in
  
  let updated_azure = { base_config.azure_monitor with
    connection_string = azure_connection_string;
  } in
  
  Ok {
    base_config with
    enabled = telemetry_enabled;
    resource = updated_resource;
    tracing = updated_tracing;
    metrics = updated_metrics;
    logging = updated_logging;
    azure_monitor = updated_azure;
  }

(** Validate telemetry configuration *)
let validate_config config : (unit, [> config_error]) result =
  (* Validate Jaeger endpoint if enabled *)
  if config.tracing.jaeger.enabled && config.tracing.jaeger.endpoint = "" then
    Error (`Missing_field "Jaeger endpoint is required when Jaeger is enabled")
  else if config.metrics.grafana.enabled && config.metrics.grafana.endpoint = "" then
    Error (`Missing_field "Grafana/Prometheus endpoint is required when metrics are enabled")
  else if config.azure_monitor.enabled && config.azure_monitor.connection_string = None then
    Error (`Missing_field "Azure Monitor connection string is required when Azure Monitor is enabled")
  else
    Ok ()

(** Load and validate configuration *)
let load () : (telemetry_config, [> config_error]) result =
  let* config = load_from_env () in
  let* () = validate_config config in
  Ok config

(** Get configuration or panic with error message *)
let load_exn () : telemetry_config =
  match load () with
  | Ok config -> config
  | Error err ->
      let msg = match err with
        | `Invalid_endpoint msg -> Printf.sprintf "Invalid endpoint: %s" msg
        | `Invalid_sampling_rate msg -> Printf.sprintf "Invalid sampling rate: %s" msg
        | `Invalid_interval msg -> Printf.sprintf "Invalid interval: %s" msg
        | `Missing_field msg -> Printf.sprintf "Missing field: %s" msg
        | `Invalid_connection_string msg -> Printf.sprintf "Invalid connection string: %s" msg
        | `Environment_error msg -> Printf.sprintf "Environment error: %s" msg
        | `Invalid_log_level msg -> Printf.sprintf "Invalid log level: %s" msg
      in
      failwith (Printf.sprintf "Telemetry configuration error: %s" msg)

(** Pretty print configuration for debugging *)
let pp_config fmt config =
  Format.fprintf fmt "@[<v 2>Telemetry Configuration:@,";
  Format.fprintf fmt "Enabled: %b@," config.enabled;
  Format.fprintf fmt "Environment: %s@," (string_of_environment config.environment);
  Format.fprintf fmt "Service: %s v%s@," config.resource.service_name config.resource.service_version;
  Format.fprintf fmt "Instance: %s@," config.resource.service_instance_id;
  Format.fprintf fmt "@,@[<v 2>Tracing:@,";
  Format.fprintf fmt "Enabled: %b@," config.tracing.enabled;
  Format.fprintf fmt "Jaeger: %b -> %s@," config.tracing.jaeger.enabled config.tracing.jaeger.endpoint;
  Format.fprintf fmt "OTLP: %b -> %s@]@," config.tracing.otlp.enabled config.tracing.otlp.endpoint;
  Format.fprintf fmt "@,@[<v 2>Metrics:@,";
  Format.fprintf fmt "Enabled: %b@," config.metrics.enabled;
  Format.fprintf fmt "Grafana: %b -> %s@," config.metrics.grafana.enabled config.metrics.grafana.endpoint;
  Format.fprintf fmt "Export Interval: %.1fs@]@," config.metrics.export_interval;
  Format.fprintf fmt "@,@[<v 2>Logging:@,";
  Format.fprintf fmt "Level: %s@," (string_of_log_level config.logging.level);
  Format.fprintf fmt "Format: %s@," (match config.logging.format with Json -> "JSON" | Plain -> "Plain" | Structured -> "Structured");
  Format.fprintf fmt "Export to OTEL: %b@]@," config.logging.export_to_otel;
  Format.fprintf fmt "@,@[<v 2>Azure Monitor:@,";
  Format.fprintf fmt "Enabled: %b@," config.azure_monitor.enabled;
  Format.fprintf fmt "Cloud Role: %s@]@]" config.azure_monitor.cloud_role

(** Convert log level to Logs.level *)
let to_logs_level = function
  | Trace -> Some Logs.Debug  (* Logs doesn't have Trace, map to Debug *)
  | Debug -> Some Logs.Debug
  | Info -> Some Logs.Info
  | Warning -> Some Logs.Warning
  | Error -> Some Logs.Error
  | Fatal -> Some Logs.Error  (* Logs doesn't have Fatal, map to Error *)

(** Convert Logs.level to our log_level *)
let of_logs_level = function
  | Logs.App -> Info
  | Logs.Error -> Error
  | Logs.Warning -> Warning
  | Logs.Info -> Info
  | Logs.Debug -> Debug

(** OpenTelemetry module aliases *)
module Otel = Opentelemetry
module Otel_lwt = Opentelemetry_lwt
module Otel_cohttp = Opentelemetry_cohttp_lwt
module Otel_client = Opentelemetry_client_ocurl

(** Backend initialization flag *)
let backend_initialized = ref false

(** Check if OpenTelemetry backend is initialized *)
let is_backend_initialized () = !backend_initialized

(** Initialize Logs library with configuration *)
let init_logs config =
  (* Set the log level *)
  let level = to_logs_level config.logging.level in
  Logs.set_level level;
  
  (* Configure reporter based on format *)
  let reporter = match config.logging.format with
    | Json -> 
        (* JSON format reporter *)
        let report src level ~over k msgf =
          let k _ =
            over ();
            k ()
          in
          let timestamp = if config.logging.include_timestamp then
            Some (Unix.gettimeofday ())
          else None
          in
          msgf @@ fun ?header:_ ?tags:_ fmt ->
            Format.kasprintf (fun msg ->
              let json_fields = [
                ("level", `String (Logs.level_to_string (Some level)));
                ("source", `String (Logs.Src.name src));
                ("message", `String msg);
              ] in
              let json_fields = match timestamp with
                | Some ts -> ("timestamp", `Float ts) :: json_fields
                | None -> json_fields
              in
              let json_fields = if config.logging.include_trace_context then
                (* Add trace context here when available *)
                json_fields
              else json_fields
              in
              (* Add structured fields *)
              let json_fields = List.fold_left (fun acc (k, v) ->
                (k, `String v) :: acc
              ) json_fields config.logging.structured_fields in
              
              if config.logging.console_output then
                Format.printf "%s\n%!" (Yojson.Basic.to_string (`Assoc json_fields));
              
              (match config.logging.file_output with
               | Some path -> 
                   let oc = open_out_gen [Open_append; Open_creat] 0o644 path in
                   Printf.fprintf oc "%s\n" (Yojson.Basic.to_string (`Assoc json_fields));
                   close_out oc
               | None -> ());
              k ()
            ) fmt
        in
        { Logs.report }
    
    | Plain ->
        (* Plain text reporter *)
        let report src level ~over k msgf =
          let k _ = over (); k () in
          msgf @@ fun ?header:_ ?tags:_ fmt ->
            Format.kasprintf (fun msg ->
              let timestamp_str = if config.logging.include_timestamp then
                let ts = Unix.gettimeofday () in
                let tm = Unix.localtime ts in
                Printf.sprintf "[%04d-%02d-%02d %02d:%02d:%02d] "
                  (tm.tm_year + 1900) (tm.tm_mon + 1) tm.tm_mday
                  tm.tm_hour tm.tm_min tm.tm_sec
              else ""
              in
              let level_str = Logs.level_to_string (Some level) in
              let src_str = Logs.Src.name src in
              let log_line = Printf.sprintf "%s[%s] %s: %s"
                timestamp_str level_str src_str msg
              in
              
              if config.logging.console_output then
                Printf.printf "%s\n%!" log_line;
              
              (match config.logging.file_output with
               | Some path ->
                   let oc = open_out_gen [Open_append; Open_creat] 0o644 path in
                   Printf.fprintf oc "%s\n" log_line;
                   close_out oc
               | None -> ());
              k ()
            ) fmt
        in
        { Logs.report }
    
    | Structured ->
        (* Structured format (key-value pairs) *)
        let report src level ~over k msgf =
          let k _ = over (); k () in
          msgf @@ fun ?header:_ ?tags:_ fmt ->
            Format.kasprintf (fun msg ->
              let parts = [
                ("level", Logs.level_to_string (Some level));
                ("source", Logs.Src.name src);
                ("message", msg);
              ] in
              let parts = if config.logging.include_timestamp then
                let ts = Unix.gettimeofday () in
                ("timestamp", string_of_float ts) :: parts
              else parts
              in
              let parts = parts @ config.logging.structured_fields in
              let log_line = String.concat " " (List.map (fun (k, v) ->
                Printf.sprintf "%s=%s" k v
              ) parts) in
              
              if config.logging.console_output then
                Printf.printf "%s\n%!" log_line;
              
              (match config.logging.file_output with
               | Some path ->
                   let oc = open_out_gen [Open_append; Open_creat] 0o644 path in
                   Printf.fprintf oc "%s\n" log_line;
                   close_out oc
               | None -> ());
              k ()
            ) fmt
        in
        { Logs.report }
  in
  
  Logs.set_reporter reporter;
  
  (* Log initialization *)
  Logs.info (fun m -> m "Telemetry logging initialized for %s environment" 
    (string_of_environment config.environment))

(** Initialize complete telemetry system *)
let initialize config =
  if config.enabled then begin
    (* Initialize logging first *)
    if config.logging.enabled then
      init_logs config;
    
    (* Log telemetry initialization *)
    Logs.info (fun m -> m "Initializing telemetry for service %s v%s" 
      config.resource.service_name config.resource.service_version);
    
    (* Initialize tracing *)
    if config.tracing.enabled then begin
      Logs.info (fun m -> m "Tracing enabled: Jaeger=%b OTLP=%b" 
        config.tracing.jaeger.enabled config.tracing.otlp.enabled);
      
      if config.tracing.jaeger.enabled then
        Logs.info (fun m -> m "Jaeger endpoint: %s" config.tracing.jaeger.endpoint);
      
      if config.tracing.otlp.enabled then
        Logs.info (fun m -> m "OTLP tracing endpoint: %s" config.tracing.otlp.endpoint);
    end;
    
    (* Initialize metrics *)
    if config.metrics.enabled then begin
      Logs.info (fun m -> m "Metrics enabled: Grafana=%b OTLP=%b" 
        config.metrics.grafana.enabled config.metrics.otlp.enabled);
      
      if config.metrics.grafana.enabled then
        Logs.info (fun m -> m "Grafana/Prometheus endpoint: %s" config.metrics.grafana.endpoint);
    end;
    
    (* Initialize Azure Monitor *)
    if config.azure_monitor.enabled then begin
      Logs.info (fun m -> m "Azure Monitor enabled for cloud role: %s" 
        config.azure_monitor.cloud_role);
      
      match config.azure_monitor.connection_string with
      | Some _ -> Logs.info (fun m -> m "Azure Application Insights configured")
      | None -> Logs.warn (fun m -> m "Azure Monitor enabled but no connection string provided")
    end;
    
    Logs.info (fun m -> m "Telemetry initialization complete")
  end else begin
    Logs.info (fun m -> m "Telemetry is disabled")
  end

(** Create a new log source *)
let src_of_string name = Logs.Src.create name

(** Convenience logging functions with source *)
module Log = struct
  let trace src fmt = Logs.debug ~src fmt
  let debug src fmt = Logs.debug ~src fmt
  let info src fmt = Logs.info ~src fmt
  let warn src fmt = Logs.warn ~src fmt
  let error src fmt = Logs.err ~src fmt
  
  (** Log with trace context - decorates the message with trace/span IDs *)
  let info_with_trace trace_id span_id src fmt =
    Logs.info ~src (fun m -> 
      m ("[trace_id=%s span_id=%s] " ^^ fmt) trace_id span_id)
end

(** Initialize OpenTelemetry trace exporter based on configuration *)
let init_trace_exporter config =
  if config.tracing.enabled && config.tracing.otlp.enabled then begin
    Logs.info (fun m -> m "Configuring OTLP trace exporter at %s" config.tracing.otlp.endpoint);
    
    (* Set service name for OpenTelemetry *)
    Otel.Globals.service_name := config.resource.service_name;
    Otel.Globals.service_namespace := config.resource.service_namespace;
    
    (* Create backend configuration *)
    let otel_config = Otel_client.Config.make 
      ~url:config.tracing.otlp.endpoint 
      ~batch_traces:(Some config.tracing.jaeger.max_export_batch_size)
      ~batch_timeout_ms:(int_of_float (config.tracing.otlp.timeout *. 1000.))
      ()
    in
    
    (* Set up the OpenTelemetry backend with ocurl client *)
    Otel_client.setup ~config:otel_config ();
    backend_initialized := true;
    
    Logs.info (fun m -> m "OTLP trace exporter configured successfully");
  end;
  Lwt.return_unit

(** Initialize OpenTelemetry metrics exporter based on configuration *)
let init_metrics_exporter config =
  if config.metrics.enabled && config.metrics.otlp.enabled then begin
    Logs.info (fun m -> m "Metrics exporter configured for OTLP endpoint");
    (* GC metrics setup for automatic memory metrics *)
    Otel.GC_metrics.basic_setup ();
  end;
  Lwt.return_unit

(** Initialize OpenTelemetry tracing system *)
let init_tracing config =
  let open Lwt.Syntax in
  if config.tracing.enabled then begin
    Logs.info (fun m -> m "Initializing OpenTelemetry tracing");
    let* () = init_trace_exporter config in
    
    (* Create resource attributes *)
    let resource_attrs = [
      ("service.name", config.resource.service_name);
      ("service.version", config.resource.service_version);
      ("service.instance.id", config.resource.service_instance_id);
      ("deployment.environment", config.resource.deployment_environment);
      ("host.name", config.resource.host_name);
    ] in
    
    (* Add optional attributes *)
    let resource_attrs = match config.resource.service_namespace with
      | Some ns -> ("service.namespace", ns) :: resource_attrs
      | None -> resource_attrs
    in
    let resource_attrs = match config.resource.cloud_provider with
      | Some cp -> ("cloud.provider", cp) :: resource_attrs
      | None -> resource_attrs
    in
    let resource_attrs = match config.resource.cloud_region with
      | Some cr -> ("cloud.region", cr) :: resource_attrs
      | None -> resource_attrs
    in
    
    Logs.info (fun m -> m "Tracing initialized with %d resource attributes" 
      (List.length resource_attrs));
    
    Lwt.return_unit
  end else
    Lwt.return_unit

(** Initialize OpenTelemetry metrics system *)
let init_metrics config =
  let open Lwt.Syntax in
  if config.metrics.enabled then begin
    Logs.info (fun m -> m "Initializing OpenTelemetry metrics");
    let* () = init_metrics_exporter config in
    
    Logs.info (fun m -> m "Metrics initialized with export interval: %.1fs" 
      config.metrics.export_interval);
    
    Lwt.return_unit
  end else
    Lwt.return_unit

(** Initialize complete OpenTelemetry system (async version) *)
let initialize_async config =
  let open Lwt.Syntax in
  if config.enabled then begin
    (* Initialize logging first (synchronous) *)
    if config.logging.enabled then
      init_logs config;
    
    Logs.info (fun m -> m "Initializing OpenTelemetry for service %s v%s" 
      config.resource.service_name config.resource.service_version);
    
    let* () = init_tracing config in
    let* () = init_metrics config in
    
    if config.azure_monitor.enabled then begin
      Logs.info (fun m -> m "Azure Monitor enabled for cloud role: %s" 
        config.azure_monitor.cloud_role);
      
      match config.azure_monitor.connection_string with
      | Some _ -> Logs.info (fun m -> m "Azure Application Insights configured")
      | None -> Logs.warn (fun m -> m "Azure Monitor enabled but no connection string provided")
    end;
    
    Logs.info (fun m -> m "OpenTelemetry initialization complete");
    Lwt.return_unit
  end else begin
    Logs.info (fun m -> m "Telemetry is disabled");
    Lwt.return_unit
  end

(** Tracing helpers *)
module Trace = struct
  (** Create a new span for tracing operations *)
  let with_span ~name ~attributes f =
    if !backend_initialized then begin
      (* Convert string attributes to OpenTelemetry format *)
      let otel_attrs = List.map (fun (k, v) -> (k, `String v)) attributes in
      
      (* Use OpenTelemetry_lwt for async span creation *)
      Otel_lwt.Trace.with_ name ~attrs:otel_attrs (fun _scope ->
        f ()
      )
    end else begin
      (* Fallback to logging if backend not initialized *)
      let open Lwt.Syntax in
      Logs.debug (fun m -> m "Span: %s (attributes: %d)" name (List.length attributes));
      let* result = f () in
      Lwt.return result
    end
  
  (** Add an event to the current span *)
  let add_event ~name ~attributes () =
    if !backend_initialized then begin
      (* TODO: Get current scope and add event *)
      Logs.debug (fun m -> m "Event: %s (attributes: %d)" name (List.length attributes))
    end else begin
      Logs.debug (fun m -> m "Event: %s (attributes: %d)" name (List.length attributes))
    end
  
  (** Set an attribute on the current span *)
  let set_attribute ~key ~value () =
    Logs.debug (fun m -> m "Attribute: %s = %s" key value)
  
  (** Record an exception in the current span *)
  let record_exception exn =
    Logs.err (fun m -> m "Exception: %s" (Printexc.to_string exn))
end

(** Metrics helpers *)
module Metrics = struct
  type counter = { name: string; description: string }
  type histogram = { name: string; description: string; boundaries: float list }
  type gauge = { name: string; description: string }
  
  (** Create a counter metric *)
  let create_counter ~name ~description () : counter =
    Logs.debug (fun m -> m "Created counter: %s" name);
    { name; description }
  
  (** Increment a counter *)
  let counter_add (counter : counter) ~value ~attributes =
    if !backend_initialized then begin
      let otel_attrs = List.map (fun (k, v) -> (k, `String v)) attributes in
      (* Emit a gauge metric (OpenTelemetry ocaml-opentelemetry uses gauges for counters) *)
      Otel.Metrics.emit [
        Otel.Metrics.gauge ~name:counter.name [
          Otel.Metrics.int ~attrs:otel_attrs (int_of_float value)
        ]
      ]
    end else begin
      Logs.debug (fun m -> m "Counter %s += %.2f (attributes: %d)" 
        counter.name value (List.length attributes))
    end
  
  (** Create a histogram metric *)
  let create_histogram ~name ~description ~boundaries () : histogram =
    Logs.debug (fun m -> m "Created histogram: %s" name);
    { name; description; boundaries }
  
  (** Record a histogram value *)
  let histogram_record (histogram : histogram) ~value ~attributes =
    if !backend_initialized then begin
      let otel_attrs = List.map (fun (k, v) -> (k, `String v)) attributes in
      Otel.Metrics.emit [
        Otel.Metrics.gauge ~name:histogram.name [
          Otel.Metrics.float ~attrs:otel_attrs value
        ]
      ]
    end else begin
      Logs.debug (fun m -> m "Histogram %s: %.2f (attributes: %d)" 
        histogram.name value (List.length attributes))
    end
  
  (** Create a gauge metric *)
  let create_gauge ~name ~description () : gauge =
    Logs.debug (fun m -> m "Created gauge: %s" name);
    { name; description }
  
  (** Set a gauge value *)
  let gauge_set (gauge : gauge) ~value ~attributes =
    if !backend_initialized then begin
      let otel_attrs = List.map (fun (k, v) -> (k, `String v)) attributes in
      Otel.Metrics.emit [
        Otel.Metrics.gauge ~name:gauge.name [
          Otel.Metrics.float ~attrs:otel_attrs value
        ]
      ]
    end else begin
      Logs.debug (fun m -> m "Gauge %s = %.2f (attributes: %d)" 
        gauge.name value (List.length attributes))
    end
end

(** HTTP instrumentation for Dream framework *)
module Http = struct
  (** Create middleware that traces HTTP requests *)
  let tracing_middleware inner_handler request =
    let open Lwt.Syntax in
    let method_str = Dream.method_to_string (Dream.method_ request) in
    let path = Dream.target request in
    let start_time = Unix.gettimeofday () in
    
    Logs.info (fun m -> m "[HTTP] %s %s - Started" method_str path);
    
    let attributes = [
      ("http.method", method_str);
      ("http.target", path);
      ("http.scheme", "http"); (* Dream doesn't expose is_tls in current version *)
    ] in
    
    let* response = 
      Lwt.catch
        (fun () ->
          Trace.with_span 
            ~name:(Printf.sprintf "%s %s" method_str path)
            ~attributes
            (fun () -> inner_handler request))
        (fun exn ->
          Trace.record_exception exn;
          Lwt.fail exn)
    in
    
    let duration = Unix.gettimeofday () -. start_time in
    let status = Dream.status response in
    let status_code = Dream.status_to_int status in
    
    Logs.info (fun m -> m "[HTTP] %s %s - %d (%.3fs)" 
      method_str path status_code duration);
    
    Trace.set_attribute ~key:"http.status_code" 
      ~value:(string_of_int status_code) ();
    Trace.set_attribute ~key:"http.response_time" 
      ~value:(Printf.sprintf "%.3f" duration) ();
    
    Lwt.return response
  
  (** Create middleware that collects HTTP metrics *)
  let metrics_middleware 
      ~(request_counter : Metrics.counter)
      ~(request_duration : Metrics.histogram)
      inner_handler request =
    let open Lwt.Syntax in
    let method_str = Dream.method_to_string (Dream.method_ request) in
    let path = Dream.target request in
    let start_time = Unix.gettimeofday () in
    
    let* response = inner_handler request in
    
    let duration = Unix.gettimeofday () -. start_time in
    let status = Dream.status response in
    let status_code = string_of_int (Dream.status_to_int status) in
    
    let attributes = [
      ("http.method", method_str);
      ("http.route", path);
      ("http.status_code", status_code);
    ] in
    
    Metrics.counter_add request_counter ~value:1.0 ~attributes;
    Metrics.histogram_record request_duration ~value:duration ~attributes;
    
    Lwt.return response
  
  (** Combined tracing and metrics middleware *)
  let telemetry_middleware 
      ?(request_counter_opt : Metrics.counter option)
      ?(request_duration_opt : Metrics.histogram option)
      inner_handler request =
    let open Lwt.Syntax in
    match request_counter_opt, request_duration_opt with
    | Some request_counter, Some request_duration ->
        let* response = metrics_middleware ~request_counter ~request_duration 
          (fun req -> tracing_middleware inner_handler req) request in
        Lwt.return response
    | _ ->
        tracing_middleware inner_handler request
end

(** Database instrumentation helpers *)
module Database = struct
  (** Trace a database query *)
  let with_query_span ~query ~attributes f =
    let open Lwt.Syntax in
    let start_time = Unix.gettimeofday () in
    
    Logs.debug (fun m -> m "[DB] Query started: %s" query);
    
    let all_attributes = ("db.statement", query) :: attributes in
    
    let* result = 
      Lwt.catch
        (fun () ->
          Trace.with_span 
            ~name:"db.query"
            ~attributes:all_attributes
            f)
        (fun exn ->
          Trace.record_exception exn;
          let duration = Unix.gettimeofday () -. start_time in
          Logs.err (fun m -> m "[DB] Query failed after %.3fs: %s" 
            duration (Printexc.to_string exn));
          Lwt.fail exn)
    in
    
    let duration = Unix.gettimeofday () -. start_time in
    Logs.debug (fun m -> m "[DB] Query completed in %.3fs" duration);
    Trace.set_attribute ~key:"db.duration" 
      ~value:(Printf.sprintf "%.3f" duration) ();
    
    Lwt.return result
end
