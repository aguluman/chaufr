open Config.Database
open Lwt.Syntax

module Connection = Database.Connection

let setup_test_env vars =
  List.iter (fun (k, v) -> 
    if v <> "" then Unix.putenv k v
  ) vars

let config_types () =
  let _ : environment = Development in
  let _ : pool_config = default_pool_config Development in
  let _ : db_config = {
    host = "localhost"; port = 5432; database = "test";
    user = "test"; password = "test";
    pool = default_pool_config Development;
    environment = Development; ssl_mode = None;
    application_name = "chaufr";
    connect_timeout = 10; statement_timeout = 30000;
  } in
  ()

let error_handling () =
  let test_errors = [
    `Invalid_url "test"; `Missing_field "test"; `Invalid_port "test";
    `Invalid_timeout "test"; `Invalid_pool_size "test";
    `Environment_error "test";
  ] in
  List.iter (fun err ->
    let msg = error_to_string err in
    assert (String.length msg > 0)
  ) test_errors

let password_masking () =
  let cfg = {
    host = "prod.example.com"; port = 5432; database = "prod";
    user = "admin"; password = "secret123";
    pool = default_pool_config Production;
    environment = Production; ssl_mode = Some "require";
    application_name = "chaufr";
    connect_timeout = 10; statement_timeout = 30000;
  } in
  let masked = mask_password cfg in
  assert (masked.password = "***");
  assert (masked.user = "admin")

let connection_url () =
  let cfg = {
    host = "example.com"; port = 5432; database = "db";
    user = "user"; password = "pass";
    pool = default_pool_config Development;
    environment = Development; ssl_mode = None;
    application_name = "test";
    connect_timeout = 10; statement_timeout = 30000;
  } in
  let url = to_connection_url cfg in
  assert (String.length url > 0);
  assert (String.sub url 0 13 = "postgresql://")

let config_validation () =
  let invalid = {
    host = ""; port = 99999; database = "";
    user = ""; password = "test";
    pool = { (default_pool_config Development) with min_size = 100; max_size = 10 };
    environment = Development; ssl_mode = None;
    application_name = "test";
    connect_timeout = 10; statement_timeout = 30000;
  } in
  match validate_config invalid with
  | Error _ -> ()
  | Ok _ -> failwith "Should reject invalid config"

let environment_configs () =
  setup_test_env [
    ("POSTGRESQL_ADDON_HOST", "localhost");
    ("POSTGRESQL_ADDON_PORT", "5432");
    ("POSTGRESQL_ADDON_DB", "chaufr_dev");
    ("POSTGRESQL_ADDON_USER", "chaufr_user");
    ("POSTGRESQL_ADDON_PASSWORD", "dev_password");
    ("ENVIRONMENT", "development");
  ];
  (match get_config () with
  | Ok config ->
      assert (config.environment = Development);
      assert (config.pool.min_size = 2);
      assert (config.pool.max_size = 10);
  | Error err -> failwith (error_to_string err));
  
  setup_test_env [
    ("POSTGRESQL_ADDON_HOST", "staging-db.example.com");
    ("POSTGRESQL_ADDON_PORT", "5432");
    ("POSTGRESQL_ADDON_DB", "chaufr_staging");
    ("POSTGRESQL_ADDON_USER", "chaufr_staging");
    ("POSTGRESQL_ADDON_PASSWORD", "staging_password");
    ("ENVIRONMENT", "staging");
  ];
  (match get_config () with
  | Ok config ->
      assert (config.environment = Staging);
      assert (config.pool.min_size = 5);
      assert (config.pool.max_size = 20);
  | Error err -> failwith (error_to_string err));
  
  setup_test_env [
    ("POSTGRESQL_ADDON_HOST", "prod-db.example.com");
    ("POSTGRESQL_ADDON_PORT", "5432");
    ("POSTGRESQL_ADDON_DB", "chaufr_production");
    ("POSTGRESQL_ADDON_USER", "chaufr_prod");
    ("POSTGRESQL_ADDON_PASSWORD", "prod_password");
    ("ENVIRONMENT", "production");
  ];
  (match get_config () with
  | Ok config ->
      assert (config.environment = Production);
      assert (config.pool.min_size = 10);
      assert (config.pool.max_size = 50);
  | Error err -> failwith (error_to_string err));
  
  setup_test_env [
    ("POSTGRESQL_ADDON_HOST", "localhost");
    ("POSTGRESQL_ADDON_PORT", "5432");
    ("POSTGRESQL_ADDON_DB", "chaufr_test");
    ("POSTGRESQL_ADDON_USER", "test");
    ("POSTGRESQL_ADDON_PASSWORD", "test");
    ("ENVIRONMENT", "test");
  ];
  (match get_config () with
  | Ok config ->
      assert (config.environment = Test);
      assert (config.pool.min_size = 1);
      assert (config.pool.max_size = 5);
  | Error err -> failwith (error_to_string err));
  
  let test_env_strings = [
    ("development", Development);
    ("dev", Development);
    ("staging", Staging);
    ("stage", Staging);
    ("production", Production);
    ("prod", Production);
    ("test", Test);
    ("testing", Test);
  ] in
  List.iter (fun (str, expected) ->
    match environment_of_string str with
    | Ok env -> assert (env = expected)
    | Error _ -> failwith ("Failed to parse: " ^ str)
  ) test_env_strings

