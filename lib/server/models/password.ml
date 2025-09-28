type t = {
  id : string option;
  owner_id : string;
  owner_type : string; (* "user" or "driver" *)
  password_hash : string;
  salt : string option;
  last_used : string option;
}
[@@deriving show, yojson]

(* Validation functions *)
let validate_owner_type owner_type =
  match String.lowercase_ascii (String.trim owner_type) with
  | "user" | "driver" -> Ok ()
  | _ -> Error "Owner type must be either 'user' or 'driver'"

let validate_password_hash hash =
  if String.trim hash = "" then Error "Password hash cannot be empty"
  else if String.length hash < 32 then
    Error "Password hash too short (must be at least 32 characters)"
  else Ok ()

let validate (p : t) =
  let errors = [] in
  let errors =
    if Uuidm.of_string p.owner_id = None then
      "Invalid owner_id: must be a valid UUID" :: errors
    else errors
  in
  let errors =
    match validate_owner_type p.owner_type with
    | Ok () -> errors
    | Error e -> e :: errors
  in
  let errors =
    match validate_password_hash p.password_hash with
    | Ok () -> errors
    | Error e -> e :: errors
  in
  let errors =
    match p.salt with
    | Some s when String.trim s = "" ->
        "Salt cannot be empty if provided" :: errors
    | _ -> errors
  in
  (* last_used is optional timestamp, no validation needed *)
  if errors = [] then Ok () else Error errors
