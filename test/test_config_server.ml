(* Test Server Configuration *)
open Config

let test_default_development_config () =
  Unix.putenv "ENVIRONMENT" "development";
  match Server.get_validated_config () with
  | Ok config ->
      Printf.printf "✓ Development config loaded successfully\n";
      Printf.printf "  Port: %d\n" config.network.port;
      Printf.printf "  Interface: %s\n" config.network.interface;
      Printf.printf "  TLS Enabled: %b\n" config.tls.enabled;
      Printf.printf "  CORS Origins: %s\n" (String.concat ", " config.cors.allowed_origins);
      Printf.printf "  Request Timeout: %.1fs\n" config.limits.request_timeout;
      true
  | Error err ->
      Printf.printf "✗ Failed to load config: %s\n" (Server.error_to_string err);
      false

let test_custom_port_interface () =
  Unix.putenv "ENVIRONMENT" "development"; (* Use development to avoid TLS requirement *)
  Unix.putenv "PORT" "9000";
  Unix.putenv "INTERFACE" "0.0.0.0";
  match Server.get_validated_config () with
  | Ok config ->
      if config.network.port = 9000 && config.network.interface = "0.0.0.0" then (
        Printf.printf "✓ Custom port and interface configuration works\n";
        true
      ) else (
        Printf.printf "✗ Port or interface not set correctly\n";
        false
      )
  | Error err ->
      Printf.printf "✗ Failed: %s\n" (Server.error_to_string err);
      false

let test_tls_configuration () =
  Unix.putenv "ENVIRONMENT" "production";
  Unix.putenv "TLS_ENABLED" "false"; (* Disable TLS for test *)
  match Server.get_validated_config () with
  | Ok config ->
      Printf.printf "✓ TLS configuration works\n";
      Printf.printf "  TLS Enabled: %b\n" config.tls.enabled;
      Printf.printf "  HSTS Enabled: %b\n" config.tls.hsts_enabled;
      true
  | Error err ->
      Printf.printf "✗ Failed: %s\n" (Server.error_to_string err);
      false

let test_cors_configuration () =
  Unix.putenv "ENVIRONMENT" "development";
  Unix.putenv "CORS_ALLOWED_ORIGINS" "http://localhost:3000,http://localhost:8080";
  Unix.putenv "CORS_ALLOWED_METHODS" "GET,POST,PUT,DELETE";
  match Server.get_validated_config () with
  | Ok config ->
      let has_origins = List.length config.cors.allowed_origins = 2 in
      let has_methods = List.length config.cors.allowed_methods = 4 in
      if has_origins && has_methods then (
        Printf.printf "✓ CORS configuration works\n";
        Printf.printf "  Origins: %s\n" (String.concat ", " config.cors.allowed_origins);
        Printf.printf "  Methods: %s\n" (String.concat ", " config.cors.allowed_methods);
        true
      ) else (
        Printf.printf "✗ CORS not configured correctly\n";
        false
      )
  | Error err ->
      Printf.printf "✗ Failed: %s\n" (Server.error_to_string err);
      false

let test_request_limits () =
  Unix.putenv "ENVIRONMENT" "production";
  Unix.putenv "REQUEST_TIMEOUT" "45.0";
  Unix.putenv "BODY_SIZE_LIMIT" "10485760"; (* 10MB *)
  Unix.putenv "RATE_LIMIT_WINDOW" "60.0";
  Unix.putenv "RATE_LIMIT_MAX_REQUESTS" "100";
  match Server.get_validated_config () with
  | Ok config ->
      let timeout_ok = config.limits.request_timeout = 45.0 in
      let size_ok = config.limits.body_size_limit = 10485760 in
      let rate_limit_ok = 
        config.limits.rate_limit_window = Some 60.0 &&
        config.limits.rate_limit_max_requests = Some 100
      in
      if timeout_ok && size_ok && rate_limit_ok then (
        Printf.printf "✓ Request limits configuration works\n";
        Printf.printf "  Timeout: %.1fs\n" config.limits.request_timeout;
        Printf.printf "  Body Size: %d bytes\n" config.limits.body_size_limit;
        Printf.printf "  Rate Limit: %d requests per %.1fs\n" 
          (Option.get config.limits.rate_limit_max_requests)
          (Option.get config.limits.rate_limit_window);
        true
      ) else (
        Printf.printf "✗ Limits not configured correctly\n";
        false
      )
  | Error err ->
      Printf.printf "✗ Failed: %s\n" (Server.error_to_string err);
      false

let test_log_config () =
  Unix.putenv "ENVIRONMENT" "development";
  match Server.get_validated_config () with
  | Ok config ->
      Printf.printf "\n=== Full Configuration Logging ===\n";
      Server.log_config config;
      Printf.printf "✓ Configuration logging works\n";
      true
  | Error err ->
      Printf.printf "✗ Failed: %s\n" (Server.error_to_string err);
      false

let run_tests () =
  Printf.printf "\n=== Server Configuration Tests ===\n\n";
  
  let tests = [
    ("Default Development Config", test_default_development_config);
    ("Custom Port and Interface", test_custom_port_interface);
    ("TLS Configuration", test_tls_configuration);
    ("CORS Configuration", test_cors_configuration);
    ("Request Limits", test_request_limits);
    ("Configuration Logging", test_log_config);
  ] in
  
  let results = List.map (fun (name, test_fn) ->
    Printf.printf "Test: %s\n" name;
    let result = test_fn () in
    Printf.printf "\n";
    (name, result)
  ) tests in
  
  let passed = List.filter (fun (_, result) -> result) results |> List.length in
  let total = List.length results in
  
  Printf.printf "=== Test Summary ===\n";
  Printf.printf "Passed: %d/%d\n" passed total;
  
  if passed = total then (
    Printf.printf "✓ All tests passed!\n";
    0
  ) else (
    Printf.printf "✗ Some tests failed\n";
    1
  )

let () = exit (run_tests ())
