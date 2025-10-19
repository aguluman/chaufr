(** Database Metrics Module Interface *)

(** Emit connection pool metrics *)
val emit_pool_metrics : ?pool_name:string -> active:int -> idle:int -> total:int -> unit -> unit

(** Emit database query duration metric *)
val emit_query_duration : query_name:string -> duration_seconds:float -> unit

(** Emit database query error metric *)
val emit_query_error : query_name:string -> unit

(** Wrapper to instrument database queries with metrics *)
val with_query_metrics : query_name:string -> (unit -> 'a Lwt.t) -> 'a Lwt.t
