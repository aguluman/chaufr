(* Driver Dashboard page - shows pending ride requests to drivers *)
open Dream_html
open HTML

let render request ~driver_name ~accepted_count () =
  let welcome_msg = Printf.sprintf "Welcome, %s! " driver_name in
  let accepted_btn =
    a
      [
        class_ "btn btn-secondary accepted-rides-link"; href "/driver/accepted";
      ]
      [ txt "View accepted rides ("; txt "%d" accepted_count; txt ")" ]
  in
  let content =
    [
      h1 [ class_ "page-title" ] [ txt "Driver Dashboard" ];
      p []
        [
          txt "%s" welcome_msg;
          txt "Below are the available ride requests you can accept.";
        ];
      div [ class_ "driver-actions" ] [ accepted_btn ];
      div
        [ id "pending-rides"; class_ "rides-list" ]
        [ p [ class_ "loading-text" ] [ txt "Loading ride requests..." ] ];
      input
        [
          type_ "hidden"; id "dream.csrf"; value "%s" (Dream.csrf_token request);
        ];
    ]
  in
  Layouts.Base.render_with_auth ~title:"Driver Dashboard - Chaufr" ~content
    ~is_auth:true ~is_driver:true ()
