(* Server Configuration Module *)
(* Handles server settings, ports, interfaces, HTTPS/TLS, CORS, and request limits *)

(** Environment types for server configuration *)
type environment =
  | Development
  | Staging
  | Production
  | Test

(** CORS policy configuration *)
type cors_config = {
  allowed_origins : string list;
  allowed_methods : string list;
  allowed_headers : string list;
  exposed_headers : string list;
  allow_credentials : bool;
  max_age : int option; (* Preflight cache duration in seconds *)
}

(** HTTPS/TLS configuration *)
type tls_config = {
  enabled : bool;
  certificate_path : string option;
  private_key_path : string option;
  certificate_chain_path : string option;
  min_tls_version : string; (* e.g., "1.2", "1.3" *)
  cipher_suites : string list option;
  hsts_enabled : bool;
  hsts_max_age : int; (* in seconds *)
  hsts_include_subdomains : bool;
  hsts_preload : bool;
}

(** Request timeout and limits configuration *)
type limits_config = {
  request_timeout : float; (* Overall request timeout in seconds *)
  body_size_limit : int; (* Maximum request body size in bytes *)
  header_size_limit : int; (* Maximum header size in bytes *)
  upload_size_limit : int; (* Maximum upload size in bytes *)
  websocket_timeout : float option; (* WebSocket idle timeout *)
  rate_limit_window : float option; (* Rate limit time window in seconds *)
  rate_limit_max_requests : int option; (* Max requests per window *)
  keep_alive_timeout : float; (* Keep-alive timeout in seconds *)
  connection_limit : int option; (* Maximum concurrent connections *)
}

(** Port and interface configuration *)
type network_config = {
  port : int;
  interface : string;
  backlog : int; (* TCP backlog queue size *)
  enable_ipv6 : bool;
}

(** Server configuration *)
type server_config = {
  network : network_config;
  tls : tls_config;
  cors : cors_config;
  limits : limits_config;
  environment : environment;
  debug : bool;
  log_level : string;
  server_name : string;
  graceful_shutdown_timeout : float; (* Seconds to wait for graceful shutdown *)
}

(** Configuration errors *)
type config_error =
  [ `Invalid_port of string
  | `Invalid_interface of string
  | `Invalid_timeout of string
  | `Invalid_limit of string
  | `Missing_field of string
  | `Invalid_tls_config of string
  | `Environment_error of string
  | `Invalid_cors_config of string
  ]

(** Monadic bind for Result type *)
let ( let* ) = Result.bind

(** Default CORS configurations per environment *)
let default_cors_config = function
  | Development -> {
      allowed_origins = ["http://localhost:*"; "http://127.0.0.1:*"];
      allowed_methods = ["GET"; "POST"; "PUT"; "PATCH"; "DELETE"; "OPTIONS"];
      allowed_headers = ["Content-Type"; "Authorization"; "X-Requested-With"; "Accept"; "X-CSRF-Token"];
      exposed_headers = ["Content-Length"; "Content-Type"];
      allow_credentials = true;
      max_age = Some 86400; (* 24 hours *)
    }
  | Staging -> {
      allowed_origins = []; (* Should be configured via environment *)
      allowed_methods = ["GET"; "POST"; "PUT"; "PATCH"; "DELETE"; "OPTIONS"];
      allowed_headers = ["Content-Type"; "Authorization"; "X-Requested-With"; "Accept"; "X-CSRF-Token"];
      exposed_headers = ["Content-Length"; "Content-Type"];
      allow_credentials = true;
      max_age = Some 86400;
    }
  | Production -> {
      allowed_origins = []; (* Must be explicitly configured *)
      allowed_methods = ["GET"; "POST"; "PUT"; "PATCH"; "DELETE"; "OPTIONS"];
      allowed_headers = ["Content-Type"; "Authorization"; "Accept"; "X-CSRF-Token"];
      exposed_headers = ["Content-Length"; "Content-Type"];
      allow_credentials = true;
      max_age = Some 3600; (* 1 hour *)
    }
  | Test -> {
      allowed_origins = ["*"]; (* Allow all for testing *)
      allowed_methods = ["GET"; "POST"; "PUT"; "PATCH"; "DELETE"; "OPTIONS"; "HEAD"];
      allowed_headers = ["*"];
      exposed_headers = ["*"];
      allow_credentials = true;
      max_age = Some 300;
    }

