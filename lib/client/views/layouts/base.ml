(* Base layout for all pages *)
open Dream_html
open HTML

let layout_with_auth ~is_auth ~page_title ~page_content ?(is_driver = false) ()
    =
  html
    [ lang "en" ]
    [
      head []
        [
          meta [ charset "UTF-8" ];
          meta
            [ name "viewport"; content "width=device-width, initial-scale=1.0" ];
          title [] "%s" page_title;
          link [ rel "icon"; href "/static/favicon.svg" ];
          link [ rel "stylesheet"; href "/static/css/color.css" ];
          link [ rel "stylesheet"; href "/static/css/app.css" ];
        ];
      body []
        [
          header
            [ class_ "site-header" ]
            [
              div
                [ class_ "header-inner" ]
                [
                  div [ class_ "brand" ] [ a [ href "/" ] [ txt "Chaufr" ] ];
                  button
                    [ type_ "button"; class_ "mobile-nav-toggle" ]
                    [ txt "☰" ];
                  (* Inside base.ml -> nav section *)
                  nav
                    [ id "header-nav"; class_ "header-nav" ]
                    (if is_auth then
                       List.concat
                         [
                           (* 1. Only show Request link if user is NOT a driver (Car Owner) *)
                           (if is_driver = false then
                              [
                                a
                                  [
                                    href "/request";
                                    class_ "nav-link nav-request";
                                  ]
                                  [ txt "Request" ];
                              ]
                            else []);
                           (* 2. Only show Drive link if user IS a driver *)
                           (if is_driver then
                              [
                                a
                                  [
                                    href "/driver/dashboard"; class_ "nav-link";
                                  ]
                                  [ txt "Drive" ];
                              ]
                            else []);
                           (* 3. General Auth Actions (Spacer + Logout) - "Become" removed from here *)
                           [
                             span [ class_ "nav-spacer" ] [];
                             form
                               [
                                 method_ `POST;
                                 action "/auth/logout";
                                 class_ "logout-form";
                               ]
                               [
                                 button
                                   [
                                     type_ "submit"; class_ "nav-link btn-link";
                                   ]
                                   [ txt "Logout" ];
                               ];
                           ];
                         ]
                     else
                       (* 4. Public View - Both Request and Become are visible to guests *)
                       [
                         a
                           [ href "/request"; class_ "nav-link nav-request" ]
                           [ txt "Request" ];
                         a
                           [ href "/drivers"; class_ "nav-link nav-become" ]
                           [ txt "Become" ];
                         span [ class_ "nav-spacer" ] [];
                         a
                           [ href "/auth/login"; class_ "nav-link" ]
                           [ txt "Login" ];
                         a
                           [ href "/auth/signup"; class_ "nav-link" ]
                           [ txt "Sign up" ];
                       ]);
                ];
            ];
          main [] page_content;
          script [ src "/static/js/app.js" ] "";
        ];
    ]

let layout ~page_title ~page_content =
  layout_with_auth ~is_auth:false ~page_title ~page_content ()

let render ~title ~content =
  to_string (layout ~page_title:title ~page_content:content)

let render_with_auth ~title ~content ~is_auth ?(is_driver = false) () =
  to_string
    (layout_with_auth ~is_auth ~page_title:title ~page_content:content
       ~is_driver ())
