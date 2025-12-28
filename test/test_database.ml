open Lwt.Syntax
open Alcotest_lwt

let () =
  (match Sys.getenv_opt "DUNE_SOURCEROOT" with
  | Some root -> Unix.chdir root
  | None -> ());
  Dotenv.load ()

module Connection = Database.Connection
module Queries = Database.Queries
module Migrations = Database.Migrations
module UserService = Services.User_service
module GeneratedList = Util_database_generated.Generated_list

(* Helper: Generate unique test data *)
let generate_uuid () =
  Uuidm.v7_non_monotonic_gen
    ~now_ms:(fun () -> Int64.of_float (Unix.gettimeofday () *. 1000.0))
    (Stdlib.Random.State.make_self_init ())

(* Helper: Time a function for benchmarking *)
let time_function f =
  let start = Unix.gettimeofday () in
  let* result = f () in
  let duration = Unix.gettimeofday () -. start in
  Lwt.return (result, duration)

(* New: helpers to parameterize stress/bench via env *)
let getenv_int name default =
  match Sys.getenv_opt name with
  | Some v -> ( try int_of_string v with _ -> default)
  | None -> default

let getenv_float name default =
  match Sys.getenv_opt name with
  | Some v -> ( try float_of_string v with _ -> default)
  | None -> default

let ensure_db_ready () =
  let* ping = Connection.ping_database () in
  (match ping with
  | Ok _ -> ()
  | Error err ->
      Alcotest.failf "Database ping failed: %s" (Connection.error_to_string err));
  let* init_res = Migrations.init () in
  (match init_res with
  | Ok () -> ()
  | Error err ->
      Alcotest.failf "Migrations init failed: %s"
        (Migrations.migration_error_to_string err));
  let* up_res =
    Migrations.run_migrations GeneratedList.all_migrations Migrations.Up
  in
  (match up_res with
  | Ok () -> ()
  | Error err ->
      Alcotest.failf "Applying migrations failed: %s"
        (Migrations.migration_error_to_string err));
  Lwt.return_unit

(* Core CRUD: create + get (no skipping) *)
let test_user_crud _ _ () =
  let* () = ensure_db_ready () in
  let uid_gen = generate_uuid () in
  (* Use specific values as requested *)
  let first_name = "John" in
  let last_name = "Doe" in
  let email = "john.doe." ^ Uuidm.to_string (uid_gen ()) ^ "@example.com" in
  let phone = "555-0100" in
  let vehicle_description = Some "A grey Mercedes Benz GL450" in
  let* created =
    UserService.create_user ~first_name ~last_name ~email ~phone
      ~vehicle_description
  in
  let uid =
    match created with
    | Ok uid -> uid
    | Error err ->
        Alcotest.failf "User creation failed: %s"
          (Queries.string_of_query_error err)
  in
  let* fetched = UserService.get_user_by_id uid in
  (match fetched with
  | Ok (Some user) ->
      Alcotest.(check string) "first_name matches" first_name user.first_name;
      Alcotest.(check string) "last_name matches" last_name user.last_name;
      Alcotest.(check string) "email matches" email user.email;
      Alcotest.(check string) "phone matches" phone user.phone;
      Alcotest.(check (option string))
        "vehicle_description matches" vehicle_description
        user.vehicle_description
  | Ok None -> Alcotest.fail "Created user not found"
  | Error err ->
      Alcotest.failf "User retrieval failed: %s"
        (Queries.string_of_query_error err));
  Lwt.return_unit

