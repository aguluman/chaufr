(* Driver profile completion page *)
open Dream_html
open HTML

let render request ?error ?(first_name = "") ?(last_name = "") () =
  let header = h1 [ class_ "auth-title" ] [ txt "Become a Driver" ] in

  let error_block =
    match error with
    | Some msg -> [ div [ class_ "alert alert-error" ] [ txt "%s" msg ] ]
    | None -> []
  in

  let intro =
    if first_name <> "" || last_name <> "" then
      [
        p
          [ class_ "form-text" ]
          [
            txt
              "Hi %s %s — please complete your driver profile to start \
               receiving requests."
              first_name last_name;
          ];
      ]
    else []
  in

  let form_block =
    form
      [ method_ `POST; action "/signup/driver"; class_ "auth-form" ]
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
            label
              [ for_ "drivers_license_number" ]
              [ txt "Drivers License Number" ];
            input
              [
                type_ "text";
                id "drivers_license_number";
                name "drivers_license_number";
                required;
                placeholder "ABC123456";
              ];
            small [ class_ "form-text" ] [ txt "This field is required" ];
          ];
        div
          [ class_ "form-group" ]
          [
            label [ for_ "experience_years" ] [ txt "Years of Experience" ];
            input
              [
                type_ "number";
                id "experience_years";
                name "experience_years";
                required;
                min "0";
              ];
            small [ class_ "form-text" ] [ txt "This field is required" ];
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
                required;
                placeholder "e.g., Surulere, Lagos";
              ];
            small [ class_ "form-text" ] [ txt "This field is required" ];
          ];
        button
          [ type_ "submit"; class_ "btn btn-primary btn-block" ]
          [ txt "Complete Driver Profile" ];
      ]
  in

  let content = [ header ] @ error_block @ intro @ [ form_block ] in

  Layouts.Auth.render ~title:"Driver Profile - Chaufr" ~content
