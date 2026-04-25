open Lwt.Syntax

let extract_request_attrs request =
  let method_str = Dream.method_to_string (Dream.method_ request) in
  let path = Dream.target request in
  let client_ip = Dream.client request in
  let user_agent =
    Option.value (Dream.header request "User-Agent") ~default:"unknown"
  in
  [
    ("http.method", `String method_str);
    ("http.target", `String path);
    ("http.client_ip", `String client_ip);
    ("http.user_agent", `String user_agent);
  ]

let extract_response_attrs response =
  let status_code = Dream.status response |> Dream.status_to_int in
  [ ("http.status_code", `Int status_code) ]

let trace_middleware inner_handler request =
  if not (Telemetry.is_initialized ()) then inner_handler request
  else
    let method_str = Dream.method_to_string (Dream.method_ request) in
    let path = Dream.target request in
    let span_name = Printf.sprintf "HTTP %s %s" method_str path in

    let request_attrs = extract_request_attrs request in
    let start_time = Unix.gettimeofday () in

    Telemetry.with_span ~name:span_name ~attrs:request_attrs (fun () ->
        let* response =
          Lwt.catch
            (fun () -> inner_handler request)
            (fun exn ->
              let error_attrs =
                [
                  ("error", `Bool true);
                  ("error.type", `String (Printexc.to_string exn));
                ]
              in
              Telemetry.log_event ~name:"http.server.error" ~attrs:error_attrs
                ();
              Lwt.fail exn)
        in

        let duration = (Unix.gettimeofday () -. start_time) *. 1000.0 in
        let response_attrs = extract_response_attrs response in
        let final_attrs =
          response_attrs @ [ ("http.duration_ms", `Float duration) ]
        in

        List.iter
          (fun (k, v) ->
            Telemetry.log_event ~name:"http.response.attr" ~attrs:[ (k, v) ] ())
          final_attrs;

        Lwt.return response)

let telemetry_middleware handler = handler |> trace_middleware
