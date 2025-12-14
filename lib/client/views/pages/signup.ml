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
            (* Role toggle: Car-owner (user) or Driver (subset of a user) *)
            div
              [ class_ "form-row" ]
              [
                div
                  [ class_ "form-group role-toggle" ]
                  [
                    label [] [ txt "Account Type:" ];
                    div
                      [ class_ "role-controls" ]
                      [
                        label []
                          [
                            input
                              [
                                type_ "radio";
                                name "role";
                                value "user";
                                id "role_user";
                                checked;
                              ];
                            txt " Car-owner";
                          ];
                        label []
                          [
                            input
                              [
                                type_ "radio";
                                name "role";
                                value "driver";
                                id "role_driver";
                              ];
                            txt " Driver";
                          ];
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
                label [ for_ "phone" ] [ txt "Phone Number" ];
                input
                  [
                    type_ "tel";
                    id "phone";
                    name "phone";
                    (* Auth.signup_handler expects "phone" *)
                    placeholder "+234 091 234 5678";
                  ];
              ];
            div
              [ class_ "form-group" ]
              [
                label
                  [ for_ "vehicle_description" ]
                  [ txt "Vehicle Description" ];
                input
                  [
                    type_ "text";
                    id "vehicle_description";
                    name "vehicle_description";
                    (* Auth.signup_handler expects this *)
                    placeholder "e.g., Blue Honda Civic";
                  ];
                small
                  [ class_ "form-text" ]
                  [ txt "Only if you are a car-owner" ];
              ];
            (* Driver-specific fields (hidden unless role=driver) *)
            div
              [ id "driver_fields"; class_ "driver-fields" ]
              [
                div
                  [ class_ "form-group" ]
                  [
                    label
                      [ for_ "drivers_license_number" ]
                      [ txt "Drivers License Number" ];
                    input
                      [
                        type_ "text";
                        id "drivers_license_number";
                        name "drivers_license_number";
                        placeholder "ABC123456";
                      ];
                  ];
                div
                  [ class_ "form-group" ]
                  [
                    label [ for_ "experience_years" ] [ txt "Years Driving" ];
                    input
                      [
                        type_ "number";
                        id "experience_years";
                        name "experience_years";
                        min "0";
                      ];
                  ];
                div
                  [ class_ "form-group" ]
                  [
                    label [ for_ "location" ] [ txt "Primary Location (City)" ];
                    input
                      [
                        type_ "text";
                        id "location";
                        name "location";
                        placeholder "e.g., Surulere, Lagos";
                      ];
                  ];
              ];
            button
              [ type_ "submit"; class_ "btn btn-primary btn-block" ]
              [ txt "Create Account" ];
            (* Propagate post-signup redirect if present - always include hidden 
              `next` input so JS can modify it *)
            (match next with
            | Some n ->
                input
                  [ type_ "hidden"; id "next_input"; name "next"; value "%s" n ]
            | None ->
                input [ type_ "hidden"; id "next_input"; name "next"; value "" ]);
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
