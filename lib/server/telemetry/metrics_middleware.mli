(** Metrics Middleware Module Interface *)
(** Provides Dream middleware for automatic HTTP metrics collection *)

(** Middleware that wraps Dream request handlers to collect metrics *)
val middleware : Dream.middleware
