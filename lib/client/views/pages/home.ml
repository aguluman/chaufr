(* Home page - Landing page for Chaufr *)
open Dream_html
open HTML

let render () =
  let content =
    [
      div
        [ class_ "hero" ]
        [
          h1 [] [ txt "Welcome to Chaufr" ];
          p []
            [
              txt
                "Book vetted drivers to drive your own vehicle—no parking \
                 hassle, no surge pricing";
            ];
          div
            [ class_ "cta-buttons" ]
            [
              a
                [ href "/auth/login"; class_ "btn btn-secondary" ]
                [ txt "Login" ];
              a
                [ href "/auth/signup"; class_ "btn btn-secondary" ]
                [ txt "Sign Up" ];
              a
                [ href "/request"; class_ "btn btn-primary" ]
                [ txt "Request a Driver" ];
              a
                [ href "/drivers"; class_ "btn btn-secondary" ]
                [ txt "Become a Driver" ];
            ];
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

  Layouts.Base.render ~title:"Chaufr - Peer-to-Peer Chauffeur Marketplace"
    ~content
