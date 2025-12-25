open Lwt.Syntax

let list_handler _request =
  let* result = Services.Driver_service.list_drivers () in
  match result with
  | Ok drivers ->
      let drivers_json = `List (List.map Models.Driver.to_yojson drivers) in
      Dream.json
        (Yojson.Safe.to_string
           (`Assoc
              [
                ("success", `Bool true);
                ("count", `Int (List.length drivers));
                ("drivers", drivers_json);
              ]))
  | Error err ->
      Dream.error (fun log ->
          log "[drivers.list] query failed: %s"
            (Database.Queries.string_of_query_error err));
      Dream.json ~status:`Internal_Server_Error
        (Printf.sprintf {|{"success":false,"message":"%s"}|}
           (Database.Queries.string_of_query_error err))

let search_handler request =
  match Dream.query request "location" with
  | None | Some "" ->
      Dream.json ~status:`Bad_Request
        {|{"success":false,"message":"location query parameter is required"}|}
  | Some location -> (
      let location = String.trim location in
      let* result =
        Services.Driver_service.list_available_drivers_by_location ~location
      in
      match result with
      | Ok drivers ->
          let drivers_json = `List (List.map Models.Driver.to_yojson drivers) in
          Dream.json
            (Yojson.Safe.to_string
               (`Assoc
                  [
                    ("success", `Bool true);
                    ("count", `Int (List.length drivers));
                    ("location", `String location);
                    ("drivers", drivers_json);
                  ]))
      | Error err ->
          Dream.error (fun log ->
              log "[drivers.search] query failed: %s"
                (Database.Queries.string_of_query_error err));
          Dream.json ~status:`Internal_Server_Error
            (Printf.sprintf {|{"success":false,"message":"%s"}|}
               (Database.Queries.string_of_query_error err)))
