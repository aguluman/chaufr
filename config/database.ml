(* Database Configuration Module *)
(* Handles environment-specific database configurations, URL parsing, and pool settings *)

(** Environment types for database configuration *)
type environment =
  | Development
  | Staging
  | Production
  | Test

(** Database pool configuration *)
type pool_config = {
  min_size : int;          (* Minimum connections in pool *)
  max_size : int;          (* Maximum connections in pool *)
  max_idle_time : float;   (* Maximum idle time in seconds *)
  connection_timeout : float; (* Connection timeout in seconds *)
  query_timeout : float;   (* Query timeout in seconds *)
  acquire_timeout : float; (* Timeout for acquiring connection from pool *)
}

(** Database configuration *)
type db_config = {
  host : string;
  port : int;
  database : string;
  user : string;
  password : string;
  pool : pool_config;
  environment : environment;
  ssl_mode : string option;
  application_name : string;
  connect_timeout : int;
  statement_timeout : int; (* in milliseconds *)
}

(** Configuration errors *)
type config_error =
  [ `Invalid_url of string
  | `Missing_field of string
  | `Invalid_port of string
  | `Invalid_timeout of string
  | `Invalid_pool_size of string
  | `Environment_error of string
  ]

(** Monadic bind for Result type *)
let ( let* ) = Result.bind

