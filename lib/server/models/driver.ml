type t = {
  id : string option;
  user_id : string option;
  first_name : string;
  last_name : string;
  drivers_license_number : string;
  experience_years : int;
  location : string;
  is_available : bool;
  verified : bool;
}
[@@deriving show, yojson]

(* Validation functions *)
let validate_license_number license =
  if String.trim license = "" then Error "License number cannot be empty"
  else if
    not
      (String.for_all
         (fun c ->
           (c >= 'a' && c <= 'z')
           || (c >= 'A' && c <= 'Z')
           || (c >= '0' && c <= '9'))
         license)
  then Error "Invalid license number: only alphanumeric characters allowed"
  else Ok ()

let validate (d : t) =
  let errors = [] in
  let errors =
    if String.trim d.first_name = "" then "First name cannot be empty" :: errors
    else errors
  in
  let errors =
    if String.trim d.last_name = "" then "Last name cannot be empty" :: errors
    else errors
  in
  let errors =
    match validate_license_number d.drivers_license_number with
    | Ok () -> errors
    | Error e -> e :: errors
  in
  let errors =
    if d.experience_years < 0 then
      "Experience years cannot be negative" :: errors
    else errors
  in
  let errors =
    let loc = String.trim d.location in
    if loc = "" then
      "Location cannot be empty for driver registration" :: errors
    else if String.length loc > 200 then
      "Location too long (max 200 chars)" :: errors
    else errors
  in
  let errors =
    if String.length d.drivers_license_number > 50 then
      "License number too long (max 50 chars)" :: errors
    else errors
  in
  if errors = [] then Ok () else Error errors
