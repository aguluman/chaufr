(** Configuration validation and loading helper utilities *)

(** Monadic bind for Result type - simplifies error handling in config loading *)
let ( let* ) = Result.bind

(** Monadic map for Result type *)
let ( let+ ) x f = Result.map f x

(** Get environment variable with fallback *)
let get_env_with_default ~key ~default =
  match Sys.getenv_opt key with
  | Some value -> value
  | None -> default

(** Get environment variable as boolean *)
let get_env_bool ~key ~default =
  match Sys.getenv_opt key with
  | Some "true" | Some "1" | Some "yes" -> true
  | Some "false" | Some "0" | Some "no" -> false
  | _ -> default

(** Get environment variable as float *)
let get_env_float ~key ~default =
  match Sys.getenv_opt key with
  | Some value -> (
      try float_of_string value
      with _ -> default
    )
  | None -> default

(** Get environment variable as int *)
let get_env_int ~key ~default =
  match Sys.getenv_opt key with
  | Some value -> (
      try int_of_string value
      with _ -> default
    )
  | None -> default

(** Parse a comma-separated list from environment variable *)
let get_env_list ~key ~default =
  match Sys.getenv_opt key with
  | Some value -> 
      String.split_on_char ',' value 
      |> List.map String.trim
      |> List.filter (fun s -> s <> "")
  | None -> default

(** Validate URL format *)
let validate_url url =
  if url = "" then Ok url  (* Empty URLs are allowed for optional endpoints *)
  else if String.starts_with ~prefix:"http://" url || String.starts_with ~prefix:"https://" url then
    Ok url
  else
    Error (`Invalid_endpoint (Printf.sprintf "URL must start with http:// or https://: %s" url))

(** Validate port number *)
let validate_port port =
  if port > 0 && port <= 65535 then
    Ok port
  else
    Error (`Invalid_port (Printf.sprintf "Port must be between 1 and 65535: %d" port))

(** Validate percentage (0.0 to 100.0) *)
let validate_percentage value =
  if value >= 0.0 && value <= 100.0 then
    Ok value
  else
    Error (`Invalid_percentage (Printf.sprintf "Percentage must be between 0.0 and 100.0: %.2f" value))

(** Validate ratio (0.0 to 1.0) *)
let validate_ratio value =
  if value >= 0.0 && value <= 1.0 then
    Ok value
  else
    Error (`Invalid_ratio (Printf.sprintf "Ratio must be between 0.0 and 1.0: %.2f" value))

(** Validate positive integer *)
let validate_positive_int value =
  if value > 0 then
    Ok value
  else
    Error (`Invalid_value (Printf.sprintf "Value must be positive: %d" value))

(** Validate non-negative float *)
let validate_non_negative_float value =
  if value >= 0.0 then
    Ok value
  else
    Error (`Invalid_value (Printf.sprintf "Value must be non-negative: %.2f" value))

(** Convert config error to string *)
let error_to_string = function
  | `Invalid_endpoint msg -> Printf.sprintf "Invalid endpoint: %s" msg
  | `Invalid_port msg -> Printf.sprintf "Invalid port: %s" msg
  | `Invalid_percentage msg -> Printf.sprintf "Invalid percentage: %s" msg
  | `Invalid_ratio msg -> Printf.sprintf "Invalid ratio: %s" msg
  | `Invalid_value msg -> Printf.sprintf "Invalid value: %s" msg
  | `Invalid_sampling_rate msg -> Printf.sprintf "Invalid sampling rate: %s" msg
  | `Invalid_interval msg -> Printf.sprintf "Invalid interval: %s" msg
  | `Missing_field msg -> Printf.sprintf "Missing field: %s" msg
  | `Invalid_connection_string msg -> Printf.sprintf "Invalid connection string: %s" msg
  | `Environment_error msg -> Printf.sprintf "Environment error: %s" msg
  | `Invalid_log_level msg -> Printf.sprintf "Invalid log level: %s" msg

(** Load configuration and fail with descriptive error on failure *)
let load_exn ~loader ~error_prefix =
  match loader () with
  | Ok config -> config
  | Error err ->
      let msg = error_to_string err in
      failwith (Printf.sprintf "%s: %s" error_prefix msg)
