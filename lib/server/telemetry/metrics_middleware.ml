(** Metrics Middleware for Dream *)
(** Wraps Dream request handlers to automatically collect HTTP metrics *)

(** Normalize path to prevent cardinality explosion *)
let normalize_path path =
  (* Simple normalization: replace numeric segments with :id *)
  let segments = String.split_on_char '/' path in
  let normalized_segments = List.map (fun seg ->
    match seg with
    | "" -> ""
    | s when String.length s > 0 && 
             String.for_all (fun c -> c >= '0' && c <= '9') s -> ":id"
    | s when String.length s = 36 && 
             String.contains s '-' -> ":uuid"  (* UUID detection *)
    | s -> s
  ) segments in
  String.concat "/" normalized_segments

(** Get response body size asynchronously *)
let get_response_size_async response =
  let open Lwt.Syntax in
  Lwt.catch
    (fun () ->
      let* body = Dream.body response in
      Lwt.return (String.length body))
    (fun _ ->
      (* If body cannot be read, return 0 *)
      Lwt.return 0)

(** Middleware that tracks HTTP request metrics *)
let middleware inner_handler request =
  let open Lwt.Syntax in
  
  (* Record request start *)
  Http_metrics.increment_active ();
  let start_time = Unix.gettimeofday () in
  
  (* Process request and ensure cleanup happens *)
  Lwt.finalize
    (fun () ->
      Lwt.catch
        (fun () ->
          let* response = inner_handler request in
          
          (* Calculate duration *)
          let end_time = Unix.gettimeofday () in
          let duration = end_time -. start_time in
          
          (* Extract request details *)
          let method_ = Dream.method_to_string (Dream.method_ request) in
          let path = Dream.target request in
          let normalized_path = normalize_path path in
          let status_code = Dream.status_to_int (Dream.status response) in
          
          (* Record request metrics with normalized path *)
          Http_metrics.record_request
            ~method_
            ~path:normalized_path
            ~status_code
            ~duration_seconds:duration;
          
          (* Track response size asynchronously *)
          let* size_bytes = get_response_size_async response in
          if size_bytes > 0 then
            Http_metrics.record_response_size
              ~method_
              ~path:normalized_path
              ~status_code
              ~size_bytes;
          
          Lwt.return response)
        (fun exn ->
          (* Record error metrics for exceptions *)
          let end_time = Unix.gettimeofday () in
          let duration = end_time -. start_time in
          let method_ = Dream.method_to_string (Dream.method_ request) in
          let path = Dream.target request in
          let normalized_path = normalize_path path in
          
          (* Record as 500 Internal Server Error *)
          Http_metrics.record_request
            ~method_
            ~path:normalized_path
            ~status_code:500
            ~duration_seconds:duration;
          
          (* Re-raise exception to let Dream handle it *)
          Lwt.fail exn))
    (fun () ->
      (* Always decrement active requests, even on error *)
      Http_metrics.decrement_active ();
      Lwt.return_unit)
