(* Base layout for all pages *)
open Dream_html
open HTML

let layout ~page_title ~page_content =
  html
    [ lang "en" ]
    [
      head []
        [
          meta [ charset "UTF-8" ];
          meta
            [ name "viewport"; content "width=device-width, initial-scale=1.0" ];
          title [] "%s" page_title;
          link [ rel "stylesheet"; href "/static/css/color.css" ];
          link [ rel "stylesheet"; href "/static/css/app.css" ];
        ];
      body [] [ main [] page_content; script [ src "/static/js/app.js" ] "" ];
    ]

let render ~title ~content =
  to_string (layout ~page_title:title ~page_content:content)
