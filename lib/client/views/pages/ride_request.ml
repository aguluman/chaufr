(* Request page - requires authentication to create a ride request *)
open Dream_html
open HTML

let render request ?(has_vehicle = true) ?(is_driver = false) () =
  let content =
    [
      h1 [ class_ "page-title" ] [ txt "Request a Driver" ];
      p []
        [
          txt
            "Create a request for a driver — we'll match you with available \
             drivers.";
        ];
      (if not has_vehicle then
         div
           [ class_ "alert alert-warning" ]
           [
             txt
               "You are not a car owner. You need to add a vehicle description \
                to your profile before you can request a ride.";
           ]
       else
         form
           [
             method_ `POST;
             action "/api/rides";
             class_ "request-form";
             id "ride-request-form";
           ]
           [
             input
               [
                 type_ "hidden";
                 name "dream.csrf";
                 value "%s" (Dream.csrf_token request);
               ];
             div
               [ class_ "form-group" ]
               [
                 label [ for_ "pickup_location" ] [ txt "Pickup Location" ];
                 input
                   [
                     type_ "text";
                     id "pickup_location";
                     name "pickup_location";
                     required;
                     placeholder "e.g. 123 Nike St, Surulere, Lagos";
                   ];
               ];
             div
               [ class_ "form-group" ]
               [
                 label [ for_ "dropoff_location" ] [ txt "Dropoff Location" ];
                 input
                   [
                     type_ "text";
                     id "dropoff_location";
                     name "dropoff_location";
                     required;
                     placeholder "e.g. Murtala Muhammed International Airport";
                   ];
               ];
             div
               [ class_ "form-group" ]
               [
                 label [ for_ "requested_time" ] [ txt "Requested Time" ];
                 input
                   [
                     type_ "datetime-local";
                     id "requested_time";
                     name "requested_time";
                     required;
                   ];
               ];
             div
               [ class_ "form-group" ]
               [
                 label [ for_ "vehicle_notes" ] [ txt "Vehicle Notes" ];
                 textarea
                   [
                     id "vehicle_notes";
                     name "vehicle_notes";
                     placeholder
                       "e.g. Black Toyota Camry, Plate ABC-123. Any specific \
                        instructions for the driver?";
                   ]
                   "";
               ];
             button
               [ type_ "submit"; class_ "btn btn-primary" ]
               [ txt "Submit Request" ];
             div
               [ id "form-message"; class_ "alert"; style_ "display: none;" ]
               [];
           ]);
    ]
  in
  Layouts.Base.render_with_auth ~title:"Request a Driver - Chaufr" ~content
    ~is_auth:true ~is_driver ()
