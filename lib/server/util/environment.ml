(** Environment utilities for application configuration *)

(** Application environment types *)
type t =
  | Development
  | Staging
  | Production
  | Test

(** Convert environment to string *)
let to_string = function
  | Development -> "development"
  | Staging -> "staging"
  | Production -> "production"
  | Test -> "test"

(** Parse environment from string *)
let of_string = function
  | "development" | "dev" -> Ok Development
  | "staging" | "stage" -> Ok Staging
  | "production" | "prod" -> Ok Production
  | "test" | "testing" -> Ok Test
  | env -> Error (`Environment_error (Printf.sprintf "Unknown environment: %s" env))

(** Get current environment from environment variables *)
let get () =
  match Sys.getenv_opt "ENVIRONMENT" with
  | Some env -> of_string (String.lowercase_ascii env)
  | None -> (
      match Sys.getenv_opt "NODE_ENV" with
      | Some env -> of_string (String.lowercase_ascii env)
      | None -> Ok Development
    )


