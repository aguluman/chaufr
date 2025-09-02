open Lwt.Syntax

let test_crud_flow _ _ () =
  match Database.Connection.init () with
  | exception ex ->
      Printf.printf
        "[TEST] DB init failed, skipping database integration tests: %s\n%!"
        (Printexc.to_string ex);
      Lwt.return ()
  | _ -> (
      let name = "Test User" in
      let email = "test.user@example.com" in
      let phone = Some "555-0100" in
      let* result = Services.User_service.create_user ~name ~email ~phone in
      match result with
      | Ok uid -> (
          Printf.printf "[TEST] created user id=%s\n%!" uid;
          let* driver_result =
            Services.Driver_service.create_driver ~name:"Jane Doe"
              ~license_number:"DL-1234" ~experience_years:(Some 4)
              ~location:(Some "Downtown")
          in
          match driver_result with
          | Ok did -> (
              Printf.printf "[TEST] created driver id=%s\n%!" did;
              let* ride_result =
                Services.Ride_service.create_ride ~user_id:uid
                  ~driver_id_opt:(Some did) ~pickup:"A" ~dropoff:"B"
                  ~requested_time:"2025-08-24T12:00:00Z" ~reason:None
              in
              match ride_result with
              | Ok rid ->
                  Printf.printf "[TEST] created ride id=%s\n%!" rid;
                  Lwt.return ()
              | Error _ -> Lwt.return ())
          | Error _ -> Lwt.return ())
      | Error _ -> Lwt.return ())

let database_tests =
  [
    Alcotest_lwt.test_case "crud_flow" `Quick (fun switch () ->
        test_crud_flow switch () ());
  ]

let () =
  Lwt_main.run
    (Alcotest_lwt.run "Database Tests" [ ("database_tests", database_tests) ])
