(* Request page - requires authentication to create a ride request *)
open Dream_html
open HTML

let render () =
  let content =
    [
      h1 [ class_ "page-title" ] [ txt "Request a Driver" ];
      p []
        [
          txt
            "Create a request for a driver — we'll match you with available \
             drivers.";
        ];
      div [ class_ "request-placeholder" ] [ txt "Request form coming soon." ];
    ]
  in
  Layouts.Base.render ~title:"Request a Driver - Chaufr" ~content