(** Default TLS configurations per environment *)
let default_tls_config = function
  | Development -> {
      enabled = false; (* HTTP only for local dev *)
      certificate_path = None;
      private_key_path = None;
      certificate_chain_path = None;
      min_tls_version = "1.2";
      cipher_suites = None;
      hsts_enabled = false;
      hsts_max_age = 0;
      hsts_include_subdomains = false;
      hsts_preload = false;
    }
  | Staging -> {
      enabled = true;
      certificate_path = None; (* Should be set via environment *)
      private_key_path = None;
      certificate_chain_path = None;
      min_tls_version = "1.2";
      cipher_suites = None;
      hsts_enabled = true;
      hsts_max_age = 31536000; (* 1 year *)
      hsts_include_subdomains = true;
      hsts_preload = false;
    }
  | Production -> {
      enabled = true;
      certificate_path = None; (* Must be set via environment *)
      private_key_path = None;
      certificate_chain_path = None;
      min_tls_version = "1.2";
      cipher_suites = None; (* Use system defaults *)
      hsts_enabled = true;
      hsts_max_age = 63072000; (* 2 years *)
      hsts_include_subdomains = true;
      hsts_preload = true;
    }
  | Test -> {
      enabled = false;
      certificate_path = None;
      private_key_path = None;
      certificate_chain_path = None;
      min_tls_version = "1.2";
      cipher_suites = None;
      hsts_enabled = false;
      hsts_max_age = 0;
      hsts_include_subdomains = false;
      hsts_preload = false;
    }

(** Default request limits per environment *)
let default_limits_config = function
  | Development -> {
      request_timeout = 300.0; (* 5 minutes - generous for debugging *)
      body_size_limit = 100 * 1024 * 1024; (* 100MB *)
      header_size_limit = 64 * 1024; (* 64KB *)
      upload_size_limit = 100 * 1024 * 1024; (* 100MB *)
      websocket_timeout = Some 600.0; (* 10 minutes *)
      rate_limit_window = None; (* No rate limiting in dev *)
      rate_limit_max_requests = None;
      keep_alive_timeout = 75.0;
      connection_limit = Some 1000;
    }
  | Staging -> {
      request_timeout = 60.0; (* 1 minute *)
      body_size_limit = 50 * 1024 * 1024; (* 50MB *)
      header_size_limit = 32 * 1024; (* 32KB *)
      upload_size_limit = 50 * 1024 * 1024; (* 50MB *)
      websocket_timeout = Some 300.0; (* 5 minutes *)
      rate_limit_window = Some 60.0; (* 1 minute *)
      rate_limit_max_requests = Some 100;
      keep_alive_timeout = 60.0;
      connection_limit = Some 5000;
    }
  | Production -> {
      request_timeout = 30.0; (* 30 seconds *)
      body_size_limit = 20 * 1024 * 1024; (* 20MB *)
      header_size_limit = 16 * 1024; (* 16KB *)
      upload_size_limit = 20 * 1024 * 1024; (* 20MB *)
      websocket_timeout = Some 300.0; (* 5 minutes *)
      rate_limit_window = Some 60.0; (* 1 minute *)
      rate_limit_max_requests = Some 60; (* 1 request per second average *)
      keep_alive_timeout = 60.0;
      connection_limit = Some 10000;
    }
  | Test -> {
      request_timeout = 10.0; (* Fast tests *)
      body_size_limit = 10 * 1024 * 1024; (* 10MB *)
      header_size_limit = 16 * 1024; (* 16KB *)
      upload_size_limit = 10 * 1024 * 1024; (* 10MB *)
      websocket_timeout = Some 30.0;
      rate_limit_window = None;
      rate_limit_max_requests = None;
      keep_alive_timeout = 30.0;
      connection_limit = Some 100;
    }

(** Default network configuration per environment *)
let default_network_config = function
  | Development -> {
      port = 8080;
      interface = "127.0.0.1"; (* Localhost only *)
      backlog = 128;
      enable_ipv6 = false;
    }
  | Staging -> {
      port = 8080;
      interface = "0.0.0.0"; (* All interfaces *)
      backlog = 256;
      enable_ipv6 = true;
    }
  | Production -> {
      port = 8080;
      interface = "0.0.0.0"; (* All interfaces *)
      backlog = 512;
      enable_ipv6 = true;
    }
  | Test -> {
      port = 8081;
      interface = "127.0.0.1";
      backlog = 64;
      enable_ipv6 = false;
    }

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
      (* Fallback to NODE_ENV or default to Development *)
      match Sys.getenv_opt "NODE_ENV" with
      | Some env -> environment_of_string (String.lowercase_ascii env)
      | None -> Ok Development
    )

