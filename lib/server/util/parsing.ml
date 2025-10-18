(** Environment variable parsing utilities *)
(** Provides reusable functions for parsing environment variables with type safety and defaults *)

(** Parse boolean from environment variable with default *)
let parse_bool key default =
  match Sys.getenv_opt key with
  | Some value -> (
      match String.lowercase_ascii value with
      | "true" | "1" | "yes" | "on" -> true
      | "false" | "0" | "no" | "off" -> false
      | _ -> default
    )
  | None -> default

(** Parse integer from environment variable with default *)
let parse_int key default =
  match Sys.getenv_opt key with
  | Some value -> (
      try int_of_string value
      with _ -> default
    )
  | None -> default

(** Parse float from environment variable with default *)
let parse_float key default =
  match Sys.getenv_opt key with
  | Some value -> (
      try float_of_string value
      with _ -> default
    )
  | None -> default

(** Parse string from environment variable with default *)
let parse_string key default =
  match Sys.getenv_opt key with
  | Some value -> value
  | None -> default

(** Parse comma-separated string list from environment variable *)
let parse_string_list key default =
  match Sys.getenv_opt key with
  | Some value ->
      value
      |> String.split_on_char ','
      |> List.map String.trim
      |> List.filter (fun s -> s <> "")
  | None -> default

(** Parse optional integer from environment variable *)
let parse_int_opt key =
  match Sys.getenv_opt key with
  | Some value -> (
      try Some (int_of_string value)
      with _ -> None
    )
  | None -> None

(** Parse optional float from environment variable *)
let parse_float_opt key =
  match Sys.getenv_opt key with
  | Some value -> (
      try Some (float_of_string value)
      with _ -> None
    )
  | None -> None

(** Get environment variable with fallback to another key *)
let get_env_with_fallback primary_key fallback_key default =
  match Sys.getenv_opt primary_key with
  | Some value -> value
  | None -> (
      match Sys.getenv_opt fallback_key with
      | Some value -> value
      | None -> default
    )

(** Get required environment variable with fallback, returns Result *)
let get_env_required key fallback_key =
  match Sys.getenv_opt key with
  | Some value -> Ok value
  | None -> (
      match Sys.getenv_opt fallback_key with
      | Some value -> Ok value
      | None -> Error (`Missing_field (Printf.sprintf "%s or %s is required" key fallback_key))
    )