(** Default pool configurations per environment *)
let default_pool_config = function
  | Development -> {
      min_size = 2;
      max_size = 10;
      max_idle_time = 600.0;  (* 10 minutes *)
      connection_timeout = 30.0;
      query_timeout = 60.0;
      acquire_timeout = 10.0;
    }
  | Staging -> {
      min_size = 5;
      max_size = 20;
      max_idle_time = 300.0;  (* 5 minutes *)
      connection_timeout = 20.0;
      query_timeout = 30.0;
      acquire_timeout = 5.0;
    }
  | Production -> {
      min_size = 10;
      max_size = 50;
      max_idle_time = 180.0;  (* 3 minutes *)
      connection_timeout = 10.0;
      query_timeout = 30.0;
      acquire_timeout = 5.0;
    }
  | Test -> {
      min_size = 1;
      max_size = 5;
      max_idle_time = 120.0;
      connection_timeout = 5.0;
      query_timeout = 10.0;
      acquire_timeout = 2.0;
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

(** Parse database URL according to PostgreSQL connection string format *)
let parse_database_url url : (db_config, [> config_error]) result =
  try
    (* PostgreSQL URL format: postgresql://[user[:password]@][host][:port][/database][?params] *)
    let uri = Uri.of_string url in
    
    (* Validate scheme *)
    let scheme = Uri.scheme uri in
    if scheme <> Some "postgresql" && scheme <> Some "postgres" then
      Error (`Invalid_url "URL must start with postgresql:// or postgres://")
    else
      
      (* Extract components with defaults *)
      let host = Uri.host uri |> Option.value ~default:"localhost" in
      let port = Uri.port uri |> Option.value ~default:5432 in
      
      (* Extract database from path *)
      let database =
        match Uri.path uri with
        | "" | "/" -> "postgres"
        | path when String.length path > 1 ->
            String.sub path 1 (String.length path - 1)
        | _ -> "postgres"
      in
      
      (* Extract user and password from userinfo *)
      let user, password =
        match Uri.userinfo uri with
        | Some userinfo -> (
            match String.split_on_char ':' userinfo with
            | [u; p] -> (u, p)
            | [u] -> (u, "")
            | _ -> ("postgres", "")
          )
        | None -> ("postgres", "")
      in
      
      (* Get environment for default pool config *)
      let env_result = get_environment () in
      let env = match env_result with Ok e -> e | Error _ -> Development in
      
      (* Get pool config from environment or use defaults *)
      let pool = default_pool_config env in
      
      (* Extract SSL mode from query parameters *)
      let ssl_mode = Uri.get_query_param uri "sslmode" in
      
      Ok {
        host;
        port;
        database;
        user;
        password;
        pool;
        environment = env;
        ssl_mode;
        application_name = "chaufr";
        connect_timeout = 10;
        statement_timeout = 30000; (* 30 seconds *)
      }
  with exn ->
    Error (`Invalid_url (Printf.sprintf "Failed to parse URL: %s" (Printexc.to_string exn)))

(** Parse individual environment variables *)
let parse_env_config () : (db_config, [> config_error]) result =
  try
    (* Helper to get environment variable *)
    let get_env key default =
      match Sys.getenv_opt key with
      | Some value -> value
      | None -> default
    in
    
    let get_env_required key fallback_key =
      match Sys.getenv_opt key with
      | Some value -> Ok value
      | None -> (
          match Sys.getenv_opt fallback_key with
          | Some value -> Ok value
          | None -> Error (`Missing_field (Printf.sprintf "%s or %s is required" key fallback_key))
        )
    in
    
    (* Parse required fields *)
    let* host = get_env_required "POSTGRESQL_ADDON_HOST" "DB_HOST" in
    let* database = get_env_required "POSTGRESQL_ADDON_DB" "DB_NAME" in
    let* user = get_env_required "POSTGRESQL_ADDON_USER" "DB_USER" in
    let* password = get_env_required "POSTGRESQL_ADDON_PASSWORD" "DB_PASSWORD" in
    
    (* Parse port *)
    let port_str = get_env "POSTGRESQL_ADDON_PORT" (get_env "DB_PORT" "5432") in
    let* port =
      try Ok (int_of_string port_str)
      with _ -> Error (`Invalid_port port_str)
    in
    
    (* Get environment *)
    let* env = get_environment () in
    
    (* Parse pool configuration with environment-specific overrides *)
    let default_pool = default_pool_config env in
    
    let parse_int key default =
      match Sys.getenv_opt key with
      | Some value -> (
          try int_of_string value
          with _ -> default
        )
      | None -> default
    in
    
    let parse_float key default =
      match Sys.getenv_opt key with
      | Some value -> (
          try float_of_string value
          with _ -> default
        )
      | None -> default
    in
    
    let pool = {
      min_size = parse_int "DB_POOL_MIN_SIZE" default_pool.min_size;
      max_size = parse_int "POSTGRESQL_ADDON_CONNECTION_POOL" 
                   (parse_int "DB_POOL_MAX_SIZE" default_pool.max_size);
      max_idle_time = parse_float "DB_POOL_MAX_IDLE_TIME" default_pool.max_idle_time;
      connection_timeout = parse_float "DB_CONNECTION_TIMEOUT" default_pool.connection_timeout;
      query_timeout = parse_float "DB_QUERY_TIMEOUT" default_pool.query_timeout;
      acquire_timeout = parse_float "DB_ACQUIRE_TIMEOUT" default_pool.acquire_timeout;
    } in
    
    (* Validate pool configuration *)
    if pool.min_size > pool.max_size then
      Error (`Invalid_pool_size "min_size cannot be greater than max_size")
    else if pool.max_size <= 0 then
      Error (`Invalid_pool_size "max_size must be positive")
    else
      
      let ssl_mode = Sys.getenv_opt "DB_SSL_MODE" in
      let connect_timeout = parse_int "DB_CONNECT_TIMEOUT" 10 in
      let statement_timeout = parse_int "DB_STATEMENT_TIMEOUT" 30000 in
      
      Ok {
        host;
        port;
        database;
        user;
        password;
        pool;
        environment = env;
        ssl_mode;
        application_name = get_env "DB_APPLICATION_NAME" "chaufr";
        connect_timeout;
        statement_timeout;
      }
  with
  | exn ->
      Error (`Environment_error (Printf.sprintf "Failed to parse environment: %s" (Printexc.to_string exn)))

(** Get database configuration (tries DATABASE_URL first, then individual env vars) *)
let get_config () : (db_config, [> config_error]) result =
  match Sys.getenv_opt "DATABASE_URL" with
  | Some url -> parse_database_url url
  | None -> parse_env_config ()

(** Build PostgreSQL connection URL from config *)
let to_connection_url config =
  let base = Printf.sprintf "postgresql://%s:%s@%s:%d/%s"
    config.user
    config.password
    config.host
    config.port
    config.database
  in
  
  (* Add query parameters *)
  let params = [] in
  let params = 
    match config.ssl_mode with
    | Some mode -> ("sslmode", mode) :: params
    | None -> params
  in
  let params = ("application_name", config.application_name) :: params in
  let params = ("connect_timeout", string_of_int config.connect_timeout) :: params in
  
  if params = [] then base
  else
    let query_string = 
      params
      |> List.map (fun (k, v) -> Printf.sprintf "%s=%s" k v)
      |> String.concat "&"
    in
    base ^ "?" ^ query_string

(** Mask sensitive information for logging *)
let mask_password config =
  { config with password = "***" }

(** Get environment-specific configuration details *)
let get_environment_info config =
  let env_name = match config.environment with
    | Development -> "Development"
    | Staging -> "Staging"
    | Production -> "Production"
    | Test -> "Test"
  in
  Printf.sprintf "Environment: %s" env_name

(** Validate database configuration *)
let validate_config config =
  let errors = ref [] in
  
  (* Validate host *)
  if String.trim config.host = "" then
    errors := "Host cannot be empty" :: !errors;
  
  (* Validate port *)
  if config.port < 1 || config.port > 65535 then
    errors := (Printf.sprintf "Invalid port: %d (must be 1-65535)" config.port) :: !errors;
  
  (* Validate database name *)
  if String.trim config.database = "" then
    errors := "Database name cannot be empty" :: !errors;
  
  (* Validate user *)
  if String.trim config.user = "" then
    errors := "User cannot be empty" :: !errors;
  
  (* Validate pool configuration *)
  if config.pool.min_size < 0 then
    errors := "Pool min_size cannot be negative" :: !errors;
  
  if config.pool.max_size <= 0 then
    errors := "Pool max_size must be positive" :: !errors;
  
  if config.pool.min_size > config.pool.max_size then
    errors := "Pool min_size cannot be greater than max_size" :: !errors;
  
  (* Validate timeouts *)
  if config.pool.connection_timeout <= 0.0 then
    errors := "Connection timeout must be positive" :: !errors;
  
  if config.pool.query_timeout <= 0.0 then
    errors := "Query timeout must be positive" :: !errors;
  
  if List.length !errors > 0 then
    Error (`Environment_error (String.concat "; " !errors))
  else
    Ok config

(** Get validated configuration *)
let get_validated_config () =
  let* config = get_config () in
  validate_config config

(** Log configuration (with masked password) *)
let log_config config =
  let masked = mask_password config in
  Printf.printf "[Config] Database Configuration:\n";
  Printf.printf "  %s\n" (get_environment_info masked);
  Printf.printf "  Host: %s:%d\n" masked.host masked.port;
  Printf.printf "  Database: %s\n" masked.database;
  Printf.printf "  User: %s\n" masked.user;
  Printf.printf "  Password: %s\n" masked.password;
  Printf.printf "  Application: %s\n" masked.application_name;
  Printf.printf "  SSL Mode: %s\n" (Option.value ~default:"disable" masked.ssl_mode);
  Printf.printf "  Connect Timeout: %ds\n" masked.connect_timeout;
  Printf.printf "  Statement Timeout: %dms\n" masked.statement_timeout;
  Printf.printf "[Config] Pool Configuration:\n";
  Printf.printf "  Min Size: %d\n" masked.pool.min_size;
  Printf.printf "  Max Size: %d\n" masked.pool.max_size;
  Printf.printf "  Max Idle Time: %.1fs\n" masked.pool.max_idle_time;
  Printf.printf "  Connection Timeout: %.1fs\n" masked.pool.connection_timeout;
  Printf.printf "  Query Timeout: %.1fs\n" masked.pool.query_timeout;
  Printf.printf "  Acquire Timeout: %.1fs\n" masked.pool.acquire_timeout

(** Convert configuration error to string *)
let error_to_string = function
  | `Invalid_url msg -> Printf.sprintf "Invalid database URL: %s" msg
  | `Missing_field field -> Printf.sprintf "Missing required field: %s" field
  | `Invalid_port port -> Printf.sprintf "Invalid port number: %s" port
  | `Invalid_timeout timeout -> Printf.sprintf "Invalid timeout value: %s" timeout
  | `Invalid_pool_size msg -> Printf.sprintf "Invalid pool size: %s" msg
  | `Environment_error msg -> Printf.sprintf "Environment error: %s" msg
