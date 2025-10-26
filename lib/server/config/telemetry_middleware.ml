(** Dream middleware for OpenTelemetry integration *)

open Lwt.Syntax

(** Extract request attributes for tracing *)
let extract_request_attrs request =
  let method_str = Dream.method_to_string (Dream.method_ request) in
  let path = Dream.target request in
  let client_ip = Dream.client request in
  let user_agent =
    Dream.header request "User-Agent" |> Option.value ~default:"unknown"
  in

  [
    ("http.method", `String method_str);
    ("http.target", `String path);
    ("http.route", `String path);
    ("http.client_ip", `String client_ip);
    ("http.user_agent", `String user_agent);
    ("http.scheme", `String "http");
  ]

(** Extract response attributes for tracing *)
let extract_response_attrs response =
  let status_code = Dream.status response |> Dream.status_to_int in
  [
    ("http.status_code", `Int status_code);
    ( "http.status_text",
      `String (Dream.status response |> Dream.status_to_string) );
  ]

(** OpenTelemetry tracing middleware for Dream *)
let trace_middleware inner_handler request =
  if not (Telemetry.is_initialized ()) then inner_handler request
  else
    let method_str = Dream.method_to_string (Dream.method_ request) in
    let path = Dream.target request in
    let span_name = Printf.sprintf "%s %s" method_str path in

    let request_attrs = extract_request_attrs request in
    let start_time = Unix.gettimeofday () in

    Telemetry.with_span ~name:span_name ~attrs:request_attrs (fun () ->
        let* response =
          Lwt.catch
            (fun () -> inner_handler request)
            (fun exn ->
              (* Log the exception and re-raise *)
              let error_attrs =
                [
                  ("error", `Bool true);
                  ("error.type", `String (Printexc.to_string exn));
                  ("error.message", `String (Printexc.to_string exn));
                ]
              in
              Telemetry.log_event ~name:"http.server.error" ~attrs:error_attrs
                ();
              Lwt.fail exn)
        in

        (* Add response attributes *)
        let duration = (Unix.gettimeofday () -. start_time) *. 1000.0 in
        let response_attrs = extract_response_attrs response in
        let final_attrs =
          response_attrs @ [ ("http.duration_ms", `Float duration) ]
        in

        List.iter
          (fun (k, v) ->
            Telemetry.log_event ~name:"http.server.response.attribute"
              ~attrs:[ (k, v) ]
              ())
          final_attrs;

        Lwt.return response)

(** Logging middleware that captures Dream logs for OpenTelemetry *)
let logger_middleware inner_handler request =
  let method_str = Dream.method_to_string (Dream.method_ request) in
  let path = Dream.target request in
  let client = Dream.client request in
  let start_time = Unix.gettimeofday () in

  (* Log request start *)
  let request_attrs =
    [
      ("log.level", `String "INFO");
      ("http.method", `String method_str);
      ("http.target", `String path);
      ("http.client_ip", `String client);
      ("event.type", `String "http.request.start");
    ]
  in
  Telemetry.log_event ~name:"http.request.received" ~attrs:request_attrs ();

  let* response = inner_handler request in

  (* Log request completion *)
  let duration = (Unix.gettimeofday () -. start_time) *. 1000000.0 in
  (* microseconds *)
  let status = Dream.status response |> Dream.status_to_int in
  let completion_attrs =
    [
      ("log.level", `String "INFO");
      ("http.method", `String method_str);
      ("http.target", `String path);
      ("http.status_code", `Int status);
      ("http.duration_us", `Float duration);
      ("event.type", `String "http.request.complete");
    ]
  in
  Telemetry.log_event ~name:"http.request.completed" ~attrs:completion_attrs ();

  Lwt.return response

(** Combined middleware that integrates OpenTelemetry with Dream's logger *)
let telemetry_middleware handler =
  handler |> trace_middleware |> logger_middleware

(** Initialize telemetry for the application *)
let initialize_telemetry () =
  let* result = Telemetry.initialize () in
  match result with
  | Ok () ->
      Printf.printf
        "[Telemetry Middleware] OpenTelemetry middleware initialized\n";
      Lwt.return_ok ()
  | Error err ->
      Printf.printf
        "[Telemetry Middleware] Failed to initialize OpenTelemetry: %s\n"
        (match err with
        | _ -> "Unknown error");
      Lwt.return_error err

(** Shutdown telemetry gracefully *)
let shutdown_telemetry () = Telemetry.shutdown ()
