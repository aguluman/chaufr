(* Rate limiter facade: choose backend at runtime.

   Selection rules:
   - If env `RATE_LIMIT_BACKEND=redis` OR (env `ENV=production` AND `REDIS_URL` present)
     then use Redis-backed limiter (rate_limit_redis).
   - Otherwise use the FixedWindow implementation from `dream_middleware_ext`.
*)

let default_max_requests = 100
let default_window_seconds = 3600

let use_redis_backend () =
  match Sys.getenv_opt "RATE_LIMIT_BACKEND" with
  | Some v when String.lowercase_ascii v = "redis" -> true
  | _ -> (
      match (Sys.getenv_opt "ENV", Sys.getenv_opt "REDIS_URL") with
      | Some env, Some _ when String.lowercase_ascii env = "production" -> true
      | _ -> false)

let create_middleware ?(max_requests = default_max_requests)
    ?(window_seconds = default_window_seconds) () =
  if use_redis_backend () then
    Rate_limit_redis.create_middleware ~max_requests ~window_seconds ()
  else
    let conf =
      Dream_middleware_ext.Rate_limiter.FixedWindow.make_fw_conf
        ~limit:(Int64.of_int max_requests)
        ~secs:(float_of_int window_seconds)
        ~return_headers:false
    in
    let store =
      Dream_middleware_ext.Rate_limiter.FixedWindow.make_fw_store conf
    in
    fun handler ->
      Dream_middleware_ext.Rate_limiter.FixedWindow.make_fw_rate_limiter ~conf
        ~store ?err_msg:None handler

let with_rate_limit ?(max_requests = default_max_requests)
    ?(window_seconds = default_window_seconds) handler request =
  if use_redis_backend () then
    Rate_limit_redis.with_rate_limit ~max_requests ~window_seconds handler
      request
  else
    let conf =
      Dream_middleware_ext.Rate_limiter.FixedWindow.make_fw_conf
        ~limit:(Int64.of_int max_requests)
        ~secs:(float_of_int window_seconds)
        ~return_headers:false
    in
    let store =
      Dream_middleware_ext.Rate_limiter.FixedWindow.make_fw_store conf
    in
    let limiter =
      Dream_middleware_ext.Rate_limiter.FixedWindow.make_fw_rate_limiter ~conf
        ~store ?err_msg:None
    in
    limiter handler request
