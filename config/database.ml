(* Database Configuration Module *)
(* Handles environment-specific database configurations, URL parsing, and pool settings *)

(** Import utility modules *)
module Env = Util.Environment
module Parse = Util.Parsing
module Validate = Util.Validation.Config
module Helpers = Util.Config_helpers

(** Environment types for database configuration *)
type environment = Env.t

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
  | `Invalid_field of string
  ]

(** Monadic bind for Result type *)
let ( let* ) = Helpers.( let* )

(** Default pool configurations per environment *)
let default_pool_config = function
  | Env.Development -> {
      min_size = 2;
      max_size = 10;
      max_idle_time = 600.0;  (* 10 minutes *)
      connection_timeout = 30.0;
      query_timeout = 60.0;
      acquire_timeout = 10.0;
    }
  | Env.Staging -> {
      min_size = 5;
      max_size = 20;
      max_idle_time = 300.0;  (* 5 minutes *)
      connection_timeout = 20.0;
      query_timeout = 30.0;
      acquire_timeout = 5.0;
    }
  | Env.Production -> {
      min_size = 10;
      max_size = 50;
      max_idle_time = 180.0;  (* 3 minutes *)
      connection_timeout = 10.0;
      query_timeout = 30.0;
      acquire_timeout = 5.0;
    }
  | Env.Test -> {
      min_size = 1;
      max_size = 5;
      max_idle_time = 120.0;
      connection_timeout = 5.0;
      query_timeout = 10.0;
      acquire_timeout = 2.0;
    }

(** Get environment from string - use utility module *)
let environment_of_string = Env.of_string

(** Get current environment from ENV variable - use utility module *)
let get_environment = Env.get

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
    (* Parse required fields using utility module *)
    let* host = Parse.get_env_required "POSTGRESQL_ADDON_HOST" "DB_HOST" in
    let* database = Parse.get_env_required "POSTGRESQL_ADDON_DB" "DB_NAME" in
    let* user = Parse.get_env_required "POSTGRESQL_ADDON_USER" "DB_USER" in
    let* password = Parse.get_env_required "POSTGRESQL_ADDON_PASSWORD" "DB_PASSWORD" in
    
    (* Parse port using utility module *)
    let port_str = Parse.get_env_with_fallback "POSTGRESQL_ADDON_PORT" "DB_PORT" "5432" in
    let* port = Validate.validate_port_string port_str in
    
    (* Get environment *)
    let* env = get_environment () in
    
    (* Parse pool configuration with environment-specific overrides *)
    let default_pool = default_pool_config env in
    
    let pool = {
      min_size = Parse.parse_int "DB_POOL_MIN_SIZE" default_pool.min_size;
      max_size = Parse.parse_int "POSTGRESQL_ADDON_CONNECTION_POOL" 
                   (Parse.parse_int "DB_POOL_MAX_SIZE" default_pool.max_size);
      max_idle_time = Parse.parse_float "DB_POOL_MAX_IDLE_TIME" default_pool.max_idle_time;
      connection_timeout = Parse.parse_float "DB_CONNECTION_TIMEOUT" default_pool.connection_timeout;
      query_timeout = Parse.parse_float "DB_QUERY_TIMEOUT" default_pool.query_timeout;
      acquire_timeout = Parse.parse_float "DB_ACQUIRE_TIMEOUT" default_pool.acquire_timeout;
    } in
    
    (* Validate pool configuration using utility module *)
    let* () = Validate.validate_pool_size ~min_size:pool.min_size ~max_size:pool.max_size in
      
    let ssl_mode = Sys.getenv_opt "DB_SSL_MODE" in
    let connect_timeout = Parse.parse_int "DB_CONNECT_TIMEOUT" 10 in
    let statement_timeout = Parse.parse_int "DB_STATEMENT_TIMEOUT" 30000 in
    
    Ok {
      host;
      port;
      database;
      user;
      password;
      pool;
      environment = env;
      ssl_mode;
      application_name = Parse.parse_string "DB_APPLICATION_NAME" "chaufr";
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
  Printf.sprintf "Environment: %s" (Env.to_string config.environment)

(** Validate database configuration *)
let validate_config config =
  let errors = ref [] in
  
  (* Validate host using utility module *)
  (match Validate.validate_host config.host with
   | Ok _ -> ()
   | Error (`Invalid_field msg) -> errors := msg :: !errors);
  
  (* Validate port using utility module *)
  (match Validate.validate_port config.port with
   | Ok _ -> ()
   | Error (`Invalid_port msg) -> errors := msg :: !errors);
  
  (* Validate database name using utility module *)
  (match Validate.validate_database_name config.database with
   | Ok _ -> ()
   | Error (`Invalid_field msg) -> errors := msg :: !errors);
  
  (* Validate user using utility module *)
  (match Validate.validate_username config.user with
   | Ok _ -> ()
   | Error (`Invalid_field msg) -> errors := msg :: !errors);
  
  (* Validate pool configuration using utility module *)
  (match Validate.validate_pool_size ~min_size:config.pool.min_size ~max_size:config.pool.max_size with
   | Ok _ -> ()
   | Error (`Invalid_pool_size msg) -> errors := msg :: !errors);
  
  (* Validate timeouts using utility module *)
  (match Validate.validate_timeout config.pool.connection_timeout with
   | Ok _ -> ()
   | Error (`Invalid_timeout msg) -> errors := msg :: !errors);
  
  (match Validate.validate_timeout config.pool.query_timeout with
   | Ok _ -> ()
   | Error (`Invalid_timeout msg) -> errors := msg :: !errors);
  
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
  | `Invalid_field msg -> Printf.sprintf "Invalid field: %s" msg
