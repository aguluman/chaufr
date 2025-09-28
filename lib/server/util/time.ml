let posix_now_ms () : Int64.t = Int64.of_float (Unix.gettimeofday () *. 1000.0)
let timestamp_now_rfc3339 () : string = Ptime.to_rfc3339 (Ptime_clock.now ())

let parse_rfc3339 (s : string) : Ptime.t option =
  match Ptime.of_rfc3339 s with
  | Ok (t, _tz, _frac) -> Some t
  | Error _ -> None

let ptime_to_rfc3339 ?(frac_s = 3) (t : Ptime.t) : string =
  Ptime.to_rfc3339 ~frac_s t
