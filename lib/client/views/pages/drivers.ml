(* Drivers page - shows different content based on auth status *)
open Dream_html
open HTML

let render ?(is_auth = false) ?(is_driver = false) () =
  let content =
    if is_driver then
      (* Driver is logged in - show their dashboard info or redirect message *)
      [
        h1 [ class_ "page-title" ] [ txt "You're Already a Driver!" ];
        p []
          [
            txt
              "You're already registered as a driver. Head to your dashboard \
               to see available ride requests.";
          ];
        div
          [ class_ "become-driver-cta" ]
          [
            a
              [ href "/driver/dashboard"; class_ "btn btn-primary" ]
              [ txt "Go to Driver Dashboard" ];
          ];
      ]
    else if is_auth then
      (* User is logged in (without vehicle description) 
          but not a driver 
        - show signup prompt *)
      [
        h1 [ class_ "page-title" ] [ txt "Become a Driver" ];
        p []
          [
            txt
              "Chaufr connects vetted drivers with car owners who need a \
               driver. \n\n\
               You're logged in! Complete your driver profile to start \
               accepting rides.";
          ];
        ul []
          [
            li [] [ txt "Complete your driver profile with license info." ];
            li [] [ txt "Pass identity and background verification." ];
            li [] [ txt "Start accepting ride requests!" ];
          ];
        div
          [ class_ "become-driver-cta" ]
          [
            a
              [ href "/signup/driver"; class_ "btn btn-primary" ]
              [ txt "Complete Driver Profile" ];
          ];
      ]
    else
      (* Not logged in - show public signup info *)
      [
        h1 [ class_ "page-title" ] [ txt "Become a Driver" ];
        p []
          [
            txt
              "Chaufr connects vetted drivers with car owners who need a \
               driver. \n\n\
               We welcome new drivers — here's how to get started:";
          ];
        ul []
          [
            li [] [ txt "Select the `Driver` Account Type." ];
            li [] [ txt "Enter your details." ];
            li [] [ txt "Create an account and complete your profile." ];
            li [] [ txt "Complete identity and driver background checks." ];
          ];
        p []
          [
            txt
              "When you're ready, sign up below to start the application \
               process.";
          ];
        div
          [ class_ "become-driver-cta" ]
          [
            a
              [ href "/auth/signup"; class_ "btn btn-primary" ]
              [ txt "Sign up as a Driver" ];
          ];
      ]
  in

  Layouts.Base.render_with_auth ~title:"Become a Driver - Chaufr" ~content
    ~is_auth ~is_driver ()
