(* Authentication handlers - Password and WebAuthn *)

open Lwt.Syntax

(* ========================================================================== *)
(*                         WebAuthn Configuration                              *)
(* ========================================================================== *)

(* WebAuthn instance - WebAuthn library may have strict validation *)
(* For development, we'll disable WebAuthn if it fails to initialize *)
let get_rp_origin () =
  match Sys.getenv_opt "RP_ORIGIN" with
  | Some origin -> Some origin
  | None ->
      (* WebAuthn requires valid origin - localhost might not work *)
      (* Return None to indicate WebAuthn should be disabled in development *)
      Dream.warning (fun log ->
          log
            "WebAuthn disabled: RP_ORIGIN not set. Set RP_ORIGIN environment \
             variable for passkey support.");
      None

let create_webauthn origin =
  Dream.info (fun log -> log "Initializing WebAuthn with origin: %s" origin);
  match Webauthn.create origin with
  | Ok wa -> Some wa
  | Error e ->
      Dream.error (fun log -> log "WebAuthn initialization failed: %s" e);
      None

let webauthn_instance =
  lazy
    (match get_rp_origin () with
    | Some origin -> create_webauthn origin
    | None -> None)

let get_webauthn () =
  match Lazy.force webauthn_instance with
  | Some wa -> wa
  | None ->
      failwith "WebAuthn not configured - set RP_ORIGIN environment variable"

(* ========================================================================== *)
(*                    Password-Based Authentication                            *)
(* ========================================================================== *)

(** Signup handler - creates new user with password *)
let signup_handler request =
  let log_error msg = Dream.error (fun log -> log "[signup] %s" msg) in
  let log_warning msg = Dream.warning (fun log -> log "[signup] %s" msg) in

  try%lwt
    match%lwt Dream.form ~csrf:false request with
    | `Ok fields -> (
        let email = List.assoc_opt "email" fields in
        let password = List.assoc_opt "password" fields in
        let first_name = List.assoc_opt "first_name" fields in
        let last_name = List.assoc_opt "last_name" fields in
        let phone = List.assoc_opt "phone" fields in
        let vehicle_description = List.assoc_opt "vehicle_description" fields in

        match (email, password, first_name, last_name, phone) with
        | Some e, Some p, Some fn, Some ln, ph -> (
            let%lwt user_result =
              Services.User_service.create_user ~first_name:fn ~last_name:ln
                ~email:e ~phone:ph ~vehicle_description
            in

            match user_result with
            | Ok user_id -> (
                let%lwt pass_result =
                  Services.Password_service.create_password ~owner_id:user_id
                    ~owner_type:"user" ~plain_password:p
                in

                match pass_result with
                | Ok _ -> (
                    let%lwt session_result =
                      Util.Session.create_session request user_id
                    in

                    match session_result with
                    | Ok _session_info -> (
                        Dream.info (fun log ->
                            log
                              "[signup] User created successfully: user_id=%s \n\
                              \                               email=%s"
                              user_id e);
                        (* If the signup form included a `next` field, redirect there; otherwise return JSON. *)
                        let next_opt = List.assoc_opt "next" fields in
                        match next_opt with
                        | Some next ->
                            Dream.respond ~status:`Found
                              ~headers:[ ("Location", next) ]
                              ""
                        | None ->
                            Dream.json ~status:`Created
                              (Printf.sprintf
                                 {|{"success":true,"message":"User created and logged in","user_id":"%s"}|}
                                 user_id))
                    | Error err ->
                        log_error
                          (Printf.sprintf
                             "Session creation failed for user_id=%s: %s"
                             user_id err);
                        Dream.json ~status:`Internal_Server_Error
                          {|{"success":false,"message":"Failed to create session"}|}
                    )
                | Error err ->
                    log_error
                      (Printf.sprintf
                         "Password creation failed for user_id=%s: %s" user_id
                         (Database.Queries.string_of_query_error err));
                    Dream.json ~status:`Internal_Server_Error
                      {|{"success":false,"message":"Failed to create password"}|}
                )
            | Error err ->
                log_warning
                  (Printf.sprintf "User creation failed for email=%s: %s" e
                     (Database.Queries.string_of_query_error err));
                Dream.json ~status:`Bad_Request
                  {|{"success":false,"message":"Failed to create user"}|})
        | _ ->
            log_warning "Missing required fields in signup request";
            Dream.json ~status:`Bad_Request
              {|{"success":false,"message":"Missing required fields"}|})
    | _ ->
        log_warning "Invalid form data in signup request";
        Dream.json ~status:`Bad_Request
          {|{"success":false,"message":"Invalid form data"}|}
  with exn ->
    let backtrace = Printexc.get_backtrace () in
    log_error
      (Printf.sprintf "Unexpected error: %s\n%s" (Printexc.to_string exn)
         backtrace);
    Dream.json ~status:`Internal_Server_Error
      {|{"success":false,"message":"Internal server error"}|}

(** Login handler - password authentication *)
let login_handler request =
  let log_error msg = Dream.error (fun log -> log "[login] %s" msg) in
  let log_warning msg = Dream.warning (fun log -> log "[login] %s" msg) in

  try%lwt
    match%lwt Dream.form ~csrf:false request with
    | `Ok fields -> (
        let email = List.assoc_opt "email" fields in
        let password = List.assoc_opt "password" fields in

        match (email, password) with
        | Some e, Some p -> (
            let%lwt user_result = Services.User_service.get_user_by_email e in

            match user_result with
            | Ok (Some user) -> (
                match user.Models.User.id with
                | None ->
                    log_error
                      (Printf.sprintf "User found but ID missing for email=%s" e);
                    Dream.json ~status:`Internal_Server_Error
                      {|{"success":false,"message":"User ID missing"}|}
                | Some user_id -> (
                    let%lwt auth_result =
                      Services.Password_service.authenticate_by_owner
                        ~owner_id:user_id ~owner_type:"user" ~plain_password:p
                    in

                    match auth_result with
                    | Ok _password_id -> (
                        let%lwt session_result =
                          Util.Session.create_session request user_id
                        in

                        match session_result with
                        | Ok _session_info -> (
                            Dream.info (fun log ->
                                log
                                  "[login] Successful login: user_id=%s \n\
                                  \                                   email=%s"
                                  user_id e);
                            let next_opt = List.assoc_opt "next" fields in
                            match next_opt with
                            | Some next ->
                                Dream.respond ~status:`Found
                                  ~headers:[ ("Location", next) ]
                                  ""
                            | None ->
                                Dream.json ~status:`OK
                                  (Printf.sprintf
                                     {|{"success":true,"message":"Logged in successfully","user_id":"%s"}|}
                                     user_id))
                        | Error err ->
                            log_error
                              (Printf.sprintf
                                 "Session creation failed for user_id=%s: %s"
                                 user_id err);
                            Dream.json ~status:`Internal_Server_Error
                              {|{"success":false,"message":"Failed to create session"}|}
                        )
                    | Error `Invalid_credentials ->
                        log_warning
                          (Printf.sprintf "Invalid credentials for email=%s" e);
                        Dream.json ~status:`Unauthorized
                          {|{"success":false,"message":"Invalid credentials"}|}
                    | Error `Not_found ->
                        log_warning
                          (Printf.sprintf "Password not found for email=%s" e);
                        Dream.json ~status:`Unauthorized
                          {|{"success":false,"message":"Invalid credentials"}|})
                )
            | Ok None ->
                log_warning (Printf.sprintf "User not found for email=%s" e);
                Dream.json ~status:`Unauthorized
                  {|{"success":false,"message":"Invalid credentials"}|}
            | Error err ->
                log_error
                  (Printf.sprintf "User lookup error for email=%s: %s" e
                     (Database.Queries.string_of_query_error err));
                Dream.json ~status:`Internal_Server_Error
                  {|{"success":false,"message":"User lookup error"}|})
        | _ ->
            log_warning "Missing email or password in login request";
            Dream.json ~status:`Bad_Request
              {|{"success":false,"message":"Missing email or password"}|})
    | _ ->
        log_warning "Invalid form data in login request";
        Dream.json ~status:`Bad_Request
          {|{"success":false,"message":"Invalid form data"}|}
  with exn ->
    let backtrace = Printexc.get_backtrace () in
    log_error
      (Printf.sprintf "Unexpected error: %s\n%s" (Printexc.to_string exn)
         backtrace);
    Dream.json ~status:`Internal_Server_Error
      {|{"success":false,"message":"Internal server error"}|}

(* ========================================================================== *)
(*                         WebAuthn Registration                               *)
(* ========================================================================== *)

(** Step 1: Start WebAuthn registration - generates challenge *)
let webauthn_register_start_handler request =
  let log_error msg =
    Dream.error (fun log -> log "[webauthn_register_start] %s" msg)
  in
  let log_warning msg =
    Dream.warning (fun log -> log "[webauthn_register_start] %s" msg)
  in

  match Util.Session.get_session_info request with
  | None ->
      log_warning "Attempted registration without login";
      Dream.json ~status:`Unauthorized
        {|{"success":false,"message":"Must be logged in to register passkey"}|}
  | Some session_info -> (
      try
        let wa =
          try get_webauthn ()
          with Failure msg ->
            log_warning msg;
            raise
              (Failure
                 "WebAuthn not configured for development. Set RP_ORIGIN \
                  environment variable to enable passkeys (e.g., \
                  RP_ORIGIN=https://yourdomain.com)")
        in
        let _, challenge_b64 = Webauthn.generate_challenge () in

        let* () = Util.Session.set_webauthn_challenge request challenge_b64 in
        let* () =
          Util.Session.set_webauthn_user_id request session_info.user_id
        in

        Dream.info (fun log ->
            log "[webauthn_register_start] Challenge generated for user_id=%s"
              session_info.user_id);

        Dream.json ~status:`OK
          (Printf.sprintf
             {|{"success":true,"challenge":"%s","user_id":"%s","rp_id":"%s","rp_name":"Chaufr"}|}
             challenge_b64 session_info.user_id (Webauthn.rpid wa))
      with exn ->
        let backtrace = Printexc.get_backtrace () in
        log_error
          (Printf.sprintf "Unexpected error for user_id=%s: %s\n%s"
             session_info.user_id (Printexc.to_string exn) backtrace);
        Dream.json ~status:`Internal_Server_Error
          {|{"success":false,"message":"Internal server error"}|})

