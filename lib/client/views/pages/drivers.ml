(* Drivers page - public listing CTAs for visitors *)
open Dream_html
open HTML

let render () =
  let content =
    [
      h1 [ class_ "page-title" ] [ txt "Become a Driver" ];
      p []
        [
          txt
            "Chaufr connects vetted drivers with car owners who need a driver. \
             \n\n\
             We welcome new drivers — here's how to get started:";
        ];
      ul []
        [
          li [] [ txt "Create an account and complete your profile." ];
          li [] [ txt "Complete identity and driver background checks." ];
        ];
      p []
        [
          txt
            "When you're ready, sign up below to start the application process.";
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

  Layouts.Base.render ~title:"Become a Driver - Chaufr" ~content
