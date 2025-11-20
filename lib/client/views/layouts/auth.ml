(* Auth layout - Centered, clean layout for login/signup *)
open Dream_html
open HTML

let render ~title ~content =
  Base.render ~title
    ~content:
      [
        div
          [ class_ "auth-layout" ]
          [
            div
              [ class_ "auth-container" ]
              [ div [ class_ "auth-box" ] content ];
          ];
      ]
