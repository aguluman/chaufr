(* Main layout - Includes header and footer for authenticated pages *)
open Dream_html
open HTML

let render ~title ~content =
  Base.render ~title
    ~content:
      [
        header
          [ class_ "site-header" ]
          [
            nav
              [ class_ "navbar" ]
              [
                div
                  [ class_ "navbar-brand" ]
                  [ a [ href "/" ] [ txt "Chaufr" ] ];
                ul
                  [ class_ "navbar-nav" ]
                  [
                    li [] [ a [ href "/dashboard" ] [ txt "Dashboard" ] ];
                    li [] [ a [ href "/request" ] [ txt "Request Ride" ] ];
                    li [] [ a [ href "/drivers" ] [ txt "Drivers" ] ];
                    li []
                      [
                        form
                          [ method_ `POST; action "/auth/logout" ]
                          [ button [ type_ "submit" ] [ txt "Logout" ] ];
                      ];
                  ];
              ];
          ];
        main [ class_ "main-content" ] content;
        footer
          [ class_ "site-footer" ]
          [ p [] [ txt "© 2025 Chaufr - Campus Ridesharing" ] ];
      ]
