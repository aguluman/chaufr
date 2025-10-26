open Lwt.Syntax
open Connection

type migration_direction =
  | Up
  | Down

type migration = {
  id : string;
  name : string;
  up_sql : string;
  down_sql : string;
  checksum : string;
  created_at : string; (* ISO 8601 timestamp *)
}

type migration_error =
  [ `Migration_error of string
  | `Validation_error of string
  | `Rollback_error of string
  | `Checksum_mismatch of string * string (* expected, actual *)
  ]

type migration_status =
  | Pending
  | Applied
  | Failed

type migration_record = {
  migration_id : string;
  migration_name : string;
  checksum : string;
  applied_at : string;
  execution_time_ms : int;
}

(* Logging with telemetry *)
let src = Logs.Src.create "database.migrations"

(* Checksum calculation for migration integrity *)
let calculate_checksum content = Digest.string content |> Digest.to_hex

(* Migration tracking table schema *)
let create_schema_migrations_table_sql =
  {|
CREATE TABLE IF NOT EXISTS schema_migrations (
    migration_id varchar(255) PRIMARY KEY,
    migration_name varchar(255) NOT NULL,
    checksum varchar(64) NOT NULL,
    applied_at timestamptz DEFAULT now(),
    execution_time_ms integer NOT NULL,
    created_at timestamptz DEFAULT now()
);
|}

let create_idx_schema_migrations_applied_at_sql =
  {|
CREATE INDEX IF NOT EXISTS idx_schema_migrations_applied_at
ON schema_migrations(applied_at);
|}

