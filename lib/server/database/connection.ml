open Lwt.Syntax

(* Configuration types *)
type db_config = {
  host : string;
  port : int;
  database : string;
  user : string;
  password : string;
  pool_size : int;
  log_level : string;
}

type connection_error =
  [ `Config_error of string
  | `Connection_error of string
  | `Pool_error of string
  ]

(* Simple connection pool using a queue and mutex *)
type pool = {
  connections : Caqti_lwt.connection Queue.t;
  mutex : Lwt_mutex.t;
  max_size : int;
  uri : Uri.t;
}

(* Global pool reference *)
let pool_ref : pool option ref = ref None

(* Parse configuration from environment variables *)
let parse_config () : (db_config, [> connection_error ]) result =
  try
    let get_env key default =
      match Sys.getenv_opt key with
      | Some value -> value
      | None -> default
    in
    let get_env_required key =
      match Sys.getenv_opt key with
      | Some value -> value
      | None -> (
          let fallback_key =
            match key with
            | "POSTGRESQL_ADDON_HOST" -> Some "DB_HOST"
            | "POSTGRESQL_ADDON_PORT" -> Some "DB_PORT"
            | "POSTGRESQL_ADDON_DB" -> Some "DB_NAME"
            | "POSTGRESQL_ADDON_USER" -> Some "DB_USER"
            | "POSTGRESQL_ADDON_PASSWORD" -> Some "DB_PASSWORD"
            | _ -> None
          in
          match fallback_key with
          | Some fallback -> get_env fallback ""
          | None -> "")
    in

    let host = get_env_required "POSTGRESQL_ADDON_HOST" in
    let port =
      try int_of_string (get_env "POSTGRESQL_ADDON_PORT" "5432")
      with _ -> 5432
    in
    let database = get_env_required "POSTGRESQL_ADDON_DB" in
    let user = get_env_required "POSTGRESQL_ADDON_USER" in
    let password = get_env_required "POSTGRESQL_ADDON_PASSWORD" in
    let pool_size =
      try int_of_string (get_env "POSTGRESQL_ADDON_CONNECTION_POOL" "20")
      with _ -> 20
    in
    let log_level = get_env "LOG_LEVEL" "info" in

    (* Validate required fields *)
    if host = "" then Error (`Config_error "POSTGRESQL_ADDON_HOST is required")
    else if database = "" then
      Error (`Config_error "POSTGRESQL_ADDON_DB is required")
    else if user = "" then
      Error (`Config_error "POSTGRESQL_ADDON_USER is required")
    else if password = "" then
      Error (`Config_error "POSTGRESQL_ADDON_PASSWORD is required")
    else Ok { host; port; database; user; password; pool_size; log_level }
  with exn ->
    Error (`Config_error ("Failed to parse config: " ^ Printexc.to_string exn))

(* Parse configuration from DATABASE_URL if available *)
let parse_database_url url =
  try
    let uri = Uri.of_string url in
    let host = Uri.host uri |> Option.value ~default:"localhost" in
    let port = Uri.port uri |> Option.value ~default:5432 in
    let database =
      match Uri.path uri with
      | "" | "/" -> "postgres"
      | path -> String.sub path 1 (String.length path - 1)
    in
    let userinfo = Uri.userinfo uri |> Option.value ~default:"" in
    let user, password =
      match String.split_on_char ':' userinfo with
      | [ u; p ] -> (u, p)
      | [ u ] -> (u, "")
      | _ -> ("postgres", "")
    in
    let pool_size =
      try int_of_string (Sys.getenv "POSTGRESQL_ADDON_CONNECTION_POOL")
      with _ -> 20
    in
    let log_level =
      match Sys.getenv_opt "LOG_LEVEL" with
      | Some level -> level
      | None -> "info"
    in
    Ok { host; port; database; user; password; pool_size; log_level }
  with exn ->
    Error
      (`Config_error ("Failed to parse DATABASE_URL: " ^ Printexc.to_string exn))

(* Get configuration from environment *)
let get_config () : (db_config, [> connection_error ]) result =
  match Sys.getenv_opt "DATABASE_URL" with
  | Some url -> parse_database_url url
  | None -> parse_config ()

(* Build PostgreSQL URI from config *)
let build_uri config =
  Printf.sprintf "postgresql://%s:%s@%s:%d/%s" config.user config.password
    config.host config.port config.database


(* Create a single connection *)
let create_connection (uri : Uri.t) :
    ((module Caqti_lwt.CONNECTION), [> connection_error ]) result Lwt.t =
  let* result = Caqti_lwt_unix.connect uri in
  match result with
  | Ok (module Connection : Caqti_lwt.CONNECTION) ->
      Lwt.return (Ok (module Connection : Caqti_lwt.CONNECTION))
  | Error err ->
      let error_msg = Caqti_error.show err in
      Lwt.return (Error (`Connection_error error_msg))

(* Create connection pool *)
let create_pool config : (pool, [> connection_error ]) result Lwt.t =
  let uri_string = build_uri config in
  let uri = Uri.of_string uri_string in

  let pool =
    {
      connections = Queue.create ();
      mutex = Lwt_mutex.create ();
      max_size = config.pool_size;
      uri;
    }
  in

  (* Pre-populate with one connection to test *)
  let* test_conn_result = create_connection uri in
  match test_conn_result with
  | Error err -> Lwt.return (Error err)
  | Ok connection ->
      Queue.add connection pool.connections;
      Lwt.return (Ok pool)

