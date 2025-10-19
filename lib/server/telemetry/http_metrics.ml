(** HTTP Metrics Module *)
(** Provides metrics tracking for HTTP requests including counters, histograms, and gauges *)

module Otel = Opentelemetry
module TH = Util.Telemetry_helpers
module AC = Util.Telemetry_helpers.AtomicCounter

(** Thread-safe counter for active requests *)
let active_requests = AC.create 0

(** Thread-safe counters for total requests and errors *)
let total_requests = AC.create 0
let total_errors = AC.create 0

(** Record an HTTP request with all metrics *)
let record_request ~method_ ~path ~status_code ~duration_seconds =
  let status_str = string_of_int status_code in
  let attributes = TH.string_attrs_to_otel [
    ("method", method_);
    ("path", path);
    ("status", status_str);
  ] in
  
  (* Increment total requests counter *)
  let total = AC.incr total_requests in
  Otel.Metrics.emit [
    Otel.Metrics.gauge ~name:"http_requests_total" [
      Otel.Metrics.int ~attrs:attributes total
    ]
  ];
  
  (* Emit request duration as histogram *)
  Otel.Metrics.emit [
    Otel.Metrics.histogram ~name:"http_request_duration_seconds" [
      Otel.Metrics.histogram_data_point 
        ~attrs:attributes 
        ~count:1L 
        ~sum:(Some duration_seconds) 
        ~bucket_counts:[] 
        ()
    ]
  ];
  
  (* Record errors if status code >= 400 *)
  if status_code >= 400 then begin
    let errors = AC.incr total_errors in
    Otel.Metrics.emit [
      Otel.Metrics.gauge ~name:"http_errors_total" [
        Otel.Metrics.int ~attrs:attributes errors
      ]
    ]
  end

(** Increment active requests counter *)
let increment_active () =
  let current = AC.incr active_requests in
  Otel.Metrics.emit [
    Otel.Metrics.gauge ~name:"http_requests_active" [
      Otel.Metrics.int current
    ]
  ]

(** Decrement active requests counter *)
let decrement_active () =
  let current = AC.decr active_requests in
  Otel.Metrics.emit [
    Otel.Metrics.gauge ~name:"http_requests_active" [
      Otel.Metrics.int current
    ]
  ]

(** Record response size *)
let record_response_size ~method_ ~path ~status_code ~size_bytes =
  let status_str = string_of_int status_code in
  let attributes = TH.string_attrs_to_otel [
    ("method", method_);
    ("path", path);
    ("status", status_str);
  ] in
  Otel.Metrics.emit [
    Otel.Metrics.histogram ~name:"http_response_size_bytes" [
      Otel.Metrics.histogram_data_point 
        ~attrs:attributes 
        ~count:1L 
        ~sum:(Some (float_of_int size_bytes))
        ~bucket_counts:[] 
        ()
    ]
  ]