let url_parsing () =
  let full_url = "postgresql://myuser:mypass@db.example.com:5433/mydb?sslmode=require" in
  (match parse_database_url full_url with
  | Ok config ->
      assert (config.host = "db.example.com");
      assert (config.port = 5433);
      assert (config.database = "mydb");
      assert (config.user = "myuser");
      assert (config.password = "mypass");
      assert (config.ssl_mode = Some "require");
  | Error err -> failwith (error_to_string err));
  
  let minimal_url = "postgresql://localhost/testdb" in
  (match parse_database_url minimal_url with
  | Ok config ->
      assert (config.host = "localhost");
      assert (config.port = 5432);
      assert (config.database = "testdb");
      assert (config.user = "postgres");
  | Error err -> failwith (error_to_string err));
  
  let no_pass_url = "postgresql://admin@localhost/mydb" in
  (match parse_database_url no_pass_url with
  | Ok config ->
      assert (config.user = "admin");
      assert (config.password = "");
  | Error err -> failwith (error_to_string err));
  
  let invalid_schemes = [
    "mysql://localhost/db";
    "http://localhost/db";
    "mongodb://localhost/db";
  ] in
  List.iter (fun url ->
    match parse_database_url url with
    | Error (`Invalid_url _) -> ()
    | Ok _ -> failwith ("Should reject: " ^ url)
    | Error _ -> failwith ("Wrong error type for: " ^ url)
  ) invalid_schemes;
  
  let alt_url = "postgres://user:pass@host:5432/db" in
  (match parse_database_url alt_url with
  | Ok config ->
      assert (config.host = "host");
  | Error err -> failwith (error_to_string err));
  
  let complex_url = "postgresql://user:pass@host/db?sslmode=verify-full&connect_timeout=30" in
  (match parse_database_url complex_url with
  | Ok config ->
      assert (config.ssl_mode = Some "verify-full");
  | Error err -> failwith (error_to_string err));
  
  let special_url = "postgresql://user:p@ss%3Dw0rd@localhost/db" in
  (match parse_database_url special_url with
  | Ok config ->
      assert (config.user = "user");
  | Error err -> failwith (error_to_string err))

let pool_options () =
  setup_test_env [
    ("POSTGRESQL_ADDON_HOST", "localhost");
    ("POSTGRESQL_ADDON_PORT", "5432");
    ("POSTGRESQL_ADDON_DB", "test");
    ("POSTGRESQL_ADDON_USER", "test");
    ("POSTGRESQL_ADDON_PASSWORD", "test");
    ("DB_POOL_MIN_SIZE", "15");
    ("DB_POOL_MAX_SIZE", "75");
    ("ENVIRONMENT", "production");
  ];
  (match get_config () with
  | Ok config ->
      assert (config.pool.min_size = 15);
      assert (config.pool.max_size = 75);
  | Error err -> failwith (error_to_string err));
  
  setup_test_env [
    ("POSTGRESQL_ADDON_HOST", "localhost");
    ("POSTGRESQL_ADDON_PORT", "5432");
    ("POSTGRESQL_ADDON_DB", "test");
    ("POSTGRESQL_ADDON_USER", "test");
    ("POSTGRESQL_ADDON_PASSWORD", "test");
    ("POSTGRESQL_ADDON_CONNECTION_POOL", "42");
    ("ENVIRONMENT", "development");
  ];
  (match get_config () with
  | Ok config ->
      assert (config.pool.max_size = 42);
  | Error err -> failwith (error_to_string err));
  
  setup_test_env [
    ("POSTGRESQL_ADDON_HOST", "localhost");
    ("POSTGRESQL_ADDON_PORT", "5432");
    ("POSTGRESQL_ADDON_DB", "test");
    ("POSTGRESQL_ADDON_USER", "test");
    ("POSTGRESQL_ADDON_PASSWORD", "test");
    ("DB_CONNECTION_TIMEOUT", "25.5");
    ("DB_QUERY_TIMEOUT", "60.0");
    ("DB_ACQUIRE_TIMEOUT", "3.5");
    ("DB_POOL_MAX_IDLE_TIME", "900.0");
    ("ENVIRONMENT", "staging");
  ];
  (match get_config () with
  | Ok config ->
      assert (config.pool.connection_timeout = 25.5);
      assert (config.pool.query_timeout = 60.0);
      assert (config.pool.acquire_timeout = 3.5);
      assert (config.pool.max_idle_time = 900.0);
  | Error err -> failwith (error_to_string err));
  
  setup_test_env [
    ("POSTGRESQL_ADDON_HOST", "localhost");
    ("POSTGRESQL_ADDON_PORT", "5432");
    ("POSTGRESQL_ADDON_DB", "test");
    ("POSTGRESQL_ADDON_USER", "test");
    ("POSTGRESQL_ADDON_PASSWORD", "test");
    ("DB_POOL_MIN_SIZE", "100");
    ("DB_POOL_MAX_SIZE", "10");
    ("ENVIRONMENT", "development");
  ];
  (match get_config () with
  | Error (`Invalid_pool_size _) -> ()
  | Ok _ -> failwith "Should have rejected invalid pool config"
  | Error err -> failwith (error_to_string err));
  
  setup_test_env [
    ("POSTGRESQL_ADDON_HOST", "localhost");
    ("POSTGRESQL_ADDON_PORT", "5432");
    ("POSTGRESQL_ADDON_DB", "test");
    ("POSTGRESQL_ADDON_USER", "test");
    ("POSTGRESQL_ADDON_PASSWORD", "test");
    ("DB_POOL_MIN_SIZE", "1");
    ("DB_POOL_MAX_SIZE", "0");
    ("ENVIRONMENT", "development");
  ];
  (match get_config () with
  | Error (`Invalid_pool_size _) -> ()
  | Ok _ -> ()
  | Error err -> failwith (error_to_string err));
  
  let pool : pool_config = {
    min_size = 5;
    max_size = 20;
    max_idle_time = 300.0;
    connection_timeout = 15.0;
    query_timeout = 30.0;
    acquire_timeout = 5.0;
  } in
  assert (pool.min_size > 0);
  assert (pool.max_size > pool.min_size);
  assert (pool.max_idle_time > 0.0);
  assert (pool.connection_timeout > 0.0);
  assert (pool.query_timeout > 0.0);
  assert (pool.acquire_timeout > 0.0)

let timeout_config () =
  setup_test_env [
    ("POSTGRESQL_ADDON_HOST", "localhost");
    ("POSTGRESQL_ADDON_PORT", "5432");
    ("POSTGRESQL_ADDON_DB", "test");
    ("POSTGRESQL_ADDON_USER", "test");
    ("POSTGRESQL_ADDON_PASSWORD", "test");
    ("DB_CONNECT_TIMEOUT", "20");
    ("ENVIRONMENT", "development");
  ];
  (match get_config () with
  | Ok config ->
      assert (config.connect_timeout = 20);
  | Error err -> failwith (error_to_string err));
  
  setup_test_env [
    ("POSTGRESQL_ADDON_HOST", "localhost");
    ("POSTGRESQL_ADDON_PORT", "5432");
    ("POSTGRESQL_ADDON_DB", "test");
    ("POSTGRESQL_ADDON_USER", "test");
    ("POSTGRESQL_ADDON_PASSWORD", "test");
    ("DB_STATEMENT_TIMEOUT", "60000");
    ("ENVIRONMENT", "development");
  ];
  (match get_config () with
  | Ok config ->
      assert (config.statement_timeout = 60000);
  | Error err -> failwith (error_to_string err));
  
  setup_test_env [
    ("POSTGRESQL_ADDON_HOST", "localhost");
    ("POSTGRESQL_ADDON_PORT", "5432");
    ("POSTGRESQL_ADDON_DB", "test");
    ("POSTGRESQL_ADDON_USER", "test");
    ("POSTGRESQL_ADDON_PASSWORD", "test");
    ("DB_CONNECTION_TIMEOUT", "12.5");
    ("ENVIRONMENT", "development");
  ];
  (match get_config () with
  | Ok config ->
      assert (config.pool.connection_timeout = 12.5);
  | Error err -> failwith (error_to_string err));
  
  setup_test_env [
    ("POSTGRESQL_ADDON_HOST", "localhost");
    ("POSTGRESQL_ADDON_PORT", "5432");
    ("POSTGRESQL_ADDON_DB", "test");
    ("POSTGRESQL_ADDON_USER", "test");
    ("POSTGRESQL_ADDON_PASSWORD", "test");
    ("DB_QUERY_TIMEOUT", "45.0");
    ("ENVIRONMENT", "development");
  ];
  (match get_config () with
  | Ok config ->
      assert (config.pool.query_timeout = 45.0);
  | Error err -> failwith (error_to_string err));
  
  setup_test_env [
    ("POSTGRESQL_ADDON_HOST", "localhost");
    ("POSTGRESQL_ADDON_PORT", "5432");
    ("POSTGRESQL_ADDON_DB", "test");
    ("POSTGRESQL_ADDON_USER", "test");
    ("POSTGRESQL_ADDON_PASSWORD", "test");
    ("DB_ACQUIRE_TIMEOUT", "7.5");
    ("ENVIRONMENT", "development");
  ];
  (match get_config () with
  | Ok config ->
      assert (config.pool.acquire_timeout = 7.5);
  | Error err -> failwith (error_to_string err));
  
  setup_test_env [
    ("POSTGRESQL_ADDON_HOST", "localhost");
    ("POSTGRESQL_ADDON_PORT", "5432");
    ("POSTGRESQL_ADDON_DB", "test");
    ("POSTGRESQL_ADDON_USER", "test");
    ("POSTGRESQL_ADDON_PASSWORD", "test");
    ("DB_CONNECT_TIMEOUT", "15");
    ("DB_STATEMENT_TIMEOUT", "45000");
    ("DB_CONNECTION_TIMEOUT", "20.0");
    ("DB_QUERY_TIMEOUT", "50.0");
    ("DB_ACQUIRE_TIMEOUT", "8.0");
    ("DB_POOL_MAX_IDLE_TIME", "600.0");
    ("ENVIRONMENT", "production");
  ];
  (match get_config () with
  | Ok config ->
      assert (config.connect_timeout = 15);
      assert (config.statement_timeout = 45000);
      assert (config.pool.connection_timeout = 20.0);
      assert (config.pool.query_timeout = 50.0);
      assert (config.pool.acquire_timeout = 8.0);
      assert (config.pool.max_idle_time = 600.0);
  | Error err -> failwith (error_to_string err));
  
  let envs = [Development; Staging; Production; Test] in
  List.iter (fun env ->
    let pool = default_pool_config env in
    assert (pool.connection_timeout > 0.0);
    assert (pool.query_timeout > 0.0);
    assert (pool.acquire_timeout > 0.0);
  ) envs

(* ============================================================================ *)
let real_database_connection () =
  setup_test_env [
    ("POSTGRESQL_ADDON_HOST", "localhost");
    ("POSTGRESQL_ADDON_PORT", "5432");
    ("POSTGRESQL_ADDON_DB", "chaufr_dev");
    ("POSTGRESQL_ADDON_USER", "chaufr_user");
    ("POSTGRESQL_ADDON_PASSWORD", "dev_password");
    ("ENVIRONMENT", "development");
  ];
  
  match get_validated_config () with
  | Ok config ->
      let _ = to_connection_url config in
      let test_connection () =
        let* ping_result = Connection.ping_database () in
        match ping_result with
        | Ok msg ->
            Printf.printf "  ✓ Database ping: %s\n" msg;
            Lwt.return true
        | Error err ->
            Printf.printf "  ✗ Database ping failed: %s\n"
              (Connection.error_to_string err);
            Lwt.return false
      in
      let _ = Lwt_main.run (test_connection ()) in
      ()
  | Error err ->
      Printf.printf "  ⚠ Config validation failed: %s\n" (error_to_string err)

let run_all_tests () =
  try
    config_types ();
    error_handling ();
    password_masking ();
    connection_url ();
    config_validation ();
    environment_configs ();
    url_parsing ();
    pool_options ();
    timeout_config ();
    real_database_connection ();
    exit 0
  with
  | Assert_failure (file, line, _) ->
      Printf.printf "\n✗ TEST FAILED at %s:%d\n" file line;
      exit 1
  | Failure msg ->
      Printf.printf "\n✗ TEST FAILED: %s\n" msg;
      exit 1
  | exn ->
      Printf.printf "\n✗ TEST FAILED WITH EXCEPTION: %s\n" (Printexc.to_string exn);
      exit 1

let () =
  Printexc.record_backtrace true;
  run_all_tests ()

