(** Rate Limiter Module *)
(** Provides rate limiting for HTTP requests based on IP address *)

module Otel = Opentelemetry
module TH = Util.Telemetry_helpers

(** Rate limiter state *)
type limiter = {
  max_requests: int;
  window_seconds: float;
  requests: (string, float list) Hashtbl.t; (* O(1) lookups *)
  mutex: Lwt_mutex.t;
}

(** Create a new rate limiter *)
let create ~max_requests ~window_seconds =
  { max_requests; window_seconds; 
    requests = Hashtbl.create 1000; 
    mutex = Lwt_mutex.create () }

(** Clean old requests outside the time window *)
let clean_old_requests limiter ip now =
  let cutoff = now -. limiter.window_seconds in
  match Hashtbl.find_opt limiter.requests ip with
  | None -> []
  | Some timestamps -> List.filter (fun ts -> ts > cutoff) timestamps

(** Check if a request is allowed and record it *)
let check_and_record limiter ip =
  Lwt_mutex.with_lock limiter.mutex (fun () ->
    let now = Unix.gettimeofday () in
    let recent_requests = clean_old_requests limiter ip now in
    
    let allowed = List.length recent_requests < limiter.max_requests in
    
    if allowed then begin
      (* Allow request and record timestamp *)
      let new_timestamps = now :: recent_requests in
      Hashtbl.replace limiter.requests ip new_timestamps;
      
      (* Emit telemetry *)
      let attrs = TH.string_attrs_to_otel [("ip", ip)] in
      Otel.Metrics.emit [
        Otel.Metrics.gauge ~name:"rate_limiter_requests_allowed" [
          Otel.Metrics.int ~attrs 1
        ]
      ];
      Lwt.return true
    end else begin
      (* Rate limit exceeded - emit metric *)
      let attrs = TH.string_attrs_to_otel [("ip", ip)] in
      Otel.Metrics.emit [
        Otel.Metrics.gauge ~name:"rate_limiter_requests_blocked" [
          Otel.Metrics.int ~attrs 1
        ]
      ];
      Lwt.return false
    end
  )

(** Get client IP from Dream request *)
let get_client_ip request =
  match Dream.header request "X-Forwarded-For" with
  | Some forwarded ->
      (* Take the first IP in X-Forwarded-For chain *)
      (match String.split_on_char ',' forwarded with
       | ip :: _ -> String.trim ip
       | [] -> Dream.client request)
  | None ->
      match Dream.header request "X-Real-IP" with
      | Some real_ip -> real_ip
      | None -> Dream.client request

(** Dream middleware for rate limiting *)
let middleware limiter inner_handler request =
  let client_ip = get_client_ip request in
  
  let open Lwt.Syntax in
  let* allowed = check_and_record limiter client_ip in
  if allowed then begin
    (* Request allowed *)
    inner_handler request
  end else begin
    (* Rate limit exceeded *)
    Logs.warn (fun m -> m "Rate limit exceeded for IP: %s" client_ip);
    Dream.respond ~status:`Too_Many_Requests
      ~headers:[("Retry-After", string_of_int (int_of_float limiter.window_seconds))]
      "Rate limit exceeded. Please try again later."
  end

(** Get current request count for an IP *)
let get_request_count limiter ip =
  let now = Unix.gettimeofday () in
  let recent_requests = clean_old_requests limiter ip now in
  List.length recent_requests

(** Clean up old entries periodically - call this from a background task *)
let cleanup limiter =
  Lwt_mutex.with_lock limiter.mutex (fun () ->
    let now = Unix.gettimeofday () in
    let cutoff = now -. limiter.window_seconds in
    
    (* Filter out expired entries from Hashtbl *)
    Hashtbl.filter_map_inplace (fun _ip timestamps ->
      let valid_timestamps = List.filter (fun ts -> ts > cutoff) timestamps in
      if valid_timestamps = [] then None
      else Some valid_timestamps
    ) limiter.requests;
    
    (* Emit metric for active tracked IPs *)
    let tracked_count = Hashtbl.length limiter.requests in
    Otel.Metrics.emit [
      Otel.Metrics.gauge ~name:"rate_limiter_tracked_ips" [
        Otel.Metrics.int tracked_count
      ]
    ];
    Lwt.return_unit
  )

(** Start periodic cleanup task *)
let start_cleanup_task limiter interval_seconds =
  let rec loop () =
    let open Lwt.Syntax in
    let* () = Lwt_unix.sleep interval_seconds in
    let* () = cleanup limiter in
    loop ()
  in
  Lwt.async loop
