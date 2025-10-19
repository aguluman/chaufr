(** Server Configuration Module *)
(** Provides utilities for server startup configuration *)

(** Get the network interface to bind to *)
let get_interface () =
  match Sys.getenv_opt "INTERFACE" with
  | Some interface -> interface
  | None -> (
      match Sys.getenv_opt "WEBSITE_SITE_NAME" with
      | Some _ -> "0.0.0.0" (* Azure App Service *)
      | None -> "127.0.0.1" (* Local development *))

(** Get the port to listen on *)
let get_port () =
  match Sys.getenv_opt "PORT" with
  | Some port -> int_of_string port
  | None -> 8080

(** Get server configuration as a tuple (interface, port) *)
let get_server_config () =
  let interface = get_interface () in
  let port = get_port () in
  (interface, port)
