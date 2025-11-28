open Lwt.Infix

let env_int name default =
  match Sys.getenv_opt name with
  | Some s -> ( try int_of_string s with _ -> default)
  | None -> default

let default_max_requests = env_int "RATE_LIMIT" 100
let default_window_seconds = env_int "RATE_WINDOW" 3600
let default_pool_size = env_int "RATE_POOL_SIZE" 10

let get_client_ip request =
  match Dream.header request "x-forwarded-for" with
  | Some h -> (
      match String.split_on_char ',' h with
      | hd :: _ -> String.trim hd
      | [] -> h)
  | None -> Dream.client request

(* Parse REDIS_URL if present, fallback to host/port env vars *)
let parse_redis_spec () =
  match Sys.getenv_opt "REDIS_URL" with
  | Some url -> (
      let uri = Uri.of_string url in
      match Uri.host uri with
      | Some host ->
          let port =
            match Uri.port uri with
            | Some p -> p
            | None -> 6379
          in
          Redis_lwt.Client.connection_spec ~port host
      | None ->
          (* fallback to localhost *)
          Redis_lwt.Client.connection_spec "localhost")
  | None -> (
      match Sys.getenv_opt "REDIS_HOST" with
      | Some host ->
          let port =
            match Sys.getenv_opt "REDIS_PORT" with
            | Some p -> int_of_string p
            | None -> 6379
          in
          Redis_lwt.Client.connection_spec ~port host
      | None -> Redis_lwt.Client.connection_spec "localhost")

(* Create a lazy pool (initialized on first use). *)
let make_pool ~size =
  let spec = parse_redis_spec () in
  lazy (Redis_lwt.Pool.create ~size spec)

let pool_lazy : Redis_lwt.Pool.t Lwt.t option ref = ref None

let get_pool () =
  match !pool_lazy with
  | Some p -> p
  | None ->
      let size = env_int "RATE_POOL_SIZE" default_pool_size in
      let p = make_pool ~size in
      let promise = Lazy.force p in
      pool_lazy := Some promise;
      promise

let create_middleware ?(max_requests = default_max_requests)
    ?(window_seconds = default_window_seconds) () =
  let pool_promise = get_pool () in
  fun handler request ->
    let ip = get_client_ip request in
    let key = Printf.sprintf "rate:%d:%s" window_seconds ip in
    pool_promise >>= fun pool ->
    Redis_lwt.Pool.with_connection pool (fun conn ->
        Redis_lwt.Client.incr conn key >>= fun count ->
        if count = 1 then
          Redis_lwt.Client.expire conn key window_seconds >>= fun _ ->
          Lwt.return count
        else Lwt.return count)
    >>= fun count ->
    if count > max_requests then Dream.respond ~code:429 "Rate limit exceeded"
    else handler request

let with_rate_limit ?(max_requests = default_max_requests)
    ?(window_seconds = default_window_seconds) handler request =
  let ip = get_client_ip request in
  let key = Printf.sprintf "rate:%d:%s" window_seconds ip in
  let pool_promise = get_pool () in
  pool_promise >>= fun pool ->
  Redis_lwt.Pool.with_connection pool (fun conn ->
      Redis_lwt.Client.incr conn key >>= fun count ->
      if count = 1 then
        Redis_lwt.Client.expire conn key window_seconds >>= fun _ ->
        Lwt.return count
      else Lwt.return count)
  >>= fun count ->
  if count > max_requests then Dream.respond ~code:429 "Rate limit exceeded"
  else handler request
