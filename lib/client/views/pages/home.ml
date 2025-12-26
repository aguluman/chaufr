(* Home page - Landing page for Chaufr *)
open Dream_html
open HTML

let render ?(is_auth = false) ?(is_driver = false) () =
  let content =
    [
      div
        [ class_ "hero" ]
        [
          h2 []
            [
              txt
                "Book vetted drivers to drive your own vehicle - no parking \
                 hassle, no surge pricing";
            ];
          div
            [ class_ "cta-buttons" ]
            (match (is_auth, is_driver) with
            | true, true ->
                (* Case 1: Logged in as Driver *)
                [
                  a
                    [ href "/driver/dashboard"; class_ "btn btn-primary" ]
                    [ txt "Go to Dashboard" ];
                ]
            | true, false ->
                (* Case 2: Logged in as Car Owner *)
                [
                  a
                    [ href "/request"; class_ "btn btn-primary" ]
                    [ txt "Request a Driver" ];
                ]
            | false, _ ->
                (* Case 3: Guest / Not Logged In *)
                [
                  a
                    [ href "/request"; class_ "btn btn-primary" ]
                    [ txt "Request a Driver" ];
                  a
                    [ href "/drivers"; class_ "btn btn-secondary" ]
                    [ txt "Become a Driver" ];
                ]);
        ];
      div
        [ class_ "features" ]
        [
          h2 [] [ txt "How It Works" ];
          div
            [ class_ "feature-grid" ]
            [
              div
                [ class_ "feature" ]
                [
                  h3 [] [ txt "1. Request" ];
                  p []
                    [ txt "Book a vetted driver for your time window or trip" ];
                ];
              div
                [ class_ "feature" ]
                [
                  h3 [] [ txt "2. Match" ];
                  p []
                    [
                      txt "Get matched with trusted, background-checked drivers";
                    ];
                ];
              div
                [ class_ "feature" ]
                [
                  h3 [] [ txt "3. Ride" ];
                  p []
                    [
                      txt
                        "Enjoy flexible, cost-effective transportation in your \
                         own car";
                    ];
                ];
            ];
        ];
    ]
  in

  Layouts.Base.render_with_auth
    ~title:"Chaufr - Peer-to-Peer Chauffeur Marketplace" ~content ~is_auth
    ~is_driver ()
