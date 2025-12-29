(* Driver Dashboard page - shows accepted ride requests to drivers *)
open Dream_html
open HTML

let render request ~driver_name () =
  let welcome_msg = Printf.sprintf "Welcome, %s! " driver_name in
  let content =
    [
      h1 [ class_ "page-title" ] [ txt "Driver Dashboard" ];
      p []
        [
          txt "%s" welcome_msg;
          txt "Below are the accepted ride requests you can accept.";
        ];
      div
        [ id "accepted-rides"; class_ "rides-list" ]
        [
          p
            [ class_ "loading-text" ]
            [ txt "Loading accepted ride requests..." ];
        ];
      input
        [
          type_ "hidden"; id "dream.csrf"; value "%s" (Dream.csrf_token request);
        ];
    ]
  in
  Layouts.Base.render_with_auth ~title:"Driver Dashboard - Chaufr" ~content
    ~is_auth:true ~is_driver:true ()
