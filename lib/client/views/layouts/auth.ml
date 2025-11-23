(* Auth layout - Centered, clean layout for login/signup *)
open Dream_html
open HTML

let render ~title ~content =
  let wrapped =
    [
      div
        [ class_ "auth-layout" ]
        [
          div [ class_ "auth-container" ] [ div [ class_ "auth-box" ] content ];
        ];
    ]
  in
  Base.render ~title ~content:wrapped
