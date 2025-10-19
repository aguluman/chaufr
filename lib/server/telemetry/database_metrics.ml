(** Database Metrics Module *)
(** Provides metrics tracking for database operations *)

module Otel = Opentelemetry
module TH = Util.Telemetry_helpers

(** Emit connection pool metrics *)
let emit_pool_metrics ?(pool_name="default") ~active ~idle ~total () =
  let attrs = TH.string_attrs_to_otel [("pool", pool_name)] in
  Otel.Metrics.emit [
    Otel.Metrics.gauge ~name:"database_connections_active" [
      Otel.Metrics.int ~attrs active
    ];
    Otel.Metrics.gauge ~name:"database_connections_idle" [
      Otel.Metrics.int ~attrs idle
    ];
    Otel.Metrics.gauge ~name:"database_connections_total" [
      Otel.Metrics.int ~attrs total
    ]
  ]

(** Emit database query duration metric *)
let emit_query_duration ~query_name ~duration_seconds =
  let attrs = TH.string_attrs_to_otel [("query", query_name)] in
  Otel.Metrics.emit [
    Otel.Metrics.histogram ~name:"database_query_duration_seconds" [
      Otel.Metrics.histogram_data_point ~attrs ~count:1L ~sum:(Some duration_seconds) ~bucket_counts:[] ()
    ]
  ]

(** Emit database query error metric *)
let emit_query_error ~query_name =
  let attrs = TH.string_attrs_to_otel [("query", query_name)] in
  Otel.Metrics.emit [
    Otel.Metrics.gauge ~name:"database_query_errors_total" [
      Otel.Metrics.int ~attrs 1
    ]
  ]

(** Wrapper to instrument database queries *)
let with_query_metrics ~query_name f =
  let open Lwt.Syntax in
  let start_time = Unix.gettimeofday () in
  
  let* result = 
    Lwt.catch
      (fun () ->
        let* r = f () in
        Lwt.return (Ok r))
      (fun exn ->
        emit_query_error ~query_name;
        Lwt.return (Error exn))
  in
  
  let duration = Unix.gettimeofday () -. start_time in
  emit_query_duration ~query_name ~duration_seconds:duration;
  
  match result with
  | Ok r -> Lwt.return r
  | Error exn -> Lwt.fail exn
