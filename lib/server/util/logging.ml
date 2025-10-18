(** Structured logging utilities with support for different log levels *)

type log_level =
  | Debug
  | Info
  | Warn
  | Error
  | Fatal

type log_context = (string * string) list

let string_of_level = function
  | Debug -> "DEBUG"
  | Info -> "INFO"
  | Warn -> "WARN"
  | Error -> "ERROR"
  | Fatal -> "FATAL"

let level_of_string = function
  | "DEBUG" -> Some Debug
  | "INFO" -> Some Info
  | "WARN" -> Some Warn
  | "ERROR" -> Some Error
  | "FATAL" -> Some Fatal
  | _ -> None

(** Get configured log level from environment *)
let configured_level =
  match Sys.getenv_opt "LOG_LEVEL" with
  | Some level -> (
      match level_of_string (String.uppercase_ascii level) with
      | Some l -> l
      | None -> Info)
  | None -> Info

let should_log level = level >= configured_level

(** Format timestamp in ISO 8601 format *)
let timestamp () =
  let time = Unix.time () in
  let tm = Unix.gmtime time in
  Printf.sprintf "%04d-%02d-%02dT%02d:%02d:%02dZ" (tm.tm_year + 1900)
    (tm.tm_mon + 1) tm.tm_mday tm.tm_hour tm.tm_min tm.tm_sec

(** Format context as key=value pairs *)
let format_context ctx =
  if ctx = [] then ""
  else
    " "
    ^ String.concat " "
        (List.map (fun (k, v) -> Printf.sprintf "%s=%s" k v) ctx)

(** Core logging function *)
let log level ?context message =
  if should_log level then
    let ctx_str =
      match context with
      | Some ctx -> format_context ctx
      | None -> ""
    in
    Printf.printf "[%s] %s: %s%s\n%!" (timestamp ()) (string_of_level level)
      message ctx_str

(** Convenience functions for different log levels *)
let debug ?context fmt = Printf.ksprintf (log Debug ?context) fmt

let info ?context fmt = Printf.ksprintf (log Info ?context) fmt
let warn ?context fmt = Printf.ksprintf (log Warn ?context) fmt
let error ?context fmt = Printf.ksprintf (log Error ?context) fmt
let fatal ?context fmt = Printf.ksprintf (log Fatal ?context) fmt

(** Domain-specific logging *)
module Database = struct
  let query ?params query_name =
    let context =
      match params with
      | Some p -> [ ("query", query_name); ("params", p) ]
      | None -> [ ("query", query_name) ]
    in
    debug ~context "Executing database query"

  let query_success ?duration query_name =
    let context =
      match duration with
      | Some ms ->
          [ ("query", query_name); ("duration_ms", string_of_float ms) ]
      | None -> [ ("query", query_name) ]
    in
    debug ~context "Database query completed"

  let query_error query_name err_msg =
    error ~context:[ ("query", query_name) ] "Database query failed: %s" err_msg

  let connection_acquired () = debug "Database connection acquired from pool"
  let connection_released () = debug "Database connection released to pool"

  let migration_start migration_id =
    info ~context:[ ("migration_id", migration_id) ] "Starting migration"

  let migration_complete ?duration migration_id =
    let context =
      match duration with
      | Some ms ->
          [ ("migration_id", migration_id); ("duration_ms", string_of_int ms) ]
      | None -> [ ("migration_id", migration_id) ]
    in
    info ~context "Migration completed successfully"

  let migration_error migration_id err_msg =
    error
      ~context:[ ("migration_id", migration_id) ]
      "Migration failed: %s" err_msg
end

module Auth = struct
  let registration_attempt email =
    info ~context:[ ("email", email) ] "User registration attempt"

  let registration_success user_id =
    info ~context:[ ("user_id", user_id) ] "User registered successfully"

  let registration_failure email reason =
    warn ~context:[ ("email", email) ] "Registration failed: %s" reason

  let login_attempt email =
    info ~context:[ ("email", email) ] "User login attempt"

  let login_success user_id =
    info ~context:[ ("user_id", user_id) ] "User logged in successfully"

  let login_failure email reason =
    warn ~context:[ ("email", email) ] "Login failed: %s" reason

  let logout user_id = info ~context:[ ("user_id", user_id) ] "User logged out"

  let password_reset_request email =
    info ~context:[ ("email", email) ] "Password reset requested"

  let webauthn_registration_start user_id =
    info ~context:[ ("user_id", user_id) ] "WebAuthn registration started"

  let webauthn_registration_complete user_id =
    info ~context:[ ("user_id", user_id) ] "WebAuthn registration completed"

  let webauthn_auth_start email =
    info ~context:[ ("email", email) ] "WebAuthn authentication started"

  let webauthn_auth_complete user_id =
    info ~context:[ ("user_id", user_id) ] "WebAuthn authentication completed"
end

module Request = struct
  let start method_ path =
    info ~context:[ ("method", method_); ("path", path) ] "Request started"

  let complete ?duration method_ path status =
    let context =
      match duration with
      | Some ms ->
          [
            ("method", method_);
            ("path", path);
            ("status", string_of_int status);
            ("duration_ms", string_of_float ms);
          ]
      | None ->
          [
            ("method", method_); ("path", path); ("status", string_of_int status);
          ]
    in
    info ~context "Request completed"

  let error method_ path err_msg =
    error
      ~context:[ ("method", method_); ("path", path) ]
      "Request failed: %s" err_msg

  let validation_error method_ path field =
    warn
      ~context:[ ("method", method_); ("path", path); ("field", field) ]
      "Validation error"

  let rate_limit_exceeded ip =
    warn ~context:[ ("ip", ip) ] "Rate limit exceeded"

  let csrf_token_mismatch () = warn "CSRF token mismatch"
end

module Business = struct
  let ride_requested user_id =
    info ~context:[ ("user_id", user_id) ] "Ride requested"

  let ride_accepted ride_id driver_id =
    info
      ~context:[ ("ride_id", ride_id); ("driver_id", driver_id) ]
      "Ride accepted by driver"

  let ride_cancelled ride_id reason =
    info ~context:[ ("ride_id", ride_id) ] "Ride cancelled: %s" reason

  let ride_completed ride_id =
    info ~context:[ ("ride_id", ride_id) ] "Ride completed"

  let driver_registered driver_id =
    info ~context:[ ("driver_id", driver_id) ] "Driver registered"

  let driver_verified driver_id =
    info ~context:[ ("driver_id", driver_id) ] "Driver verified"
end

(** Performance monitoring *)
module Performance = struct
  let slow_query query_name duration_ms =
    warn
      ~context:
        [ ("query", query_name); ("duration_ms", string_of_float duration_ms) ]
      "Slow query detected"

  let high_memory_usage bytes =
    warn
      ~context:[ ("bytes", string_of_int bytes) ]
      "High memory usage detected"

  let connection_pool_exhausted () = error "Database connection pool exhausted"
end

(** Security audit logging *)
module Security = struct
  let suspicious_activity user_id activity =
    warn ~context:[ ("user_id", user_id) ] "Suspicious activity: %s" activity

  let sql_injection_attempt ip value =
    error ~context:[ ("ip", ip) ] "SQL injection attempt detected: %s" value

  let xss_attempt ip value =
    error ~context:[ ("ip", ip) ] "XSS attempt detected: %s" value

  let unauthorized_access user_id resource =
    warn
      ~context:[ ("user_id", user_id); ("resource", resource) ]
      "Unauthorized access attempt"
end