(** Parse port from environment *)
let parse_port env =
  (* Try multiple environment variables in order of preference *)
  let port_str =
    match Sys.getenv_opt "PORT" with
    | Some p -> Some p
    | None -> (
        match Sys.getenv_opt "WEBSITES_PORT" with
        | Some p -> Some p
        | None -> (
            match Sys.getenv_opt "SERVER_PORT" with
            | Some p -> Some p
            | None -> None
          )
      )
  in
  match port_str with
  | Some str -> (
      try
        let port = int_of_string str in
        if port < 1 || port > 65535 then
          Error (`Invalid_port (Printf.sprintf "Port %d out of range (1-65535)" port))
        else
          Ok port
      with _ ->
        Error (`Invalid_port (Printf.sprintf "Invalid port value: %s" str))
    )
  | None ->
      (* Use environment default *)
      let default_net = default_network_config env in
      Ok default_net.port

(** Parse interface from environment *)
let parse_interface env =
  match Sys.getenv_opt "INTERFACE" with
  | Some iface ->
      (* Basic validation *)
      if String.trim iface = "" then
        Error (`Invalid_interface "Interface cannot be empty")
      else
        Ok iface
  | None -> (
      match Sys.getenv_opt "SERVER_INTERFACE" with
      | Some iface -> Ok iface
      | None ->
          let default_net = default_network_config env in
          Ok default_net.interface
    )

(** Parse boolean from environment variable *)
let parse_bool key default =
  match Sys.getenv_opt key with
  | Some value -> (
      match String.lowercase_ascii value with
      | "true" | "1" | "yes" | "on" -> true
      | "false" | "0" | "no" | "off" -> false
      | _ -> default
    )
  | None -> default

(** Parse integer from environment variable *)
let parse_int key default =
  match Sys.getenv_opt key with
  | Some value -> (
      try int_of_string value
      with _ -> default
    )
  | None -> default

(** Parse float from environment variable *)
let parse_float key default =
  match Sys.getenv_opt key with
  | Some value -> (
      try float_of_string value
      with _ -> default
    )
  | None -> default

(** Parse string list from comma-separated environment variable *)
let parse_string_list key default =
  match Sys.getenv_opt key with
  | Some value ->
      value
      |> String.split_on_char ','
      |> List.map String.trim
      |> List.filter (fun s -> s <> "")
  | None -> default

(** Parse network configuration *)
let parse_network_config env =
  let* port = parse_port env in
  let* interface = parse_interface env in
  
  let default_net = default_network_config env in
  
  let backlog = parse_int "SERVER_BACKLOG" default_net.backlog in
  let enable_ipv6 = parse_bool "SERVER_ENABLE_IPV6" default_net.enable_ipv6 in
  
  Ok {
    port;
    interface;
    backlog;
    enable_ipv6;
  }

(** Parse TLS configuration *)
let parse_tls_config env =
  let default_tls = default_tls_config env in
  
  let enabled = parse_bool "TLS_ENABLED" default_tls.enabled in
  let certificate_path = Sys.getenv_opt "TLS_CERTIFICATE_PATH" in
  let private_key_path = Sys.getenv_opt "TLS_PRIVATE_KEY_PATH" in
  let certificate_chain_path = Sys.getenv_opt "TLS_CERTIFICATE_CHAIN_PATH" in
  let min_tls_version = 
    match Sys.getenv_opt "TLS_MIN_VERSION" with
    | Some v -> v
    | None -> default_tls.min_tls_version
  in
  let cipher_suites =
    match Sys.getenv_opt "TLS_CIPHER_SUITES" with
    | Some _ -> Some (parse_string_list "TLS_CIPHER_SUITES" [])
    | None -> default_tls.cipher_suites
  in
  let hsts_enabled = parse_bool "HSTS_ENABLED" default_tls.hsts_enabled in
  let hsts_max_age = parse_int "HSTS_MAX_AGE" default_tls.hsts_max_age in
  let hsts_include_subdomains = parse_bool "HSTS_INCLUDE_SUBDOMAINS" default_tls.hsts_include_subdomains in
  let hsts_preload = parse_bool "HSTS_PRELOAD" default_tls.hsts_preload in
  
  (* Validate TLS configuration *)
  let tls_record = {
    enabled;
    certificate_path;
    private_key_path;
    certificate_chain_path;
    min_tls_version;
    cipher_suites;
    hsts_enabled;
    hsts_max_age;
    hsts_include_subdomains;
    hsts_preload;
  } in
  
  if enabled then
    match (certificate_path, private_key_path) with
    | (Some _, Some _) -> Ok tls_record (* Valid *)
    | (None, _) -> Error (`Invalid_tls_config "TLS enabled but TLS_CERTIFICATE_PATH not set")
    | (_, None) -> Error (`Invalid_tls_config "TLS enabled but TLS_PRIVATE_KEY_PATH not set")
  else
    Ok tls_record

(** Parse CORS configuration *)
let parse_cors_config env =
  let default_cors = default_cors_config env in
  
  let allowed_origins =
    let origins = parse_string_list "CORS_ALLOWED_ORIGINS" default_cors.allowed_origins in
    (* If empty in production/staging, that's intentional - require explicit config *)
    origins
  in
  
  let allowed_methods = parse_string_list "CORS_ALLOWED_METHODS" default_cors.allowed_methods in
  let allowed_headers = parse_string_list "CORS_ALLOWED_HEADERS" default_cors.allowed_headers in
  let exposed_headers = parse_string_list "CORS_EXPOSED_HEADERS" default_cors.exposed_headers in
  let allow_credentials = parse_bool "CORS_ALLOW_CREDENTIALS" default_cors.allow_credentials in
  let max_age =
    match Sys.getenv_opt "CORS_MAX_AGE" with
    | Some value -> (
        try Some (int_of_string value)
        with _ -> default_cors.max_age
      )
    | None -> default_cors.max_age
  in
  
  Ok {
    allowed_origins;
    allowed_methods;
    allowed_headers;
    exposed_headers;
    allow_credentials;
    max_age;
  }

(** Parse limits configuration *)
let parse_limits_config env =
  let default_limits = default_limits_config env in
  
  let request_timeout = parse_float "REQUEST_TIMEOUT" default_limits.request_timeout in
  let body_size_limit = parse_int "BODY_SIZE_LIMIT" default_limits.body_size_limit in
  let header_size_limit = parse_int "HEADER_SIZE_LIMIT" default_limits.header_size_limit in
  let upload_size_limit = parse_int "UPLOAD_SIZE_LIMIT" default_limits.upload_size_limit in
  
  let websocket_timeout =
    match Sys.getenv_opt "WEBSOCKET_TIMEOUT" with
    | Some value -> (
        try Some (float_of_string value)
        with _ -> default_limits.websocket_timeout
      )
    | None -> default_limits.websocket_timeout
  in
  
  let rate_limit_window =
    match Sys.getenv_opt "RATE_LIMIT_WINDOW" with
    | Some value -> (
        try Some (float_of_string value)
        with _ -> default_limits.rate_limit_window
      )
    | None -> default_limits.rate_limit_window
  in
  
  let rate_limit_max_requests =
    match Sys.getenv_opt "RATE_LIMIT_MAX_REQUESTS" with
    | Some value -> (
        try Some (int_of_string value)
        with _ -> default_limits.rate_limit_max_requests
      )
    | None -> default_limits.rate_limit_max_requests
  in
  
  let keep_alive_timeout = parse_float "KEEP_ALIVE_TIMEOUT" default_limits.keep_alive_timeout in
  
  let connection_limit =
    match Sys.getenv_opt "CONNECTION_LIMIT" with
    | Some value -> (
        try Some (int_of_string value)
        with _ -> default_limits.connection_limit
      )
    | None -> default_limits.connection_limit
  in
  
  (* Validate limits *)
  if request_timeout <= 0.0 then
    Error (`Invalid_timeout "Request timeout must be positive")
  else if body_size_limit <= 0 then
    Error (`Invalid_limit "Body size limit must be positive")
  else if header_size_limit <= 0 then
    Error (`Invalid_limit "Header size limit must be positive")
  else if upload_size_limit <= 0 then
    Error (`Invalid_limit "Upload size limit must be positive")
  else
    Ok {
      request_timeout;
      body_size_limit;
      header_size_limit;
      upload_size_limit;
      websocket_timeout;
      rate_limit_window;
      rate_limit_max_requests;
      keep_alive_timeout;
      connection_limit;
    }

(** Parse complete server configuration from environment *)
let parse_env_config () : (server_config, [> config_error]) result =
  try
    let* env = get_environment () in
    let* network = parse_network_config env in
    let* tls = parse_tls_config env in
    let* cors = parse_cors_config env in
    let* limits = parse_limits_config env in
    
    let debug = parse_bool "DEBUG" (env = Development || env = Test) in
    let log_level =
      match Sys.getenv_opt "LOG_LEVEL" with
      | Some level -> level
      | None -> (
          match env with
          | Development -> "debug"
          | Test -> "info"
          | Staging -> "info"
          | Production -> "warn"
        )
    in
    let server_name =
      match Sys.getenv_opt "SERVER_NAME" with
      | Some name -> name
      | None -> "chaufr"
    in
    let graceful_shutdown_timeout = parse_float "GRACEFUL_SHUTDOWN_TIMEOUT" 30.0 in
    
    Ok {
      network;
      tls;
      cors;
      limits;
      environment = env;
      debug;
      log_level;
      server_name;
      graceful_shutdown_timeout;
    }
  with exn ->
    Error (`Environment_error (Printf.sprintf "Failed to parse environment: %s" (Printexc.to_string exn)))

