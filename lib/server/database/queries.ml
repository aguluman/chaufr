let uuid =
  let encode uuid = Ok (Uuidm.to_string uuid) in
  let decode str =
    match Uuidm.of_string str with
    | Some uuid -> Ok uuid
    | None -> Error "Invalid UUID format"
  in
  Caqti_type.custom ~encode ~decode Caqti_type.string

let db_conn_file = "lib/server/database/connection.ml"
let ( let* ) = Lwt.bind

type query_error = [ `Query_error of string ]

let string_of_query_error (`Query_error msg) = msg

(* Logging with telemetry *)
let src = Logs.Src.create "database.queries"

(* Standardized query runner that returns Result instead of raising *)
let run_query_safe ~query_name (db_operation : unit -> 'a Lwt.t) :
    ('a, query_error) result Lwt.t =
  Lwt.catch
    (fun () ->
      Logs.debug ~src (fun m -> m "Executing query: %s" query_name);
      let* result = db_operation () in
      Logs.debug ~src (fun m -> m "Query successful: %s" query_name);
      Lwt.return (Ok result))
    (fun exn ->
      let error_msg = Printexc.to_string exn in
      Logs.err ~src (fun m -> m "Query failed: %s - %s" query_name error_msg);
      Lwt.return (Error (`Query_error error_msg)))

(* Helper runners that use Connection helpers (connection.ml) *)
let run_find_one query param =
  Connection.or_fail_lwt
    (Connection.with_connection (fun connection ->
         let module Conn = (val connection : Caqti_lwt.CONNECTION) in
         let* res = Conn.find query param in
         match res with
         | Ok v -> Lwt.return v
         | Error err -> Lwt.fail (Caqti_error.Exn err)))

let run_exec query param =
  Connection.or_fail_lwt
    (Connection.with_connection (fun connection ->
         let module Conn = (val connection : Caqti_lwt.CONNECTION) in
         let* res = Conn.exec query param in
         match res with
         | Ok () -> Lwt.return ()
         | Error err -> Lwt.fail (Caqti_error.Exn err)))

let run_collect_list query param =
  Connection.or_fail_lwt
    (Connection.with_connection (fun connection ->
         let module Conn = (val connection : Caqti_lwt.CONNECTION) in
         let* res = Conn.collect_list query param in
         match res with
         | Ok lst -> Lwt.return lst
         | Error err -> Lwt.fail (Caqti_error.Exn err)))

let run_find_opt query param =
  Connection.or_fail_lwt
    (Connection.with_connection (fun connection ->
         let module Conn = (val connection : Caqti_lwt.CONNECTION) in
         let* res = Conn.find_opt query param in
         match res with
         | Ok v -> Lwt.return v
         | Error err -> Lwt.fail (Caqti_error.Exn err)))

(* Updated runners that return Result types *)
let run_find_one_safe ~query_name query param =
  run_query_safe ~query_name (fun () -> run_find_one query param)

let run_find_opt_safe ~query_name query param =
  run_query_safe ~query_name (fun () -> run_find_opt query param)

let run_exec_safe ~query_name query param =
  run_query_safe ~query_name (fun () -> run_exec query param)

let run_collect_list_safe ~query_name query param =
  run_query_safe ~query_name (fun () -> run_collect_list query param)