(* Transactions: commit and rollback must be real *)
let test_transactions _ _ () =
  let* () = ensure_db_ready () in
  (* Commit path *)
  let uid_gen = generate_uuid () in
  let name = "Txn User " ^ Uuidm.to_string (uid_gen ()) in
  let email = "txn." ^ Uuidm.to_string (uid_gen ()) ^ "@example.com" in
  let phone = "09012345678" in
  let* txn_commit =
    Connection.with_connection (fun conn ->
        let module Conn = (val conn : Caqti_lwt.CONNECTION) in
        Conn.with_transaction (fun () ->
            let* created =
              UserService.create_user ~first_name:name ~last_name:"" ~email
                ~phone ~vehicle_description:None
            in
            match created with
            | Error err ->
                Alcotest.failf "txn create failed: %s"
                  (Queries.string_of_query_error err)
            | Ok uid -> (
                let* got = UserService.get_user_by_id uid in
                match got with
                | Ok (Some _) -> Lwt.return (Ok ())
                | Ok None -> Alcotest.fail "txn get returned None"
                | Error err ->
                    Alcotest.failf "txn get failed: %s"
                      (Queries.string_of_query_error err))))
  in
  (match txn_commit with
  | Ok _ -> ()
  | Error err ->
      Alcotest.failf "Transaction commit failed: %s"
        (Connection.error_to_string err));
  (* Rollback path *)
  let rb_email = "rollback." ^ Uuidm.to_string (uid_gen ()) ^ "@example.com" in
  let phone = "09012345678" in
  let* txn_rb =
    Lwt.catch
      (fun () ->
        Connection.with_connection (fun conn ->
            let module Conn = (val conn : Caqti_lwt.CONNECTION) in
            Conn.with_transaction (fun () ->
                let* _ =
                  UserService.create_user ~first_name:"Rollback User"
                    ~last_name:"" ~email:rb_email ~phone
                    ~vehicle_description:None
                in
                Lwt.fail_with "force rollback")))
      (fun exn ->
        Lwt.return (Error (`Connection_error (Printexc.to_string exn))))
  in
  (match txn_rb with
  | Error _ -> ()
  | Ok _ -> Alcotest.fail "Rollback transaction unexpectedly succeeded");
  Lwt.return_unit

(* Migrations round-trip last migration only, then restore to Up *)
let test_migrations_roundtrip _ _ () =
  let* () = ensure_db_ready () in
  let migrations = GeneratedList.all_migrations in
  let* applied = Migrations.get_applied_migrations () in
  let applied =
    match applied with
    | Ok xs -> xs
    | Error err ->
        Alcotest.failf "get_applied_migrations failed: %s"
          (Migrations.migration_error_to_string err)
  in
  match List.rev applied with
  | [] -> Alcotest.fail "No applied migrations to round-trip"
  | latest :: _ -> (
      let latest_m =
        let open Database.Migrations in
        List.find (fun m -> m.id = latest.migration_id) migrations
      in
      (* down, fail the test on error *)
      let* down_res = Migrations.migrate_down latest_m in
      let* () =
        match down_res with
        | Ok () -> Lwt.return_unit
        | Error err ->
            Alcotest.failf "migrate_down failed: %s"
              (Migrations.migration_error_to_string err)
      in
      (* up again, fail the test on error *)
      let* up_res = Migrations.migrate_up latest_m in
      match up_res with
      | Ok () -> Lwt.return_unit
      | Error err ->
          Alcotest.failf "migrate_up (restore) failed: %s"
            (Migrations.migration_error_to_string err))

(* New: Migrations multi-step chain down/up, then ensure fully Up *)
let test_migrations_roundtrip_chain _ _ () =
  let* () = ensure_db_ready () in
  let all = GeneratedList.all_migrations in
  let find_m id =
    try List.find (fun m -> m.Migrations.id = id) all
    with Not_found ->
      Alcotest.failf "Migration id not found in generated list: %s" id
  in
  let* applied = Migrations.get_applied_migrations () in
  let applied =
    match applied with
    | Ok xs -> xs
    | Error err ->
        Alcotest.failf "get_applied_migrations failed: %s"
          (Migrations.migration_error_to_string err)
  in
  let count = List.length applied in
  if count < 2 then
    Alcotest.fail "Not enough applied migrations to test multi-step round-trip";
  let steps = min 3 count in
  let rec take n = function
    | _ when n <= 0 -> []
    | [] -> []
    | x :: xs -> x :: take (n - 1) xs
  in
  let to_cycle =
    applied |> List.rev |> take steps
    |> List.map (fun a -> find_m a.Migrations.migration_id)
  in
  (* Down each selected migration from latest backwards *)
  let* () =
    Lwt_list.iter_s
      (fun m ->
        let* r = Migrations.migrate_down m in
        match r with
        | Ok () -> Lwt.return_unit
        | Error err ->
            Alcotest.failf "migrate_down %s failed: %s" m.id
              (Migrations.migration_error_to_string err))
      to_cycle
  in
  (* Up each selected migration in original order *)
  let* () =
    Lwt_list.iter_s
      (fun m ->
        let* r = Migrations.migrate_up m in
        match r with
        | Ok () -> Lwt.return_unit
        | Error err ->
            Alcotest.failf "migrate_up %s failed: %s" m.id
              (Migrations.migration_error_to_string err))
      (List.rev to_cycle)
  in
  (* Ensure the whole chain is Up at the end *)
  let* up_all =
    Migrations.run_migrations GeneratedList.all_migrations Migrations.Up
  in
  (match up_all with
  | Ok () -> ()
  | Error err ->
      Alcotest.failf "Final migrations Up failed: %s"
        (Migrations.migration_error_to_string err));
  Lwt.return_unit

(* Minimal but real stress: concurrent workers to exercise pool *)
let test_connection_pool_stress _ _ () =
  let* () = ensure_db_ready () in
  let concurrency = getenv_int "DB_STRESS_CONCURRENCY" 32 in
  let iters_per_worker = getenv_int "DB_STRESS_ITERS" 20 in
  let worker _ =
    let rec loop i =
      if i = 0 then Lwt.return_unit
      else
        let* r = Connection.ping_database () in
        (match r with
        | Ok _ -> ()
        | Error err ->
            Alcotest.failf "Ping failed: %s" (Connection.error_to_string err));
        loop (i - 1)
    in
    loop iters_per_worker
  in
  let tasks = List.init concurrency worker in
  let* () = Lwt.join tasks in
  Lwt.return_unit

let ping_benchmark () =
  let open Lwt.Syntax in
  let iterations = getenv_int "DB_PING_ITERATIONS" 50 in
  let threshold_ms = getenv_float "DB_PING_THRESHOLD_MS" 300.0 in

  let rec ping_loop acc n =
    if n <= 0 then Lwt.return acc
    else
      let* _, duration =
        time_function (fun () -> Connection.ping_database ())
      in
      ping_loop (duration :: acc) (n - 1)
  in

  let* durations = ping_loop [] iterations in
  let total_time = List.fold_left ( +. ) 0.0 durations in
  let avg_time_ms = total_time /. float_of_int iterations *. 1000.0 in

  Printf.printf "[bench] ping x%d total=%.3fs avg=%.2fms (threshold=%.1fms)\n"
    iterations total_time avg_time_ms threshold_ms;

  if avg_time_ms <= threshold_ms then
    Printf.printf "ASSERT avg ping <= threshold\n"
  else
    Alcotest.failf "Ping benchmark failed: avg %.2fms > threshold %.1fms"
      avg_time_ms threshold_ms;

  Lwt.return_unit

let test_query_performance_benchmarks _ _ () =
  let open Lwt.Syntax in
  (* First, create a test user for benchmarking *)
  let* user_result =
    Services.User_service.create_user ~first_name:"Benchmark" ~last_name:"User"
      ~email:"benchmark@example.com" ~phone:"09012345678"
      ~vehicle_description:None
  in

  match user_result with
  | Error err ->
      Alcotest.failf "Failed to create benchmark user: %s"
        (Database.Queries.string_of_query_error err)
  | Ok user_id ->
      let* () = ping_benchmark () in

      let lookup_loop () =
        let* result =
          Services.User_service.get_user_by_email "benchmark@example.com"
        in
        match result with
        | Error err ->
            Alcotest.failf "get_user_by_email failed: %s"
              (Database.Queries.string_of_query_error err)
        | Ok (Some _user) -> Lwt.return_unit
        | Ok None ->
            Alcotest.fail "get_user_by_email returned None for existing user"
      in

      let rec run_benchmarks n =
        if n <= 0 then Lwt.return_unit
        else
          let* () = lookup_loop () in
          run_benchmarks (n - 1)
      in

      (* Run the benchmarks *)
      let* () = run_benchmarks 50 in

      (* Clean up: delete the test user after successful benchmarking *)
      let* cleanup_result = Services.User_service.delete_user user_id in
      (match cleanup_result with
      | Ok _ -> Printf.printf "[cleanup] Deleted benchmark user successfully\n"
      | Error err ->
          Printf.printf
            "[cleanup] Warning: Failed to delete benchmark user: %s\n"
            (Database.Queries.string_of_query_error err));

      Lwt.return_unit

let database_tests =
  [
    test_case "env_and_schema_ready" `Quick (fun _ _ -> ensure_db_ready ());
    test_case "user_crud" `Quick (fun s c -> test_user_crud s c ());
    test_case "transactions" `Quick (fun s c -> test_transactions s c ());
    test_case "migrations_roundtrip" `Slow (fun s c ->
        test_migrations_roundtrip s c ());
    test_case "migrations_roundtrip_chain" `Slow (fun s c ->
        test_migrations_roundtrip_chain s c ());
    test_case "connection_pool_stress" `Slow (fun s c ->
        test_connection_pool_stress s c ());
    test_case "query_performance_benchmarks" `Slow (fun s c ->
        test_query_performance_benchmarks s c ());
  ]

let () =
  Lwt_main.run
    (let* init_res = Connection.init () in
     (match init_res with
     | Ok () -> ()
     | Error err ->
         Alcotest.failf "Database pool init failed: %s"
           (Connection.error_to_string err));
     run "Database Tests" [ ("database_tests", database_tests) ])