(* Get a connection from the pool *)
let get_connection pool =
  let* () = Lwt_mutex.lock pool.mutex in
  let queue_size = Queue.length pool.connections in
  let result =
    if Queue.is_empty pool.connections then (
      (* Create new connection if pool is empty *)
      let* conn_result = create_connection pool.uri in
      Lwt_mutex.unlock pool.mutex;
      (* Emit pool metrics: 0 idle, assuming 1 active *)
      Telemetry.Database_metrics.emit_pool_metrics ~active:1 ~idle:0 ~total:pool.max_size ();
      Lwt.return conn_result)
    else
      let connection = Queue.take pool.connections in
      Lwt_mutex.unlock pool.mutex;
      (* Emit pool metrics *)
      let idle = queue_size - 1 in
      let active = pool.max_size - idle in
      Telemetry.Database_metrics.emit_pool_metrics ~active ~idle ~total:pool.max_size ();
      Lwt.return (Ok connection)
  in
  result

(* Return a connection to the pool *)
let return_connection pool connection =
  let* () = Lwt_mutex.lock pool.mutex in
  if Queue.length pool.connections < pool.max_size then
    Queue.add connection pool.connections;
  let queue_size = Queue.length pool.connections in
  Lwt_mutex.unlock pool.mutex;
  (* Emit pool metrics *)
  let idle = queue_size in
  let active = pool.max_size - idle in
  Telemetry.Database_metrics.emit_pool_metrics ~active ~idle ~total:pool.max_size ();
  Lwt.return ()

(* Initialize the connection pool *)
let init () : (unit, [> connection_error ]) result Lwt.t =
  let* config_result = Lwt.return (get_config ()) in
  match config_result with
  | Error err -> Lwt.return (Error err)
  | Ok config -> (
      let* pool_result = create_pool config in
      match pool_result with
      | Ok pool ->
          pool_ref := Some pool;
          Lwt.return (Ok ())
      | Error err -> Lwt.return (Error err))

(* Get the current pool *)
let get_pool () : (pool, [> connection_error ]) result =
  match !pool_ref with
  | Some pool -> Ok pool
  | None ->
      Error
        (`Pool_error
           "Database pool not initialized. Call Connection.init() first.")

(* Execute a query with automatic connection handling *)
let with_connection f =
  match get_pool () with
  | Error err -> Lwt.return (Error err)
  | Ok pool -> (
      let* conn_result = get_connection pool in
      match conn_result with
      | Error err -> Lwt.return (Error err)
      | Ok connection ->
          Lwt.finalize
            (fun () ->
              let* result = f connection in
              Lwt.return (Ok result))
            (fun () -> return_connection pool connection))

(* Ping database *)
let ping_database () : (string, [> connection_error ]) result Lwt.t =
  let ping_query =
    let open Caqti_request.Infix in
    (Caqti_type.unit ->! Caqti_type.int) @@ "SELECT 1"
  in
  with_connection (fun connection ->
      let module Connection = (val connection : Caqti_lwt.CONNECTION) in
      let* result = Connection.find ping_query () in
      match result with
      | Ok 1 -> Lwt.return "Database ping successful"
      | Ok n -> 
          let src = Logs.Src.create "database.ping" in
          Logs.warn ~src (fun m -> m "Database ping returned unexpected value: %d (expected 1)" n);
          Lwt.return "Database ping returned unexpected value"
      | Error err -> Lwt.fail (Caqti_error.Exn err))

(* Get database info *)
let get_database_info () : (string, [> connection_error ]) result Lwt.t =
  let version_query =
    let open Caqti_request.Infix in
    (Caqti_type.unit ->! Caqti_type.string) @@ "SELECT version()"
  in
  with_connection (fun connection ->
      let module Connection = (val connection : Caqti_lwt.CONNECTION) in
      let* result = Connection.find version_query () in
      match result with
      | Ok version -> Lwt.return version
      | Error err -> Lwt.fail (Caqti_error.Exn err))

(* Health check functions *)
let check_pool_health () : (string, [> connection_error ]) result Lwt.t =
  match get_pool () with
  | Error err -> Lwt.return (Error err)
  | Ok _pool -> Lwt.return (Ok "Pool connection successful")

let get_health_status () : (string, [> connection_error ]) result Lwt.t =
  let* pool_health = check_pool_health () in
  match pool_health with
  | Error err -> Lwt.return (Error err)
  | Ok _pool_msg -> (
      let* ping_result = ping_database () in
      match ping_result with
      | Error err -> Lwt.return (Error err)
      | Ok ping_msg -> (
          let* info_result = get_database_info () in
          match info_result with
          | Error err -> Lwt.return (Error err)
          | Ok version ->
              let status =
                Printf.sprintf "Database Health: OK\nPing: %s\nVersion: %s"
                  ping_msg version
              in
              Lwt.return (Ok status)))

(* Cleanup function *)
let close () : unit Lwt.t =
  match !pool_ref with
  | Some pool ->
      let src = Logs.Src.create "database.pool" in
      Logs.info ~src (fun m -> m "Closing database connection pool");
      let* () = Lwt_mutex.lock pool.mutex in
      Queue.clear pool.connections;
      Lwt_mutex.unlock pool.mutex;
      pool_ref := None;
      Lwt.return ()
  | None -> Lwt.return ()

(* Convert connection errors to strings *)
let error_to_string = function
  | `Config_error msg -> "Configuration Error: " ^ msg
  | `Connection_error msg -> "Connection Error: " ^ msg
  | `Pool_error msg -> "Pool Error: " ^ msg

(* Utility function for Dream integration *)
let or_fail_lwt result_lwt =
  let* result = result_lwt in
  match result with
  | Ok value -> Lwt.return value
  | Error err -> Lwt.fail_with (error_to_string err)
