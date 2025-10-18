(** Input validation and sanitization utilities *)

type validation_error = string
type 'a validation_result = ('a, validation_error list) result

(** Combine multiple validation results *)
let combine_results results =
  let errors =
    List.fold_left
      (fun acc result ->
        match result with
        | Ok _ -> acc
        | Error errs -> errs @ acc)
      [] results
  in
  if errors = [] then Ok () else Error (List.rev errors)

(** String validation *)
module String = struct
  let non_empty ~field value =
    if String.trim value = "" then Error [ field ^ " cannot be empty" ]
    else Ok value

  let min_length ~field ~min value =
    if String.length value < min then
      Error [ field ^ " must be at least " ^ string_of_int min ^ " characters" ]
    else Ok value

  let max_length ~field ~max value =
    if String.length value > max then
      Error [ field ^ " must be at most " ^ string_of_int max ^ " characters" ]
    else Ok value

  let matches_regex ~field ~pattern value =
    try
      let regex = Str.regexp pattern in
      if Str.string_match regex value 0 then Ok value
      else Error [ field ^ " has invalid format" ]
    with _ -> Error [ field ^ " validation failed" ]

  (** Sanitize string by removing HTML tags and potentially dangerous characters
  *)
  let sanitize value =
    let remove_html s = Str.global_replace (Str.regexp "<[^>]*>") "" s in
    let escape_special s =
      let s = Str.global_replace (Str.regexp_string "<") "&lt;" s in
      let s = Str.global_replace (Str.regexp_string ">") "&gt;" s in
      let s = Str.global_replace (Str.regexp_string "\"") "&quot;" s in
      let s = Str.global_replace (Str.regexp_string "'") "&#x27;" s in
      s
    in
    value |> remove_html |> escape_special |> String.trim
end

(** Email validation *)
module Email = struct
  let validate ~field email =
    let email = Stdlib.String.trim email in
    let at_index = Stdlib.String.index_opt email '@' in
    match at_index with
    | Some idx when idx > 0 && idx < Stdlib.String.length email - 1 ->
        let domain =
          Stdlib.String.sub email (idx + 1) (Stdlib.String.length email - idx - 1)
        in
        if Stdlib.String.contains domain '.' && Stdlib.String.length domain > 3 then Ok email
        else Error [ field ^ " has invalid domain format" ]
    | _ -> Error [ field ^ " has invalid format" ]
end

(** Phone validation *)
module Phone = struct
  let validate ~field phone =
    let phone = Stdlib.String.trim phone in
    if Stdlib.String.length phone < 7 then
      Error [ field ^ " must be at least 7 characters" ]
    else if
      Stdlib.String.for_all
        (fun c ->
          (c >= '0' && c <= '9')
          || c = ' ' || c = '-' || c = '(' || c = ')' || c = '+')
        phone
    then Ok phone
    else Error [ field ^ " contains invalid characters" ]
end

(** UUID validation *)
module Uuid = struct
  let validate ~field uuid_str =
    match Uuidm.of_string uuid_str with
    | Some _ -> Ok uuid_str
    | None -> Error [ field ^ " is not a valid UUID" ]
end

(** Integer validation *)
module Int = struct
  let min ~field ~min value =
    if value < min then
      Error [ field ^ " must be at least " ^ string_of_int min ]
    else Ok value

  let max ~field ~max value =
    if value > max then
      Error [ field ^ " must be at most " ^ string_of_int max ]
    else Ok value

  let range ~field:_ ~min ~max value =
    match (min value, max value) with
    | Ok _, Ok _ -> Ok value
    | Error e1, Error e2 -> Error (e1 @ e2)
    | Error e, _ | _, Error e -> Error e
end

(** SQL injection prevention *)
module Sql = struct
  (** Check for common SQL injection patterns *)
  let is_safe value =
    let dangerous_patterns =
      [
        Str.regexp_case_fold
          "\\(union\\|select\\|insert\\|update\\|delete\\|drop\\|create\\|alter\\|exec\\|execute\\)[ \
           \t\n\
           ]+";
        Str.regexp "--";
        Str.regexp "/\\*";
        Str.regexp "\\*/";
        Str.regexp ";[ \t\n]*\\(union\\|select\\|insert\\|update\\|delete\\)";
      ]
    in
    not
      (List.exists
         (fun pattern -> Str.string_match pattern value 0)
         dangerous_patterns)

  let validate ~field value =
    if is_safe value then Ok value
    else Error [ field ^ " contains potentially dangerous content" ]
end

(** XSS prevention *)
module Xss = struct
  let sanitize value =
    let escape s =
      let s = Str.global_replace (Str.regexp_string "&") "&amp;" s in
      let s = Str.global_replace (Str.regexp_string "<") "&lt;" s in
      let s = Str.global_replace (Str.regexp_string ">") "&gt;" s in
      let s = Str.global_replace (Str.regexp_string "\"") "&quot;" s in
      let s = Str.global_replace (Str.regexp_string "'") "&#x27;" s in
      let s = Str.global_replace (Str.regexp_string "/") "&#x2F;" s in
      s
    in
    escape value
end

(** Request parameter validation helpers *)
module Request = struct
  (** Validate and sanitize a required string parameter *)
  let required_string ~field str_value =
    String.non_empty ~field str_value |> Result.map String.sanitize

  (** Validate and sanitize an optional string parameter *)
  let optional_string ~field = function
    | None -> Ok None
    | Some str_value -> (
        match String.non_empty ~field str_value with
        | Ok v -> Ok (Some (String.sanitize v))
        | Error _ -> Ok None)

  (** Validate required UUID parameter *)
  let required_uuid ~field str_value = Uuid.validate ~field str_value

  (** Validate required email parameter *)
  let required_email ~field email_value =
    Email.validate ~field email_value |> Result.map String.sanitize
end

(** Security utilities *)
module Security = struct
  (** Mask sensitive information in database URLs *)
  let mask_database_url url =
    try
      let protocol_end = Stdlib.String.index url '@' in
      let colon_pos = Stdlib.String.rindex_from url protocol_end ':' in
      let masked_part = Stdlib.String.sub url 0 (colon_pos + 1) ^ "***@" in
      let remaining =
        Stdlib.String.sub url (protocol_end + 1) 
          (Stdlib.String.length url - protocol_end - 1)
      in
      masked_part ^ remaining
    with
    | Not_found -> "postgresql://***:***@***"
    | Invalid_argument _ -> "postgresql://***:***@***"
end
