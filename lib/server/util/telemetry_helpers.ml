(** OpenTelemetry helper utilities for attribute conversion and formatting *)

(** Convert string key-value pairs to OpenTelemetry attribute format *)
let string_attrs_to_otel (attributes : (string * string) list) : (string * [> `String of string]) list =
  List.map (fun (k, v) -> (k, `String v)) attributes

(** Convert mixed attributes to OpenTelemetry format *)
let attrs_to_otel (attributes : (string * [< `String of string | `Int of int | `Float of float | `Bool of bool]) list) =
  List.map (fun (k, v) -> match v with
    | `String s -> (k, `String s)
    | `Int i -> (k, `Int i)
    | `Float f -> (k, `Float f)
    | `Bool b -> (k, `Bool b)
  ) attributes

(** Create string attribute *)
let string_attr key value = (key, `String value)

(** Create int attribute *)
let int_attr key value = (key, `Int value)

(** Create float attribute *)
let float_attr key value = (key, `Float value)

(** Create bool attribute *)
let bool_attr key value = (key, `Bool value)

(** Add optional attribute to list *)
let add_opt_attr key value_opt attrs =
  match value_opt with
  | Some v -> (key, `String v) :: attrs
  | None -> attrs

(** Create HTTP method attribute *)
let http_method method_str = string_attr "http.method" method_str

(** Create HTTP target attribute *)
let http_target path = string_attr "http.target" path

(** Create HTTP status code attribute *)
let http_status_code code = int_attr "http.status_code" code

(** Create database statement attribute *)
let db_statement query = string_attr "db.statement" query

(** Create database system attribute *)
let db_system system = string_attr "db.system" system

(** Create error attribute *)
let error_attr message = string_attr "error.message" message

(** Create duration attribute in milliseconds *)
let duration_ms duration = float_attr "duration.ms" duration

(** Create duration attribute in seconds *)
let duration_sec duration = float_attr "duration.sec" duration

(** Standard HTTP attributes for a request *)
let http_request_attrs ~method_str ~path ~status_code =
  [
    http_method method_str;
    http_target path;
    http_status_code status_code;
  ]

(** Standard database attributes *)
let db_query_attrs ~system ~query =
  [
    db_system system;
    db_statement query;
  ]

(** Merge attribute lists *)
let merge_attrs attrs1 attrs2 = attrs1 @ attrs2

(** Filter out empty string attributes *)
let filter_empty_attrs attrs =
  List.filter (fun (_, v) -> match v with
    | `String s -> s <> ""
    | _ -> true
  ) attrs

(** Convert attributes to log context format *)
let attrs_to_log_context attrs =
  List.filter_map (fun (k, v) -> match v with
    | `String s -> Some (k, s)
    | `Int i -> Some (k, string_of_int i)
    | `Float f -> Some (k, Printf.sprintf "%.3f" f)
    | `Bool b -> Some (k, string_of_bool b)
    | _ -> None
  ) attrs

(** Format attributes as string for logging *)
let format_attrs_string attrs =
  attrs
  |> List.map (fun (k, v) -> match v with
      | `String s -> Printf.sprintf "%s=%s" k s
      | `Int i -> Printf.sprintf "%s=%d" k i
      | `Float f -> Printf.sprintf "%s=%.3f" k f
      | `Bool b -> Printf.sprintf "%s=%b" k b
      | _ -> "")
  |> String.concat " "

(** Path normalization utilities *)
module Path = struct
  (** Normalize path to prevent cardinality explosion in metrics *)
  let normalize path =
    let segments = String.split_on_char '/' path in
    let normalized_segments = List.map (fun seg ->
      match seg with
      | "" -> ""
      | s when String.length s > 0 && 
               String.for_all (fun c -> c >= '0' && c <= '9') s -> ":id"
      | s when String.length s = 36 && 
               String.contains s '-' -> ":uuid"  (* UUID detection *)
      | s -> s
    ) segments in
    String.concat "/" normalized_segments
end

(** Atomic counter utilities for thread-safe metrics *)
module AtomicCounter = struct
  type t = int Atomic.t
  
  (** Create a new atomic counter *)
  let create initial = Atomic.make initial
  
  (** Increment and get the new value *)
  let incr counter =
    Atomic.fetch_and_add counter 1 + 1
  
  (** Decrement and get the new value *)
  let decr counter =
    Atomic.fetch_and_add counter (-1) - 1
  
  (** Add a value and get the new total *)
  let add counter value =
    Atomic.fetch_and_add counter value + value
  
  (** Get the current value *)
  let get counter =
    Atomic.get counter
  
  (** Set the value *)
  let set counter value =
    Atomic.set counter value
  
  (** Reset to zero *)
  let reset counter =
    Atomic.set counter 0
end
