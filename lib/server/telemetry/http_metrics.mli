(** HTTP Metrics Module Interface *)
(** Provides metrics tracking for HTTP requests *)

(** Record an HTTP request with method, path, status code, and duration *)
val record_request :
  method_:string ->
  path:string ->
  status_code:int ->
  duration_seconds:float ->
  unit

(** Increment active requests counter *)
val increment_active : unit -> unit

(** Decrement active requests counter *)
val decrement_active : unit -> unit

(** Record response size in bytes *)
val record_response_size :
  method_:string ->
  path:string ->
  status_code:int ->
  size_bytes:int ->
  unit
