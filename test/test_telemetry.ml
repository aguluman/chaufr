(** Test log levels *)
let test_log_levels () =
  let config = Config.Telemetry.load_exn () in
  Lwt_main.run (Config.Telemetry.initialize_async config);
  
  let src = Config.Telemetry.src_of_string "test" in
  
  Config.Telemetry.Log.debug src (fun m -> m "Debug message");
  Config.Telemetry.Log.info src (fun m -> m "Info message");
  Config.Telemetry.Log.warn src (fun m -> m "Warning message");
  Config.Telemetry.Log.error src (fun m -> m "Error message");
  
  print_endline "✓ Log levels test passed"

(** Test trace context *)
let test_trace_context () =
  let src = Config.Telemetry.src_of_string "test.trace" in
  
  Config.Telemetry.Log.info_with_trace "trace-123" "span-456" src "Message with trace context";
  
  print_endline "✓ Trace context test passed"

(** Test tracing with spans *)
let test_tracing () =
  let open Lwt.Syntax in
  Lwt_main.run (
    let* result = Config.Telemetry.Trace.with_span 
      ~name:"test_operation"
      ~attributes:[("test.attr", "value")]
      (fun () -> 
        Config.Telemetry.Trace.add_event ~name:"processing" ~attributes:[("step", "1")] ();
        Config.Telemetry.Trace.set_attribute ~key:"test.status" ~value:"success" ();
        Lwt.return "completed"
      )
    in
    assert (result = "completed");
    Lwt.return_unit
  );
  print_endline "✓ Tracing test passed"

(** Test metrics *)
let test_metrics () =
  let counter = Config.Telemetry.Metrics.create_counter 
    ~name:"test.counter" 
    ~description:"Test counter" () in
  
  Config.Telemetry.Metrics.counter_add counter ~value:1.0 ~attributes:[("env", "test")];
  Config.Telemetry.Metrics.counter_add counter ~value:5.0 ~attributes:[("env", "test")];
  
  let histogram = Config.Telemetry.Metrics.create_histogram
    ~name:"test.histogram"
    ~description:"Test histogram"
    ~boundaries:[0.1; 0.5; 1.0; 5.0] () in
  
  Config.Telemetry.Metrics.histogram_record histogram ~value:0.25 ~attributes:[("operation", "test")];
  Config.Telemetry.Metrics.histogram_record histogram ~value:1.5 ~attributes:[("operation", "test")];
  
  let gauge = Config.Telemetry.Metrics.create_gauge
    ~name:"test.gauge"
    ~description:"Test gauge" () in
  
  Config.Telemetry.Metrics.gauge_set gauge ~value:42.0 ~attributes:[("type", "test")];
  
  print_endline "✓ Metrics test passed"

(** Test database instrumentation *)
let test_database_tracing () =
  let open Lwt.Syntax in
  Lwt_main.run (
    let* _result = Config.Telemetry.Database.with_query_span
      ~query:"SELECT * FROM users WHERE id = ?"
      ~attributes:[("db.system", "postgresql"); ("db.name", "chaufr")]
      (fun () -> Lwt.return ["user1"; "user2"])
    in
    Lwt.return_unit
  );
  print_endline "✓ Database tracing test passed"

(** Test exception recording *)
let test_exception_recording () =
  let test_exn = Failure "Test exception" in
  Config.Telemetry.Trace.record_exception test_exn;
  print_endline "✓ Exception recording test passed"

let () =
  print_endline "Running telemetry tests...\n";
  test_log_levels ();
  test_trace_context ();
  test_tracing ();
  test_metrics ();
  test_database_tracing ();
  test_exception_recording ();
  print_endline "\n✅ All telemetry tests passed!"