(* Helper to unwrap connection-layer result:
   with_connection returns (inner_result, conn_error) result Lwt.t,
   where inner_result itself is ('a, migration_error) result.
   run_with_connection converts conn-level errors into our migration_error
   and returns the inner result directly. *)
let run_with_connection f =
  let* res = with_connection f in
  match res with
  | Ok inner -> Lwt.return inner
  | Error conn_err ->
      (* map connection errors to our migration_error *)
      let msg =
        try Connection.error_to_string conn_err
        with _ ->
          (* conn_err may not be an exn at the type level; coerce for Printexc *)
          Printexc.to_string (Obj.magic conn_err : exn)
      in
      Lwt.return (Error (`Migration_error msg))

(* Create the migration tracking table *)
let create_migration_table () : (unit, [> migration_error ]) result Lwt.t =
  let create_table_query =
    let open Caqti_request.Infix in
    (Caqti_type.unit ->. Caqti_type.unit) create_schema_migrations_table_sql
  in
  let create_index_query =
    let open Caqti_request.Infix in
    (Caqti_type.unit ->. Caqti_type.unit)
      create_idx_schema_migrations_applied_at_sql
  in

  Lwt.catch
    (fun () ->
      run_with_connection (fun connection ->
          let module Conn = (val connection : Caqti_lwt.CONNECTION) in
          let* result = Conn.exec create_table_query () in
          match result with
          | Error err ->
              let error_msg = Caqti_error.show err in
              Logs.err ~src (fun m ->
                  m "Failed to create migration table: %s" error_msg);
              Lwt.return (Error (`Migration_error error_msg))
          | Ok () -> (
              (* create index separately to avoid multi-statement prepared SQL *)
              let* idx_result = Conn.exec create_index_query () in
              match idx_result with
              | Ok () ->
                  Logs.info ~src (fun m ->
                      m "Migration tracking table created successfully");
                  Lwt.return (Ok ())
              | Error err ->
                  let error_msg = Caqti_error.show err in
                  Logs.err ~src (fun m ->
                      m "Failed to create migration index: %s" error_msg);
                  Lwt.return (Error (`Migration_error error_msg)))))
    (fun exn ->
      let error_msg = Printexc.to_string exn in
      Logs.err ~src (fun m ->
          m "Exception creating migration table: %s" error_msg);
      Lwt.return (Error (`Migration_error error_msg)))

(* Check if a migration has been applied *)
let is_migration_applied migration_id :
    (bool, [> migration_error ]) result Lwt.t =
  let check_query =
    let open Caqti_request.Infix in
    (Caqti_type.string ->! Caqti_type.int)
      "SELECT COUNT(*) FROM schema_migrations WHERE migration_id = $1"
  in

  Lwt.catch
    (fun () ->
      run_with_connection (fun connection ->
          let module Conn = (val connection : Caqti_lwt.CONNECTION) in
          let* result = Conn.find check_query migration_id in
          match result with
          | Ok count -> Lwt.return (Ok (count > 0))
          | Error err ->
              Lwt.return (Error (`Migration_error (Caqti_error.show err)))))
    (fun exn ->
      let error_msg = Printexc.to_string exn in
      Lwt.return (Error (`Migration_error error_msg)))

(* Record a successful migration *)
let record_migration migration execution_time_ms :
    (unit, [> migration_error ]) result Lwt.t =
  let insert_query =
    let open Caqti_request.Infix in
    (Caqti_type.(t4 string string string int) ->. Caqti_type.unit)
      "INSERT INTO schema_migrations (migration_id, migration_name, checksum, \
       execution_time_ms) VALUES ($1, $2, $3, $4)"
  in

  Lwt.catch
    (fun () ->
      run_with_connection (fun connection ->
          let module Conn = (val connection : Caqti_lwt.CONNECTION) in
          let* result =
            Conn.exec insert_query
              ( migration.id,
                migration.name,
                migration.checksum,
                execution_time_ms )
          in
          match result with
          | Ok () ->
              Logs.info ~src (fun m -> m "Recorded migration: %s" migration.id);
              Lwt.return (Ok ())
          | Error err ->
              Lwt.return (Error (`Migration_error (Caqti_error.show err)))))
    (fun exn ->
      let error_msg = Printexc.to_string exn in
      Lwt.return (Error (`Migration_error error_msg)))

(* Remove migration record (for rollbacks) *)
let remove_migration_record migration_id :
    (unit, [> migration_error ]) result Lwt.t =
  let delete_query =
    let open Caqti_request.Infix in
    (Caqti_type.string ->. Caqti_type.unit)
      "DELETE FROM schema_migrations WHERE migration_id = $1"
  in

  Lwt.catch
    (fun () ->
      run_with_connection (fun connection ->
          let module Conn = (val connection : Caqti_lwt.CONNECTION) in
          let* result = Conn.exec delete_query migration_id in
          match result with
          | Ok () ->
              Logs.info ~src (fun m ->
                  m "Removed migration record: %s" migration_id);
              Lwt.return (Ok ())
          | Error err ->
              Lwt.return (Error (`Migration_error (Caqti_error.show err)))))
    (fun exn ->
      let error_msg = Printexc.to_string exn in
      Lwt.return (Error (`Migration_error error_msg)))

(* Validate migration checksum *)
let validate_migration_checksum migration :
    (unit, [> migration_error ]) result Lwt.t =
  let get_checksum_query =
    let open Caqti_request.Infix in
    (Caqti_type.string ->! Caqti_type.string)
      "SELECT checksum FROM schema_migrations WHERE migration_id = $1"
  in

  let* applied = is_migration_applied migration.id in
  match applied with
  | Error err -> Lwt.return (Error err)
  | Ok false -> Lwt.return (Ok ()) (* Not applied yet, no validation needed *)
  | Ok true ->
      Lwt.catch
        (fun () ->
          run_with_connection (fun connection ->
              let module Conn = (val connection : Caqti_lwt.CONNECTION) in
              let* result = Conn.find get_checksum_query migration.id in
              match result with
              | Ok stored_checksum ->
                  if stored_checksum = migration.checksum then
                    Lwt.return (Ok ())
                  else
                    Lwt.return
                      (Error
                         (`Checksum_mismatch
                            (migration.checksum, stored_checksum)))
              | Error err ->
                  Lwt.return (Error (`Migration_error (Caqti_error.show err)))))
        (fun exn ->
          let error_msg = Printexc.to_string exn in
          Lwt.return (Error (`Migration_error error_msg)))

(* Execute a single migration *)
let execute_migration migration direction :
    (int, [> migration_error ]) result Lwt.t =
  let sql =
    match direction with
    | Up -> migration.up_sql
    | Down -> migration.down_sql
  in

  let direction_str =
    match direction with
    | Up -> "UP"
    | Down -> "DOWN"
  in
  Logs.info ~src (fun m ->
      m "Executing migration %s (%s): %s" migration.id direction_str
        migration.name);

  let start_time = Unix.gettimeofday () in

  (* Split SQL into statements while preserving dollar-quoted blocks and string literals *)
  let split_sql_statements sql =
    let len = String.length sql in
    let buf = Buffer.create 1024 in
    let is_ident_char c =
      ('a' <= c && c <= 'z')
      || ('A' <= c && c <= 'Z')
      || ('0' <= c && c <= '9')
      || c = '_'
    in
    let rec aux i in_dollar dollar_tag in_single in_double =
      if i >= len then
        let s = String.trim (Buffer.contents buf) in
        if s = "" then [] else [ s ]
      else
        let c = sql.[i] in
        if in_dollar then
          let tag_len = String.length dollar_tag in
          if
            tag_len > 0
            && i + tag_len <= len
            && String.sub sql i tag_len = dollar_tag
          then (
            Buffer.add_string buf dollar_tag;
            aux (i + tag_len) false "" in_single in_double)
          else (
            Buffer.add_char buf c;
            aux (i + 1) in_dollar dollar_tag in_single in_double)
        else if in_single then
          if c = '\'' then (
            Buffer.add_char buf c;
            aux (i + 1) in_dollar dollar_tag false in_double)
          else (
            Buffer.add_char buf c;
            aux (i + 1) in_dollar dollar_tag in_single in_double)
        else if in_double then
          if c = '"' then (
            Buffer.add_char buf c;
            aux (i + 1) in_dollar dollar_tag in_single false)
          else (
            Buffer.add_char buf c;
            aux (i + 1) in_dollar dollar_tag in_single in_double)
        else if c = ';' then (
          let stmt = String.trim (Buffer.contents buf) in
          Buffer.clear buf;
          if stmt = "" then aux (i + 1) false "" false false
          else stmt :: aux (i + 1) false "" false false)
        else if c = '$' then (
          (* parse an optional dollar-quote tag like $tag$ *)
          let j = ref (i + 1) in
          while !j < len && is_ident_char sql.[!j] do
            incr j
          done;
          if !j < len && sql.[!j] = '$' then (
            let tag = String.sub sql i (!j - i + 1) in
            Buffer.add_string buf tag;
            aux (!j + 1) true tag false false)
          else (
            Buffer.add_char buf c;
            aux (i + 1) in_dollar dollar_tag in_single in_double))
        else if c = '\'' then (
          Buffer.add_char buf c;
          aux (i + 1) in_dollar dollar_tag true in_double)
        else if c = '"' then (
          Buffer.add_char buf c;
          aux (i + 1) in_dollar dollar_tag in_single true)
        else (
          Buffer.add_char buf c;
          aux (i + 1) in_dollar dollar_tag in_single in_double)
    in
    aux 0 false "" false false
  in

  let execute_statements connection statements =
    let module Conn = (val connection : Caqti_lwt.CONNECTION) in
    let open Caqti_request.Infix in
    let rec go = function
      | [] -> Lwt.return (Ok ())
      | stmt :: rest -> (
          let req = (Caqti_type.unit ->. Caqti_type.unit) stmt in
          let* res = Conn.exec req () in
          match res with
          | Error err ->
              let error_msg = Caqti_error.show err in
              Logs.err ~src (fun m ->
                  m "Migration %s failed: %s" migration.id error_msg);
              Lwt.return (Error (`Migration_error error_msg))
          | Ok () -> go rest)
    in
    go statements
  in

  Lwt.catch
    (fun () ->
      run_with_connection (fun connection ->
          let statements = split_sql_statements sql in
          let* exec_result = execute_statements connection statements in
          match exec_result with
          | Error _ as e -> Lwt.return e
          | Ok () ->
              let end_time = Unix.gettimeofday () in
              let execution_time_ms =
                int_of_float ((end_time -. start_time) *. 1000.0)
              in
              Logs.info ~src (fun m ->
                  m "Migration %s executed successfully in %dms" migration.id
                    execution_time_ms);
              Lwt.return (Ok execution_time_ms)))
    (fun exn ->
      let error_msg = Printexc.to_string exn in
      Logs.err ~src (fun m ->
          m "Exception during migration %s: %s" migration.id error_msg);
      Lwt.return (Error (`Migration_error error_msg)))

(* Run a migration up *)
let migrate_up migration : (unit, [> migration_error ]) result Lwt.t =
  let* validation_result = validate_migration_checksum migration in
  match validation_result with
  | Error err -> Lwt.return (Error err)
  | Ok () -> (
      let* is_applied = is_migration_applied migration.id in
      match is_applied with
      | Error err -> Lwt.return (Error err)
      | Ok true ->
          Logs.info ~src (fun m ->
              m "Migration %s already applied, skipping" migration.id);
          Lwt.return (Ok ())
      | Ok false -> (
          let* execution_result = execute_migration migration Up in
          match execution_result with
          | Error err -> Lwt.return (Error err)
          | Ok execution_time -> record_migration migration execution_time))

(* Run a migration down (rollback) *)
let migrate_down migration : (unit, [> migration_error ]) result Lwt.t =
  let* is_applied = is_migration_applied migration.id in
  match is_applied with
  | Error err -> Lwt.return (Error err)
  | Ok false ->
      Logs.info ~src (fun m ->
          m "Migration %s not applied, cannot rollback" migration.id);
      Lwt.return
        (Error (`Rollback_error ("Migration " ^ migration.id ^ " not applied")))
  | Ok true -> (
      let* execution_result = execute_migration migration Down in
      match execution_result with
      | Error err -> Lwt.return (Error err)
      | Ok _execution_time -> remove_migration_record migration.id)

(* Get list of applied migrations *)
let get_applied_migrations () :
    (migration_record list, [> migration_error ]) result Lwt.t =
  let list_query =
    let open Caqti_request.Infix in
    (Caqti_type.unit ->* Caqti_type.(t5 string string string string int))
      "SELECT migration_id, migration_name, checksum, applied_at, \
       execution_time_ms FROM schema_migrations ORDER BY applied_at"
  in

  Lwt.catch
    (fun () ->
      run_with_connection (fun connection ->
          let module Conn = (val connection : Caqti_lwt.CONNECTION) in
          let* result = Conn.collect_list list_query () in
          match result with
          | Ok rows ->
              let migration_records =
                List.map
                  (fun (id, name, checksum, applied_at, execution_time_ms) ->
                    {
                      migration_id = id;
                      migration_name = name;
                      checksum;
                      applied_at;
                      execution_time_ms;
                    })
                  rows
              in
              Lwt.return (Ok migration_records)
          | Error err ->
              Lwt.return (Error (`Migration_error (Caqti_error.show err)))))
    (fun exn ->
      let error_msg = Printexc.to_string exn in
      Lwt.return (Error (`Migration_error error_msg)))

(* Get current database version (latest applied migration) *)
let get_current_version () : (string option, [> migration_error ]) result Lwt.t
    =
  let version_query =
    let open Caqti_request.Infix in
    (Caqti_type.unit ->? Caqti_type.string)
      "SELECT migration_id FROM schema_migrations ORDER BY applied_at DESC \
       LIMIT 1"
  in

  Lwt.catch
    (fun () ->
      run_with_connection (fun connection ->
          let module Conn = (val connection : Caqti_lwt.CONNECTION) in
          let* result = Conn.find_opt version_query () in
          match result with
          | Ok version_opt -> Lwt.return (Ok version_opt)
          | Error err ->
              Lwt.return (Error (`Migration_error (Caqti_error.show err)))))
    (fun exn ->
      let error_msg = Printexc.to_string exn in
      Lwt.return (Error (`Migration_error error_msg)))

(* Migration runner - run multiple migrations *)
let run_migrations migrations direction :
    (unit, [> migration_error ]) result Lwt.t =
  let sorted_migrations =
    match direction with
    | Up -> List.sort (fun a b -> String.compare a.id b.id) migrations
    | Down -> List.sort (fun a b -> String.compare b.id a.id) migrations
  in

  let run_single migration =
    match direction with
    | Up -> migrate_up migration
    | Down -> migrate_down migration
  in

  let rec run_remaining = function
    | [] -> Lwt.return (Ok ())
    | migration :: rest -> (
        let* result = run_single migration in
        match result with
        | Error err -> Lwt.return (Error err)
        | Ok () -> run_remaining rest)
  in

  Logs.info ~src (fun m ->
      m "Running %d migrations (%s)"
        (List.length sorted_migrations)
        (match direction with
        | Up -> "UP"
        | Down -> "DOWN"));
  run_remaining sorted_migrations

(* Initialize migration system *)
let init () : (unit, [> migration_error ]) result Lwt.t =
  Logs.info ~src (fun m -> m "Initializing migration system");
  create_migration_table ()

(* Migration creation helper *)
let create_migration ~id ~name ~up_sql ~down_sql =
  let created_at =
    let time = Unix.time () in
    let tm = Unix.gmtime time in
    Printf.sprintf "%04d-%02d-%02dT%02d:%02d:%02dZ" (tm.tm_year + 1900)
      (tm.tm_mon + 1) tm.tm_mday tm.tm_hour tm.tm_min tm.tm_sec
  in
  let content = up_sql ^ down_sql in
  let checksum = calculate_checksum content in
  { id; name; up_sql; down_sql; checksum; created_at }

(* Error handling utilities *)
let migration_error_to_string = function
  | `Migration_error msg -> "Migration Error: " ^ msg
  | `Validation_error msg -> "Validation Error: " ^ msg
  | `Rollback_error msg -> "Rollback Error: " ^ msg
  | `Checksum_mismatch (expected, actual) ->
      Printf.sprintf "Checksum Mismatch: expected %s, got %s" expected actual

(* Status reporting *)
let get_migration_status migrations :
    (string, [> migration_error ]) result Lwt.t =
  let* applied_migrations = get_applied_migrations () in
  match applied_migrations with
  | Error err -> Lwt.return (Error err)
  | Ok applied -> (
      let* current_version = get_current_version () in
      match current_version with
      | Error err -> Lwt.return (Error err)
      | Ok version_opt ->
          let applied_ids = List.map (fun r -> r.migration_id) applied in
          let pending_migrations =
            List.filter (fun m -> not (List.mem m.id applied_ids)) migrations
          in

          let status =
            Printf.sprintf
              "Database Version: %s\n\
               Applied Migrations: %d\n\
               Pending Migrations: %d"
              (Option.value version_opt ~default:"None")
              (List.length applied)
              (List.length pending_migrations)
          in
          Lwt.return (Ok status))
