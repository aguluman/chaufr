(** System information utilities for resource attributes and telemetry *)

(** Get the hostname of the current system *)
let get_hostname () =
  try
    Unix.gethostname ()
  with _ -> "unknown"

(** Generate a unique instance ID based on hostname and process ID *)
let generate_instance_id () =
  try
    let hostname = get_hostname () in
    let pid = Unix.getpid () in
    Printf.sprintf "%s-%d" hostname pid
  with _ -> "unknown-0"
