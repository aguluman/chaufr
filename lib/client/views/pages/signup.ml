(* Signup page - connects to handlers/auth.ml signup_handler *)
open Dream_html
open HTML

let render ?error ?next () =
  let content =
    [ h1 [ class_ "auth-title" ] [ txt "Create Your Account" ] ]
    @ (match error with
      | Some msg -> [ div [ class_ "alert alert-error" ] [ txt "%s" msg ] ]
      | None -> [])
    @ [
        (* Signup form - POST to /auth/signup which calls Auth.signup_handler *)
        form
          [ method_ `POST; action "/auth/signup"; class_ "auth-form" ]
          [
            div
              [ class_ "form-row" ]
              [
                div
                  [ class_ "form-group" ]
                  [
                    label [ for_ "first_name" ] [ txt "First Name" ];
                    input
                      [
                        type_ "text";
                        id "first_name";
                        name "first_name";
                        (* Auth.signup_handler expects "first_name" *)
                        required;
                      ];
                  ];
                div
                  [ class_ "form-group" ]
                  [
                    label [ for_ "last_name" ] [ txt "Last Name" ];
                    input
                      [
                        type_ "text";
                        id "last_name";
                        name "last_name";
                        (* Auth.signup_handler expects "last_name" *)
                        required;
                      ];
                  ];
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
                    (* Auth.signup_handler expects "email" *)
                    required;
                    placeholder "you@example.com";
                  ];
              ];
            div
              [ class_ "form-group" ]
              [
                label [ for_ "password" ] [ txt "Password" ];
                input
                  [
                    type_ "password";
                    id "password";
                    name "password";
                    (* Auth.signup_handler expects "password" *)
                    required;
                    minlength 8;
                  ];
                small [ class_ "form-text" ] [ txt "Minimum 8 characters" ];
              ];
            div
              [ class_ "form-group" ]
              [
                label [ for_ "phone" ] [ txt "Phone Number (Optional)" ];
                input
                  [
                    type_ "tel";
                    id "phone";
                    name "phone";
                    (* Auth.signup_handler expects "phone" (optional) *)
                    placeholder "+1 (555) 000-0000";
                  ];
              ];
            div
              [ class_ "form-group" ]
              [
                label
                  [ for_ "vehicle_description" ]
                  [ txt "Vehicle Description (Optional)" ];
                input
                  [
                    type_ "text";
                    id "vehicle_description";
                    name "vehicle_description";
                    (* Auth.signup_handler expects this (optional) *)
                    placeholder "e.g., Blue Honda Civic";
                  ];
                small
                  [ class_ "form-text" ]
                  [ txt "Only if you are a car-owner" ];
              ];
            button
              [ type_ "submit"; class_ "btn btn-primary btn-block" ]
              [ txt "Create Account" ];
            (* Propagate post-signup redirect if present *)
            (match next with
            | Some n -> input [ type_ "hidden"; name "next"; value "%s" n ]
            | None -> txt "");
          ];
        div
          [ class_ "auth-footer" ]
          [
            p []
              [
                txt "Already have an account? ";
                a [ href "/auth/login" ] [ txt "Login" ];
              ];
          ];
      ]
  in

  (* Wrap in auth layout *)
  Layouts.Auth.render ~title:"Sign Up - Chaufr" ~content
