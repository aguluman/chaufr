type t = {
  id : string option;
  owner_id : string;
  owner_type : string; (* "user" or "driver" *)
  credential_id : string;
  public_key : string;
  sign_count : int32;
  transports : string option;
  display_name : string option;
  last_used : string option;
  created_at : string option;
}
[@@deriving show, yojson]

(* Validation functions *)
let validate_owner_type owner_type =
  match String.lowercase_ascii (String.trim owner_type) with
  | "user" | "driver" -> Ok ()
  | _ -> Error "Owner type must be either 'user' or 'driver'"

let validate_credential_id credential_id =
  if String.trim credential_id = "" then Error "Credential ID cannot be empty"
  else Ok ()

let validate_public_key public_key =
  if String.trim public_key = "" then Error "Public key cannot be empty"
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
    match validate_credential_id p.credential_id with
    | Ok () -> errors
    | Error e -> e :: errors
  in
  let errors =
    match validate_public_key p.public_key with
    | Ok () -> errors
    | Error e -> e :: errors
  in
  if errors = [] then Ok () else Error errors