(** Step 2: Finish WebAuthn registration - validates attestation *)
let webauthn_register_finish_handler request =
  let log_error msg =
    Dream.error (fun log -> log "[webauthn_register_finish] %s" msg)
  in
  let log_warning msg =
    Dream.warning (fun log -> log "[webauthn_register_finish] %s" msg)
  in

  match Util.Session.get_session_info request with
  | None ->
      log_warning "Attempted registration finish without login";
      Dream.json ~status:`Unauthorized
        {|{"success":false,"message":"Must be logged in"}|}
  | Some session_info -> (
      try
        let wa = get_webauthn () in
        let* body = Dream.body request in

        match Webauthn.register_response_of_string body with
        | Error (`Json_decoding (ctx, msg, _)) ->
            log_warning
              (Printf.sprintf "JSON decode error for user_id=%s: %s - %s"
                 session_info.user_id ctx msg);
            Dream.json ~status:`Bad_Request
              (Printf.sprintf
                 {|{"success":false,"message":"JSON decode error: %s - %s"}|}
                 ctx msg)
        | Ok register_response -> (
            match Webauthn.register wa register_response with
            | Error err ->
                log_warning
                  (Format.asprintf
                     "WebAuthn registration failed for user_id=%s: %a"
                     session_info.user_id Webauthn.pp_error err);
                Dream.json ~status:`Bad_Request
                  (Printf.sprintf
                     {|{"success":false,"message":"Registration failed: %s"}|}
                     (Format.asprintf "%a" Webauthn.pp_error err))
            | Ok (returned_challenge, registration) -> (
                let stored_challenge_opt =
                  Util.Session.get_webauthn_challenge request
                in
                let stored_user_id_opt =
                  Util.Session.get_webauthn_user_id request
                in

                match (stored_challenge_opt, stored_user_id_opt) with
                | None, _ | _, None ->
                    log_error
                      (Printf.sprintf
                         "Missing challenge or user ID in session for \
                          user_id=%s"
                         session_info.user_id);
                    Dream.json ~status:`Bad_Request
                      {|{"success":false,"message":"Missing challenge or user ID in session"}|}
                | Some stored_challenge, Some stored_user_id -> (
                    let returned_challenge_str =
                      Webauthn.challenge_to_string returned_challenge
                    in

                    if
                      not (String.equal returned_challenge_str stored_challenge)
                    then (
                      log_warning
                        (Printf.sprintf "Challenge mismatch for user_id=%s"
                           session_info.user_id);
                      Dream.json ~status:`Bad_Request
                        {|{"success":false,"message":"Challenge mismatch"}|})
                    else if
                      not (String.equal stored_user_id session_info.user_id)
                    then (
                      log_warning
                        (Printf.sprintf "User ID mismatch for user_id=%s"
                           session_info.user_id);
                      Dream.json ~status:`Bad_Request
                        {|{"success":false,"message":"User ID mismatch"}|})
                    else
                      let cred = registration.attested_credential_data in

                      let public_key_b64 =
                        Base64.encode_string
                          (Mirage_crypto_ec.P256.Dsa.pub_to_octets
                             cred.public_key)
                      in
                      let credential_id_b64 =
                        Base64.encode_string cred.credential_id
                      in

                      let transports =
                        match registration.certificate with
                        | Some cert -> (
                            match Webauthn.transports_of_cert cert with
                            | Ok transports ->
                                let transport_strings =
                                  List.map
                                    (Format.asprintf "%a" Webauthn.pp_transport)
                                    transports
                                in
                                Some (String.concat "," transport_strings)
                            | Error (`Msg err) ->
                                log_warning
                                  (Printf.sprintf
                                     "Failed to extract transports for \
                                      user_id=%s: %s"
                                     session_info.user_id err);
                                None)
                        | None -> None
                      in

                      let* passkey_result =
                        Services.Passkey_service.create_passkey
                          ~owner_id:session_info.user_id ~owner_type:"user"
                          ~credential_id:credential_id_b64
                          ~public_key:public_key_b64
                          ~sign_count:registration.sign_count ~transports
                          ~display_name:None
                      in

                      let* () = Util.Session.clear_webauthn_challenge request in
                      let* () = Util.Session.clear_webauthn_user_id request in

                      match passkey_result with
                      | Ok passkey_id ->
                          Dream.info (fun log ->
                              log
                                "[webauthn_register_finish] Passkey \
                                 registered: user_id=%s passkey_id=%s"
                                session_info.user_id passkey_id);
                          Dream.json ~status:`Created
                            (Printf.sprintf
                               {|{"success":true,"message":"Passkey registered","passkey_id":"%s"}|}
                               passkey_id)
                      | Error err ->
                          log_error
                            (Printf.sprintf
                               "Failed to store passkey for user_id=%s: %s"
                               session_info.user_id
                               (Database.Queries.string_of_query_error err));
                          Dream.json ~status:`Internal_Server_Error
                            (Printf.sprintf
                               {|{"success":false,"message":"Failed to store passkey: %s"}|}
                               (Database.Queries.string_of_query_error err)))))
      with exn ->
        let backtrace = Printexc.get_backtrace () in
        log_error
          (Printf.sprintf "Unexpected error for user_id=%s: %s\n%s"
             session_info.user_id (Printexc.to_string exn) backtrace);
        Dream.json ~status:`Internal_Server_Error
          {|{"success":false,"message":"Internal server error"}|})

(* ========================================================================== *)
(*                       WebAuthn Authentication                               *)
(* ========================================================================== *)

(** Step 1: Start WebAuthn authentication - generates challenge *)
let webauthn_authenticate_start_handler request =
  let log_error msg =
    Dream.error (fun log -> log "[webauthn_auth_start] %s" msg)
  in
  let log_warning msg =
    Dream.warning (fun log -> log "[webauthn_auth_start] %s" msg)
  in

  try
    match Dream.query request "email" with
    | None ->
        log_warning "Email parameter missing";
        Dream.json ~status:`Bad_Request
          {|{"success":false,"message":"Email required"}|}
    | Some email -> (
        let wa = get_webauthn () in
        let* user_result = Services.User_service.get_user_by_email email in

        match user_result with
        | Ok (Some user) -> (
            match user.Models.User.id with
            | None ->
                log_error
                  (Printf.sprintf "User found but ID missing for email=%s" email);
                Dream.json ~status:`Internal_Server_Error
                  {|{"success":false,"message":"User ID missing"}|}
            | Some user_id -> (
                let _, challenge_b64 = Webauthn.generate_challenge () in

                let* () =
                  Util.Session.set_webauthn_challenge request challenge_b64
                in
                let* () = Util.Session.set_webauthn_user_id request user_id in

                let* passkeys_result =
                  Services.Passkey_service.find_passkeys_by_owner
                    ~owner_id:user_id ~owner_type:"user"
                in

                match passkeys_result with
                | Ok passkeys ->
                    let credential_ids =
                      List.map
                        (fun p -> p.Models.Passkey.credential_id)
                        passkeys
                    in

                    Dream.info (fun log ->
                        log
                          "[webauthn_auth_start] Challenge generated: \
                           user_id=%s email=%s passkey_count=%d"
                          user_id email (List.length passkeys));

                    Dream.json ~status:`OK
                      (Printf.sprintf
                         {|{"success":true,"challenge":"%s","credential_ids":%s,"rp_id":"%s"}|}
                         challenge_b64
                         (Yojson.Safe.to_string
                            (`List
                               (List.map (fun id -> `String id) credential_ids)))
                         (Webauthn.rpid wa))
                | Error err ->
                    log_error
                      (Printf.sprintf
                         "Failed to get passkeys for user_id=%s: %s" user_id
                         (Database.Queries.string_of_query_error err));
                    Dream.json ~status:`Internal_Server_Error
                      (Printf.sprintf
                         {|{"success":false,"message":"Failed to get passkeys: %s"}|}
                         (Database.Queries.string_of_query_error err))))
        | Ok None ->
            log_warning (Printf.sprintf "User not found for email=%s" email);
            Dream.json ~status:`Unauthorized
              {|{"success":false,"message":"User not found"}|}
        | Error err ->
            log_error
              (Printf.sprintf "User lookup error for email=%s: %s" email
                 (Database.Queries.string_of_query_error err));
            Dream.json ~status:`Internal_Server_Error
              {|{"success":false,"message":"User lookup error"}|})
  with exn ->
    let backtrace = Printexc.get_backtrace () in
    log_error
      (Printf.sprintf "Unexpected error: %s\n%s" (Printexc.to_string exn)
         backtrace);
    Dream.json ~status:`Internal_Server_Error
      {|{"success":false,"message":"Internal server error"}|}

