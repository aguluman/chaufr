open Dream_html
open HTML

let render ?error () =
  let page_content =
    [
      h1 [ class_ "auth-title" ] [ txt "🔑 Test Passkeys (WebAuthn)" ];
      p [] [ txt "Test your passkey registration and authentication here." ];
    ]
    @ (match error with
      | Some msg -> [ div [ class_ "alert alert-error" ] [ txt "%s" msg ] ]
      | None -> [])
    @ [
        div
          [ class_ "passkey-section" ]
          [
            h2 [] [ txt "1️⃣ Register a Passkey" ];
            p []
              [
                txt
                  "You must be logged in to register a passkey. It will be \
                   linked to your current session.";
              ];
            button
              [ attr "onclick=\"registerPasskey()\""; class_ "btn btn-primary" ]
              [ txt "Register Passkey" ];
          ];
        div
          [ class_ "passkey-section" ]
          [
            h2 [] [ txt "2️⃣ Login with Passkey" ];
            form
              [
                attr
                  "onsubmit=\"event.preventDefault(); \
                   authenticatePasskey(this.email.value)\"";
              ]
              [
                div
                  [ class_ "form-group" ]
                  [
                    label [ for_ "email" ] [ txt "Email" ];
                    input
                      [
                        type_ "email";
                        id "email";
                        name "email";
                        required;
                        placeholder "your@email.com";
                      ];
                  ];
                button
                  [ type_ "submit"; class_ "btn btn-primary" ]
                  [ txt "Login with Passkey" ];
              ];
          ];
        div
          [ class_ "passkey-section" ]
          [
            h2 [] [ txt "📝 Instructions" ];
            ol []
              [
                li []
                  [
                    txt "First, log in with your password at ";
                    a [ href "/auth/login" ] [ txt "/auth/login" ];
                  ];
                li []
                  [
                    txt
                      "Click \"Register Passkey\" - your browser will prompt \
                       for biometric/PIN";
                  ];
                li []
                  [
                    txt
                      "Log out, then try \"Login with Passkey\" with your email";
                  ];
                li []
                  [
                    txt
                      "Your browser will recognize you and log you in \
                       automatically!";
                  ];
              ];
          ];
        div
          [ class_ "passkey-section" ]
          [
            h3 [] [ txt "🔍 Debug Console" ];
            p []
              [
                txt
                  "Open your browser's developer console (F12) to see detailed \
                   WebAuthn logs.";
              ];
          ];
        div
          [ class_ "auth-footer" ]
          [
            a [ href "/auth/login" ] [ txt "← Back to Login" ];
            txt " | ";
            a [ href "/auth/logout" ] [ txt "Logout" ];
          ];
      ]
  in

  (* Use custom layout with WebAuthn script *)
  to_string
    (html
       [ lang "en" ]
       [
         head []
           [
             meta [ charset "UTF-8" ];
             meta
               [
                 name "viewport";
                 content "width=device-width, initial-scale=1.0";
               ];
             title [] "Test Passkeys - Chaufr";
             link [ rel "stylesheet"; href "/static/css/color.css" ];
             link [ rel "stylesheet"; href "/static/css/app.css" ];
             script [ src "/static/js/webauthn.js" ] "";
           ];
         body [] [ main [] page_content; script [ src "/static/js/app.js" ] "" ];
       ])
