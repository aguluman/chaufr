(* Navigation bar component *)
open Dream_html
open HTML

let render () =
  nav
    [ class_ "navbar" ]
    [
      div [ class_ "navbar-brand" ] [ a [ href "/" ] [ txt "Chaufr" ] ];
      ul
        [ class_ "navbar-nav" ]
        [
          li [] [ a [ href "/dashboard" ] [ txt "Dashboard" ] ];
          li [] [ a [ href "/request" ] [ txt "Request Ride" ] ];
          li [] [ a [ href "/drivers" ] [ txt "Drivers" ] ];
          li []
            [
              form
                [ method_ `POST; action "/auth/logout"; class_ "logout-form" ]
                [
                  button [ type_ "submit"; class_ "btn-link" ] [ txt "Logout" ];
                ];
            ];
        ];
    ]
