type t = {
  id : string option;
  first_name : string;
  last_name : string; (* Changed from second_name *)
  email : string;
  phone : string option;
  vehicle_description : string option;
}
[@@deriving show, yojson]

(* Validation functions *)
let validate_email email =
  let at_index = String.index_opt email '@' in
  match at_index with
  | Some idx ->
      let domain = String.sub email (idx + 1) (String.length email - idx - 1) in
      if String.contains domain '.' then Ok ()
      else Error "Invalid email format: missing '.' in domain"
  | None -> Error "Invalid email format: missing '@'"

let validate_phone phone =
  if String.length phone < 7 then
    Error "Phone number too short (must be at least 7 characters)"
  else if
    not
      (String.for_all
         (fun c ->
           (c >= '0' && c <= '9') || c = ' ' || c = '-' || c = '(' || c = ')')
           (* Fixed: Replaced Char.is_digit with manual check *)
         phone)
  then
    Error
      "Invalid phone format: only digits, spaces, hyphens, and parentheses \
       allowed"
  else Ok ()

let validate (u : t) =
  let errors = [] in
  let errors =
    if String.trim u.first_name = "" then "First name cannot be empty" :: errors
    else errors
  in
  let errors =
    if String.trim u.last_name = "" then (* Updated here too *)
      "Last name cannot be empty" :: errors
    else errors
  in
  let errors =
    match validate_email u.email with
    | Ok () -> errors
    | Error e -> e :: errors
  in
  let errors =
    match u.phone with
    | Some p when String.trim p <> "" -> (
        match validate_phone p with
        | Ok () -> errors
        | Error e -> e :: errors)
    | _ -> errors
  in
  (* vehicle_description is optional, no validation *)
  if errors = [] then Ok () else Error errors