(** Get server configuration *)
let get_config () : (server_config, [> config_error]) result =
  parse_env_config ()

(** Validate server configuration *)
let validate_config config =
  let errors = ref [] in
  
  (* Validate network *)
  if config.network.port < 1 || config.network.port > 65535 then
    errors := (Printf.sprintf "Invalid port: %d" config.network.port) :: !errors;
  
  if String.trim config.network.interface = "" then
    errors := "Interface cannot be empty" :: !errors;
  
  if config.network.backlog < 1 then
    errors := "Backlog must be at least 1" :: !errors;
  
  (* Validate TLS *)
  if config.tls.enabled then (
    if config.tls.certificate_path = None then
      errors := "TLS enabled but certificate path not set" :: !errors;
    if config.tls.private_key_path = None then
      errors := "TLS enabled but private key path not set" :: !errors;
  );
  
  (* Validate CORS - warn if production has wildcard or empty origins *)
  if config.environment = Production then (
    if List.mem "*" config.cors.allowed_origins then
      errors := "Production CORS cannot use wildcard '*' origin" :: !errors;
    if config.cors.allowed_origins = [] then
      Printf.printf "[Warning] Production CORS has no allowed origins configured\n";
  );
  
  (* Validate limits *)
  if config.limits.request_timeout <= 0.0 then
    errors := "Request timeout must be positive" :: !errors;
  
  if config.limits.body_size_limit <= 0 then
    errors := "Body size limit must be positive" :: !errors;
  
  if config.limits.header_size_limit <= 0 then
    errors := "Header size limit must be positive" :: !errors;
  
  if config.limits.upload_size_limit <= 0 then
    errors := "Upload size limit must be positive" :: !errors;
  
  if List.length !errors > 0 then
    Error (`Environment_error (String.concat "; " !errors))
  else
    Ok config

(** Get validated configuration *)
let get_validated_config () =
  let* config = get_config () in
  validate_config config

(** Log configuration *)
let log_config config =
  let env_name = match config.environment with
    | Development -> "Development"
    | Staging -> "Staging"
    | Production -> "Production"
    | Test -> "Test"
  in
  
  Printf.printf "[Config] Server Configuration:\n";
  Printf.printf "  Environment: %s\n" env_name;
  Printf.printf "  Server Name: %s\n" config.server_name;
  Printf.printf "  Debug Mode: %b\n" config.debug;
  Printf.printf "  Log Level: %s\n" config.log_level;
  Printf.printf "  Graceful Shutdown Timeout: %.1fs\n" config.graceful_shutdown_timeout;
  
  Printf.printf "[Config] Network Configuration:\n";
  Printf.printf "  Port: %d\n" config.network.port;
  Printf.printf "  Interface: %s\n" config.network.interface;
  Printf.printf "  Backlog: %d\n" config.network.backlog;
  Printf.printf "  IPv6 Enabled: %b\n" config.network.enable_ipv6;
  
  Printf.printf "[Config] TLS Configuration:\n";
  Printf.printf "  Enabled: %b\n" config.tls.enabled;
  if config.tls.enabled then (
    Printf.printf "  Certificate: %s\n" (Option.value ~default:"<not set>" config.tls.certificate_path);
    Printf.printf "  Private Key: %s\n" (Option.value ~default:"<not set>" config.tls.private_key_path);
    Printf.printf "  Chain: %s\n" (Option.value ~default:"<not set>" config.tls.certificate_chain_path);
    Printf.printf "  Min TLS Version: %s\n" config.tls.min_tls_version;
    Printf.printf "  HSTS Enabled: %b\n" config.tls.hsts_enabled;
    if config.tls.hsts_enabled then (
      Printf.printf "  HSTS Max Age: %ds\n" config.tls.hsts_max_age;
      Printf.printf "  HSTS Include Subdomains: %b\n" config.tls.hsts_include_subdomains;
      Printf.printf "  HSTS Preload: %b\n" config.tls.hsts_preload;
    );
  );
  
  Printf.printf "[Config] CORS Configuration:\n";
  Printf.printf "  Allowed Origins: %s\n" (String.concat ", " config.cors.allowed_origins);
  Printf.printf "  Allowed Methods: %s\n" (String.concat ", " config.cors.allowed_methods);
  Printf.printf "  Allowed Headers: %s\n" (String.concat ", " config.cors.allowed_headers);
  Printf.printf "  Exposed Headers: %s\n" (String.concat ", " config.cors.exposed_headers);
  Printf.printf "  Allow Credentials: %b\n" config.cors.allow_credentials;
  Printf.printf "  Max Age: %s\n" (match config.cors.max_age with Some age -> string_of_int age ^ "s" | None -> "not set");
  
  Printf.printf "[Config] Request Limits:\n";
  Printf.printf "  Request Timeout: %.1fs\n" config.limits.request_timeout;
  Printf.printf "  Body Size Limit: %d bytes (%.2f MB)\n" config.limits.body_size_limit 
    (float_of_int config.limits.body_size_limit /. (1024.0 *. 1024.0));
  Printf.printf "  Header Size Limit: %d bytes (%.2f KB)\n" config.limits.header_size_limit
    (float_of_int config.limits.header_size_limit /. 1024.0);
  Printf.printf "  Upload Size Limit: %d bytes (%.2f MB)\n" config.limits.upload_size_limit
    (float_of_int config.limits.upload_size_limit /. (1024.0 *. 1024.0));
  Printf.printf "  WebSocket Timeout: %s\n" 
    (match config.limits.websocket_timeout with Some t -> Printf.sprintf "%.1fs" t | None -> "not set");
  Printf.printf "  Rate Limit Window: %s\n"
    (match config.limits.rate_limit_window with Some w -> Printf.sprintf "%.1fs" w | None -> "disabled");
  Printf.printf "  Rate Limit Max Requests: %s\n"
    (match config.limits.rate_limit_max_requests with Some r -> string_of_int r | None -> "disabled");
  Printf.printf "  Keep-Alive Timeout: %.1fs\n" config.limits.keep_alive_timeout;
  Printf.printf "  Connection Limit: %s\n"
    (match config.limits.connection_limit with Some l -> string_of_int l | None -> "unlimited")

(** Convert configuration error to string *)
let error_to_string = function
  | `Invalid_port msg -> Printf.sprintf "Invalid port: %s" msg
  | `Invalid_interface msg -> Printf.sprintf "Invalid interface: %s" msg
  | `Invalid_timeout msg -> Printf.sprintf "Invalid timeout: %s" msg
  | `Invalid_limit msg -> Printf.sprintf "Invalid limit: %s" msg
  | `Missing_field field -> Printf.sprintf "Missing required field: %s" field
  | `Invalid_tls_config msg -> Printf.sprintf "Invalid TLS configuration: %s" msg
  | `Environment_error msg -> Printf.sprintf "Environment error: %s" msg
  | `Invalid_cors_config msg -> Printf.sprintf "Invalid CORS configuration: %s" msg

(** Helper to get port and interface for Dream.run *)
let get_network_params config =
  (config.network.port, config.network.interface)

(** Helper to check if HTTPS is enabled *)
let is_https_enabled config =
  config.tls.enabled

(** Helper to get CORS origins as a list *)
let get_cors_origins config =
  config.cors.allowed_origins

(** Helper to build HSTS header value *)
let get_hsts_header config =
  if config.tls.hsts_enabled then
    let parts = [
      Printf.sprintf "max-age=%d" config.tls.hsts_max_age;
    ] in
    let parts = if config.tls.hsts_include_subdomains then "includeSubDomains" :: parts else parts in
    let parts = if config.tls.hsts_preload then "preload" :: parts else parts in
    Some (String.concat "; " parts)
  else
    None
