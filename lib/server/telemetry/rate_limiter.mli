(** Rate Limiter Module Interface *)

(** Rate limiter instance *)
type limiter

(** Create a new rate limiter 
    @param max_requests Maximum number of requests allowed per window
    @param window_seconds Time window in seconds
*)
val create : max_requests:int -> window_seconds:float -> limiter

(** Dream middleware for rate limiting *)
val middleware : limiter -> Dream.middleware

(** Get current request count for an IP *)
val get_request_count : limiter -> string -> int

(** Clean up old entries (call periodically) *)
val cleanup : limiter -> unit Lwt.t

(** Start periodic cleanup task *)
val start_cleanup_task : limiter -> float -> unit
