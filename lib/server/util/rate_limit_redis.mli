(** Redis-backed rate limiter Exposes the same API as `rate_limit.ml` so it can
    be used interchangeably. *)

val create_middleware :
  ?max_requests:int ->
  ?window_seconds:int ->
  unit ->
  (Dream.request -> Dream.response Lwt.t) ->
  Dream.request ->
  Dream.response Lwt.t

val with_rate_limit :
  ?max_requests:int ->
  ?window_seconds:int ->
  (Dream.request -> Dream.response Lwt.t) ->
  Dream.request ->
  Dream.response Lwt.t
