(* Login page - connects to handlers/auth.ml login_handler *)
open Dream_html
open HTML

let render request ?error ?next () =
  let content =
    [ h1 [ class_ "auth-title" ] [ txt "Login to Chaufr" ] ]
    @ (match error with
      | Some msg -> [ div [ class_ "alert alert-error" ] [ txt "%s" msg ] ]
      | None -> [])
    @ [
        (* Login form - POST to /auth/login which calls Auth.login_handler *)
        form
          [ method_ `POST; action "/auth/login"; class_ "auth-form" ]
          [
            input
              [
                type_ "hidden";
                name "dream.csrf";
                value "%s" (Dream.csrf_token request);
              ];
            div
              [ class_ "form-group" ]
              [
                label [ for_ "email" ] [ txt "Email" ];
                input
                  [
                    type_ "email";
                    id "email";
                    name "email";
                    (* Auth.login_handler expects "email" field *)
                    required;
                    placeholder "you@example.com";
                    autofocus;
                  ];
              ];
            (* Propagate next (post-login redirect) if present *)
            (match next with
            | Some n -> input [ type_ "hidden"; name "next"; value "%s" n ]
            | None -> txt "");
            div
              [ class_ "form-group" ]
              [
                label [ for_ "password" ] [ txt "Password" ];
                input
                  [
                    type_ "password";
                    id "password";
                    name "password";
                    (* Auth.login_handler expects "password" field *)
                    required;
                    placeholder "••••••••";
                  ];
              ];
            button
              [ type_ "submit"; class_ "btn btn-primary btn-block" ]
              [ txt "Login" ];
          ];
        div
          [ class_ "auth-footer" ]
          [
            p []
              [
                txt "Don't have an account? ";
                a [ href "/auth/signup" ] [ txt "Sign up" ];
              ];
          ];
      ]
  in

  (* Wrap in auth layout *)
  Layouts.Auth.render ~title:"Login - Chaufr" ~content
