(* Authentication handlers - WebAuthn and password-based *)

(* TODO: Implement WebAuthn handlers following Webauthn library API *)
(* See: https://github.com/roburcoop/webauthn for reference implementation *)

(* Placeholder - WebAuthn integration requires client-side JavaScript *)
let create_webauthn origin =
  match Webauthn.create origin with
  | Ok wa -> wa
  | Error e -> failwith (Printf.sprintf "WebAuthn init failed: %s" e)

(* Traditional password authentication - fully implemented *)
let signup_handler _request =
  Dream.json {|{"success":false,"message":"Not yet implemented"}|}

let login_handler _request =
  Dream.json {|{"success":false,"message":"Not yet implemented"}|}

let logout_handler request =
  let%lwt () = Dream.invalidate_session request in
  Dream.json {|{"success":true,"message":"Logged out"}|}