(** Step 2: Finish WebAuthn authentication - validates signature *)
let webauthn_authenticate_finish_handler request =
  let log_error msg =
    Dream.error (fun log -> log "[webauthn_auth_finish] %s" msg)
  in
  let log_warning msg =
    Dream.warning (fun log -> log "[webauthn_auth_finish] %s" msg)
  in

  try
    let wa = get_webauthn () in
    let* body = Dream.body request in

    match Webauthn.authenticate_response_of_string body with
    | Error (`Json_decoding (ctx, msg, _)) ->
        log_warning (Printf.sprintf "JSON decode error: %s - %s" ctx msg);
        Dream.json ~status:`Bad_Request
          (Printf.sprintf
             {|{"success":false,"message":"JSON decode error: %s - %s"}|} ctx
             msg)
    | Ok auth_response -> (
        let stored_challenge_opt =
          Util.Session.get_webauthn_challenge request
        in
        let stored_user_id_opt = Util.Session.get_webauthn_user_id request in

        match (stored_challenge_opt, stored_user_id_opt) with
        | None, _ | _, None ->
            log_warning "Missing challenge or user ID in session";
            Dream.json ~status:`Bad_Request
              {|{"success":false,"message":"Missing challenge or user ID in session"}|}
        | Some _stored_challenge, Some user_id -> (
            let credential_id_opt =
              try
                let json = Yojson.Safe.from_string body in
                match Yojson.Safe.Util.member "id" json with
                | `String id -> Some id
                | _ -> None
              with _ -> None
            in

            match credential_id_opt with
            | None ->
                log_warning "Missing credential ID in response";
                Dream.json ~status:`Bad_Request
                  {|{"success":false,"message":"Missing credential ID in response"}|}
            | Some credential_id_b64 -> (
                let* passkey_result =
                  Services.Passkey_service.find_passkey_by_credential_id
                    ~credential_id:credential_id_b64
                in

                match passkey_result with
                | Error err ->
                    log_warning
                      (Printf.sprintf
                         "Passkey not found: credential_id=%s error=%s"
                         credential_id_b64
                         (Database.Queries.string_of_query_error err));
                    Dream.json ~status:`Unauthorized
                      {|{"success":false,"message":"Passkey not found"}|}
                | Ok passkey -> (
                    if not (String.equal passkey.owner_id user_id) then (
                      log_warning
                        (Printf.sprintf "User mismatch: expected=%s actual=%s"
                           user_id passkey.owner_id);
                      Dream.json ~status:`Unauthorized
                        {|{"success":false,"message":"User mismatch"}|})
                    else
                      let public_key_result =
                        try
                          let pk_str = Base64.decode_exn passkey.public_key in
                          match
                            Mirage_crypto_ec.P256.Dsa.pub_of_octets pk_str
                          with
                          | Ok pk -> Ok pk
                          | Error e ->
                              Error
                                (Format.asprintf
                                   "Failed to parse public key: %a"
                                   Mirage_crypto_ec.pp_error e)
                        with exn ->
                          Error
                            (Printf.sprintf "Failed to decode public key: %s"
                               (Printexc.to_string exn))
                      in

                      match public_key_result with
                      | Error msg ->
                          log_error
                            (Printf.sprintf
                               "Public key error for user_id=%s: %s" user_id msg);
                          Dream.json ~status:`Internal_Server_Error
                            {|{"success":false,"message":"Public key error"}|}
                      | Ok public_key -> (
                          match
                            Webauthn.authenticate wa public_key auth_response
                          with
                          | Error err ->
                              log_warning
                                (Format.asprintf
                                   "WebAuthn authentication failed for \
                                    user_id=%s: %a"
                                   user_id Webauthn.pp_error err);
                              Dream.json ~status:`Unauthorized
                                (Printf.sprintf
                                   {|{"success":false,"message":"Authentication failed: %s"}|}
                                   (Format.asprintf "%a" Webauthn.pp_error err))
                          | Ok (returned_challenge, authentication) -> (
                              let stored_challenge =
                                Option.get stored_challenge_opt
                              in
                              let returned_challenge_str =
                                Webauthn.challenge_to_string returned_challenge
                              in

                              if
                                not
                                  (String.equal returned_challenge_str
                                     stored_challenge)
                              then (
                                log_warning
                                  (Printf.sprintf
                                     "Challenge mismatch for user_id=%s" user_id);
                                Dream.json ~status:`Bad_Request
                                  {|{"success":false,"message":"Challenge mismatch"}|})
                              else
                                let* _update_result =
                                  match passkey.id with
                                  | Some passkey_id ->
                                      Services.Passkey_service
                                      .update_passkey_counter ~passkey_id
                                        ~sign_count:authentication.sign_count
                                  | None ->
                                      log_warning
                                        (Printf.sprintf
                                           "Passkey ID missing for user_id=%s"
                                           user_id);
                                      Lwt.return (Ok ())
                                in

                                let* () =
                                  Util.Session.clear_webauthn_challenge request
                                in
                                let* () =
                                  Util.Session.clear_webauthn_user_id request
                                in

                                let* session_result =
                                  Util.Session.create_session request user_id
                                in

                                match session_result with
                                | Ok _session_info ->
                                    Dream.info (fun log ->
                                        log
                                          "[webauthn_auth_finish] Successful \
                                           authentication: user_id=%s"
                                          user_id);
                                    Dream.json ~status:`OK
                                      (Printf.sprintf
                                         {|{"success":true,"message":"Authenticated successfully","user_id":"%s"}|}
                                         user_id)
                                | Error err ->
                                    log_error
                                      (Printf.sprintf
                                         "Session creation failed for \
                                          user_id=%s: %s"
                                         user_id err);
                                    Dream.json ~status:`Internal_Server_Error
                                      {|{"success":false,"message":"Failed to create session"}|}
                              ))))))
  with exn ->
    let backtrace = Printexc.get_backtrace () in
    log_error
      (Printf.sprintf "Unexpected error: %s\n%s" (Printexc.to_string exn)
         backtrace);
    Dream.json ~status:`Internal_Server_Error
      {|{"success":false,"message":"Internal server error"}|}

(* ========================================================================== *)
(*                      Passkey Management                                     *)
(* ========================================================================== *)

(** List user's registered passkeys *)
let list_passkeys_handler request =
  let log_error msg = Dream.error (fun log -> log "[list_passkeys] %s" msg) in
  let log_warning msg =
    Dream.warning (fun log -> log "[list_passkeys] %s" msg)
  in

  match Util.Session.get_session_info request with
  | None ->
      log_warning "Attempted to list passkeys without login";
      Dream.json ~status:`Unauthorized
        {|{"success":false,"message":"Must be logged in"}|}
  | Some session_info -> (
      let* passkeys_result =
        Services.Passkey_service.find_passkeys_by_owner
          ~owner_id:session_info.user_id ~owner_type:"user"
      in

      match passkeys_result with
      | Ok passkeys ->
          Dream.info (fun log ->
              log "[list_passkeys] Retrieved passkeys: user_id=%s count=%d"
                session_info.user_id (List.length passkeys));
          let passkeys_json =
            `List (List.map Models.Passkey.to_yojson passkeys)
          in
          Dream.json ~status:`OK
            (Yojson.Safe.to_string
               (`Assoc [ ("success", `Bool true); ("passkeys", passkeys_json) ]))
      | Error err ->
          log_error
            (Printf.sprintf "Failed to list passkeys for user_id=%s: %s"
               session_info.user_id
               (Database.Queries.string_of_query_error err));
          Dream.json ~status:`Internal_Server_Error
            (Printf.sprintf
               {|{"success":false,"message":"Failed to list passkeys: %s"}|}
               (Database.Queries.string_of_query_error err)))

(** Delete a specific passkey *)
let delete_passkey_handler request =
  let log_error msg = Dream.error (fun log -> log "[delete_passkey] %s" msg) in
  let log_warning msg =
    Dream.warning (fun log -> log "[delete_passkey] %s" msg)
  in

  match Util.Session.get_session_info request with
  | None ->
      log_warning "Attempted to delete passkey without login";
      Dream.json ~status:`Unauthorized
        {|{"success":false,"message":"Must be logged in"}|}
  | Some session_info -> (
      match Dream.param request "id" with
      | passkey_id -> (
          let* passkeys_result =
            Services.Passkey_service.find_passkeys_by_owner
              ~owner_id:session_info.user_id ~owner_type:"user"
          in

          match passkeys_result with
          | Error err ->
              log_error
                (Printf.sprintf
                   "Failed to verify ownership for user_id=%s passkey_id=%s: %s"
                   session_info.user_id passkey_id
                   (Database.Queries.string_of_query_error err));
              Dream.json ~status:`Internal_Server_Error
                {|{"success":false,"message":"Failed to verify ownership"}|}
          | Ok passkeys -> (
              let owned =
                List.exists
                  (fun p -> p.Models.Passkey.id = Some passkey_id)
                  passkeys
              in

              if not owned then (
                log_warning
                  (Printf.sprintf
                     "Unauthorized deletion attempt: user_id=%s passkey_id=%s"
                     session_info.user_id passkey_id);
                Dream.json ~status:`Forbidden
                  {|{"success":false,"message":"Not authorized to delete this passkey"}|})
              else
                let* delete_result =
                  Services.Passkey_service.delete_passkey ~passkey_id
                in

                match delete_result with
                | Ok () ->
                    Dream.info (fun log ->
                        log
                          "[delete_passkey] Passkey deleted: user_id=%s \
                           passkey_id=%s"
                          session_info.user_id passkey_id);
                    Dream.json ~status:`OK
                      {|{"success":true,"message":"Passkey deleted"}|}
                | Error err ->
                    log_error
                      (Printf.sprintf
                         "Failed to delete passkey: user_id=%s passkey_id=%s \
                          error=%s"
                         session_info.user_id passkey_id
                         (Database.Queries.string_of_query_error err));
                    Dream.json ~status:`Internal_Server_Error
                      {|{"success":false,"message":"Failed to delete passkey"}|}
              )))

(* ========================================================================== *)
(*                      Session Management                                     *)
(* ========================================================================== *)

(** Logout handler - invalidates session *)
let logout_handler request =
  let user_id =
    match Util.Session.get_session_info request with
    | Some info -> Some info.user_id
    | None -> None
  in

  let%lwt () = Util.Session.invalidate_session request in

  (match user_id with
  | Some id ->
      Dream.info (fun log -> log "[logout] User logged out: user_id=%s" id)
  | None -> Dream.info (fun log -> log "[logout] Logout without active session"));

  Dream.json {|{"success":true,"message":"Logged out successfully"}|}

(** Session status handler - checks if user is authenticated *)
let session_status_handler request =
  match Util.Session.get_session_info request with
  | Some info ->
      let age =
        Util.Session.get_session_age request |> Option.value ~default:0.0
      in
      let idle =
        Util.Session.get_session_idle_time request |> Option.value ~default:0.0
      in
      Dream.json
        (Printf.sprintf
           {|{"authenticated":true,"user_id":"%s","session_age":%.0f,"idle_time":%.0f}|}
           info.user_id age idle)
  | None -> Dream.json {|{"authenticated":false}|}
