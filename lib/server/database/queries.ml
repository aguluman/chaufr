(* Basic database query helpers and prepared statements *)

let db_conn_file = "lib/server/database/connection.ml"

(* Basic domain row types (lightweight) *)
type user_row = {
  id : Uuidm.t;
  name : string;
  email : string;
  phone : string option;
  created_at : string;
}

type driver_row = {
  id : Uuidm.t;
  name : string;
  license_number : string;
  experience_years : int option;
  location : string option;
  is_available : bool;
  created_at : string;
}

type ride_row = {
  id : Uuidm.t;
  user_id : Uuidm.t;
  driver_id : Uuidm.t option;
  pickup_location : string;
  dropoff_location : string;
  requested_time : string;
  status : string;
  reason : string option;
  created_at : string;
}

let uuid =
  let encode uuid = Ok (Uuidm.to_string uuid) in
  let decode str =
    match Uuidm.of_string str with
    | Some uuid -> Ok uuid
    | None -> Error "Invalid UUID format"
  in
  Caqti_type.custom ~encode ~decode Caqti_type.string

let ( let* ) = Lwt.bind

type query_error = [ `Query_error of string ]

let string_of_query_error (`Query_error msg) = msg
let log_query fmt = Printf.ksprintf (fun s -> print_endline s) fmt

(* Prepared statements (templates) *)
let () = log_query "loading prepared statement templates"

let () =
  (* no-op: placeholder to keep a single place for debug prints if needed *)
  ()

(* Enhanced logging functions *)
let log_info fmt =
  Printf.ksprintf (fun s -> Printf.printf "[DB][INFO] %s\n%!" s) fmt

let log_error fmt =
  Printf.ksprintf (fun s -> Printf.printf "[DB][ERROR] %s\n%!" s) fmt

let log_query_with_params query params =
  let params_str =
    String.concat ", " (List.map (fun p -> "'" ^ p ^ "'") params)
  in
  log_info "QUERY: %s | PARAMS: [%s]" query params_str

let log_query_error query error_msg =
  log_error "QUERY FAILED: %s | ERROR: %s" query error_msg

(* Standardized query runner that returns Result instead of raising *)
let run_query_safe ~query_name (db_operation : unit -> 'a Lwt.t) :
    ('a, query_error) result Lwt.t =
  Lwt.catch
    (fun () ->
      log_info "Executing query: %s" query_name;
      let* result = db_operation () in
      log_info "Query successful: %s" query_name;
      Lwt.return (Ok result))
    (fun exn ->
      let error_msg = Printexc.to_string exn in
      log_query_error query_name error_msg;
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

(* Updated runners that return Result types *)
let run_find_one_safe ~query_name query param =
  run_query_safe ~query_name (fun () -> run_find_one query param)

let run_exec_safe ~query_name query param =
  run_query_safe ~query_name (fun () -> run_exec query param)

let run_collect_list_safe ~query_name query param =
  run_query_safe ~query_name (fun () -> run_collect_list query param)

(* ------------------------
   Model mapping utilities
   ------------------------ *)
(* make local aliases to use constructors/types cleanly *)
module User = Models.User
module Driver = Models.Driver
module Ride = Models.Ride

let split_name name =
  match
    String.split_on_char ' ' (String.trim name)
    |> List.filter (fun s -> s <> "")
  with
  | [] -> ("", "")
  | [ x ] -> (x, "")
  | x :: xs -> (x, String.concat " " xs)

let status_of_string s =
  match String.lowercase_ascii s with
  | "not_started" -> Ride.Not_Started
  | "requested" -> Ride.Requested
  | "accepted" -> Ride.Accepted
  | "cancelled" -> Ride.Cancelled
  | "in_progress" -> Ride.In_Progress
  | "completed" -> Ride.Completed
  | _ -> Ride.Requested

let user_row_to_model { id; name; email; phone; _ } : User.t =
  let first, second = split_name name in
  {
    id = Some (Uuidm.to_string id);
    first_name = first;
    second_name = second;
    email;
    phone;
    vehicle_description = None;
  }

let driver_row_to_model
    { id; name; license_number; experience_years; location; is_available; _ } :
    Driver.t =
  let first, last = split_name name in
  {
    id = Some (Uuidm.to_string id);
    first_name = first;
    last_name = last;
    drivers_license_number = license_number;
    experience_years;
    location;
    is_available;
    verified = false;
  }

let ride_row_to_model (r : ride_row) : Ride.t =
  {
    id = Some (Uuidm.to_string r.id);
    user_id = Uuidm.to_string r.user_id;
    driver_id = Option.map Uuidm.to_string r.driver_id;
    pickup_location = r.pickup_location;
    dropoff_location = r.dropoff_location;
    requested_time = r.requested_time;
    status = status_of_string r.status;
    reason = r.reason;
    vehicle_notes = None;
  }
