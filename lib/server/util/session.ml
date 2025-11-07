(** Session Management Utilities for Chaufr

    This module provides secure session management integrated with WebAuthn and
    traditional password authentication. It handles:
    - Session creation and validation
    - Session timeout and renewal
    - Session invalidation
    - Concurrent session management
    - Integration with Dream's session middleware *)

open Lwt.Syntax

(** Session field keys *)
let user_id_field = Constants.session_user_id

let challenge_field = Constants.challenge_field
let user_id_webauthn_field = Constants.user_id_field
let session_created_at = "session.created_at"
let session_last_activity = "session.last_activity"
let session_device_id = "session.device_id"
let session_ip_address = "session.ip_address"

(** Session timeout configuration (in seconds) *)
let session_max_age = 86400 (* 24 hours *)

let session_idle_timeout = 3600 (* 1 hour of inactivity *)

(** Session validation result *)
type validation_result =
  | Valid
  | Expired
  | IdleTimeout
  | Invalid of string

(** Session info type *)
type session_info = {
  user_id : string;
  created_at : float;
  last_activity : float;
  device_id : string option;
  ip_address : string option;
}

(** Get current timestamp in seconds *)
let current_timestamp () = Unix.time ()

(** Extract IP address from request *)
let get_client_ip request =
  match Dream.header request "X-Forwarded-For" with
  | Some forwarded -> (
      (* Take the first IP in the X-Forwarded-For chain *)
      match String.split_on_char ',' forwarded with
      | first :: _ -> Some (String.trim first)
      | [] -> None)
  | None -> (
      (* Fallback to X-Real-IP or client address *)
      match Dream.header request "X-Real-IP" with
      | Some ip -> Some ip
      | None -> Some (Dream.client request))

(** Create a device fingerprint from request headers *)
let generate_device_id request =
  let user_agent =
    Dream.header request "User-Agent" |> Option.value ~default:""
  in
  let accept_language =
    Dream.header request "Accept-Language" |> Option.value ~default:""
  in
  let accept_encoding =
    Dream.header request "Accept-Encoding" |> Option.value ~default:""
  in
  let fingerprint =
    Printf.sprintf "%s|%s|%s" user_agent accept_language accept_encoding
  in
  (* Simple hash for device fingerprint *)
  Digest.string fingerprint |> Digest.to_hex

(** Create a new session for a user *)
let create_session request user_id =
  let* () = Dream.invalidate_session request in
  let now = current_timestamp () in
  let device_id = generate_device_id request in
  let ip_address = get_client_ip request in

  let* () = Dream.set_session_field request user_id_field user_id in
  let* () =
    Dream.set_session_field request session_created_at (string_of_float now)
  in
  let* () =
    Dream.set_session_field request session_last_activity (string_of_float now)
  in
  let* () = Dream.set_session_field request session_device_id device_id in
  let* () =
    match ip_address with
    | Some ip -> Dream.set_session_field request session_ip_address ip
    | None -> Lwt.return_unit
  in

  Printf.printf
    "[Session] Created new session for user %s (device: %s, ip: %s)\n" user_id
    device_id
    (Option.value ~default:"unknown" ip_address);

  Lwt.return_ok
    {
      user_id;
      created_at = now;
      last_activity = now;
      device_id = Some device_id;
      ip_address;
    }

(** Get session info from request *)
let get_session_info request =
  let user_id = Dream.session_field request user_id_field in
  let created_at = Dream.session_field request session_created_at in
  let last_activity = Dream.session_field request session_last_activity in
  let device_id = Dream.session_field request session_device_id in
  let ip_address = Dream.session_field request session_ip_address in

  match (user_id, created_at, last_activity) with
  | Some uid, Some created, Some activity ->
      Some
        {
          user_id = uid;
          created_at = float_of_string_opt created |> Option.value ~default:0.0;
          last_activity =
            float_of_string_opt activity |> Option.value ~default:0.0;
          device_id;
          ip_address;
        }
  | _ -> None

(** Validate session timing *)
let validate_session_timing info =
  let now = current_timestamp () in
  let session_age = now -. info.created_at in
  let idle_time = now -. info.last_activity in

  if session_age > float_of_int session_max_age then begin
    Printf.printf "[Session] Session expired for user %s (age: %.0f seconds)\n"
      info.user_id session_age;
    Expired
  end
  else if idle_time > float_of_int session_idle_timeout then begin
    Printf.printf
      "[Session] Session idle timeout for user %s (idle: %.0f seconds)\n"
      info.user_id idle_time;
    IdleTimeout
  end
  else Valid

(** Validate session - Dream handles automatic renewal *)
let validate_session request =
  match get_session_info request with
  | None -> Lwt.return (Invalid "No active session")
  | Some info -> (
      match validate_session_timing info with
      | Valid ->
          (* Update last activity timestamp *)
          let now = current_timestamp () in
          let* () =
            Dream.set_session_field request session_last_activity
              (string_of_float now)
          in
          Lwt.return Valid
      | result ->
          (* Session is expired or idle - invalidate it *)
          let* () = Dream.invalidate_session request in
          Lwt.return result)

(** Validate session with device fingerprint check *)
let validate_session_with_device_check request =
  match get_session_info request with
  | None -> Lwt.return (Invalid "No active session")
  | Some info ->
      let current_device = generate_device_id request in
      let device_matches =
        match info.device_id with
        | Some stored_device -> stored_device = current_device
        | None -> true (* No device check if not stored *)
      in

      if not device_matches then begin
        Printf.printf
          "[Session] Device mismatch for user %s (expected: %s, got: %s)\n"
          info.user_id
          (Option.value ~default:"none" info.device_id)
          current_device;
        let* () = Dream.invalidate_session request in
        Lwt.return (Invalid "Device fingerprint mismatch")
      end
      else validate_session request

(** Invalidate current session *)
let invalidate_session request =
  match get_session_info request with
  | Some info ->
      Printf.printf "[Session] Invalidating session for user %s\n" info.user_id;
      Dream.invalidate_session request
  | None -> Dream.invalidate_session request

(** Get user ID from session *)
let get_user_id request = Dream.session_field request user_id_field

(** Get user ID or fail *)
let get_user_id_exn request =
  match get_user_id request with
  | Some uid -> uid
  | None -> raise Not_found

(** Check if user is authenticated *)
let is_authenticated request =
  match get_session_info request with
  | None -> false
  | Some _info -> true

(** Update session activity timestamp *)
let touch_session request =
  match get_session_info request with
  | Some _info ->
      let now = current_timestamp () in
      Dream.set_session_field request session_last_activity
        (string_of_float now)
  | None -> Lwt.return_unit

(** WebAuthn challenge management *)

(** Set WebAuthn challenge in session *)
let set_webauthn_challenge request challenge =
  Dream.set_session_field request challenge_field challenge

(** Get WebAuthn challenge from session *)
let get_webauthn_challenge request = Dream.session_field request challenge_field

(** Clear WebAuthn challenge from session *)
let clear_webauthn_challenge request =
  Dream.set_session_field request challenge_field ""

(** Set WebAuthn user ID during registration *)
let set_webauthn_user_id request user_id =
  Dream.set_session_field request user_id_webauthn_field user_id

(** Get WebAuthn user ID from session *)
let get_webauthn_user_id request =
  Dream.session_field request user_id_webauthn_field

(** Clear WebAuthn user ID from session *)
let clear_webauthn_user_id request =
  Dream.set_session_field request user_id_webauthn_field ""

(** Session middleware for automatic validation and renewal *)
let session_middleware inner_handler request =
  (* Skip validation for public routes *)
  let path = Dream.target request in
  let public_paths =
    [
      "/";
      "/health";
      "/health/detailed";
      "/diagnostic";
      "/status";
      "/auth/signup";
      "/auth/login";
      "/auth/register";
    ]
  in

  if List.mem path public_paths then inner_handler request
  else begin
    match%lwt validate_session request with
    | Valid -> inner_handler request
    | Expired ->
        Dream.respond ~status:`Unauthorized
          ~headers:[ ("Content-Type", "application/json") ]
          {|{"error":"Session expired","code":"SESSION_EXPIRED"}|}
    | IdleTimeout ->
        Dream.respond ~status:`Unauthorized
          ~headers:[ ("Content-Type", "application/json") ]
          {|{"error":"Session idle timeout","code":"SESSION_IDLE_TIMEOUT"}|}
    | Invalid reason ->
        Dream.respond ~status:`Unauthorized
          ~headers:[ ("Content-Type", "application/json") ]
          (Printf.sprintf
             {|{"error":"Invalid session","code":"SESSION_INVALID","reason":"%s"}|}
             reason)
  end

(** Get session duration (age) in seconds *)
let get_session_age request =
  match get_session_info request with
  | Some info -> Some (current_timestamp () -. info.created_at)
  | None -> None

(** Get session idle time in seconds *)
let get_session_idle_time request =
  match get_session_info request with
  | Some info -> Some (current_timestamp () -. info.last_activity)
  | None -> None

(** Session statistics type *)
type session_stats = {
  user_id : string;
  age_seconds : float;
  idle_seconds : float;
  remaining_seconds : float;
  device_id : string option;
  ip_address : string option;
}

(** Get session statistics *)
let get_session_stats request =
  match get_session_info request with
  | Some info ->
      let now = current_timestamp () in
      let age = now -. info.created_at in
      let idle = now -. info.last_activity in
      let remaining = float_of_int session_max_age -. age in
      Some
        {
          user_id = info.user_id;
          age_seconds = age;
          idle_seconds = idle;
          remaining_seconds = remaining;
          device_id = info.device_id;
          ip_address = info.ip_address;
        }
  | None -> None
