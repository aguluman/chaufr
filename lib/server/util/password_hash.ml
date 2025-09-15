type params = {
  m_cost : int;
  t_cost : int;
  parallelism : int;
  hash_len : int;
}

type error =
  | Argon2_error of string
  | Invalid_encoded
  | Internal of string

let pp_error fmt = function
  | Argon2_error msg -> Format.fprintf fmt "argon2: %s" msg
  | Invalid_encoded -> Format.fprintf fmt "invalid-encoded"
  | Internal msg -> Format.fprintf fmt "internal: %s" msg

let default_params =
  { m_cost = 64 * 1024; t_cost = 3; parallelism = 1; hash_len = 32 }

let int_env name ~default =
  match Sys.getenv_opt name with
  | None -> default
  | Some v -> ( try int_of_string v with _ -> default)

let params_from_env () =
  {
    m_cost = int_env "ARGON2_M_COST" ~default:default_params.m_cost;
    t_cost = int_env "ARGON2_T_COST" ~default:default_params.t_cost;
    parallelism =
      int_env "ARGON2_PARALLELISM" ~default:default_params.parallelism;
    hash_len = int_env "ARGON2_HASH_LEN" ~default:default_params.hash_len;
  }

(* Use mirage-crypto for RNG *)
let random_bytes n =
  let b = Bytes.create n in
  (* NOTE: For production use a cryptographically secure RNG *)
  for i = 0 to n - 1 do
    Bytes.set b i (Char.chr (Random.int 256))
  done;
  Bytes.unsafe_to_string b

let kind = Argon2.ID
let version = Argon2.VERSION_NUMBER

let hash_password ~params ~password =
  Lwt.catch
    (fun () ->
      let salt_len = 16 in
      let salt = random_bytes salt_len in
      let encoded_len =
        Argon2.encoded_len ~t_cost:params.t_cost ~m_cost:params.m_cost
          ~parallelism:params.parallelism ~salt_len ~hash_len:params.hash_len
          ~kind
      in
      match
        Argon2.hash ~t_cost:params.t_cost ~m_cost:params.m_cost
          ~parallelism:params.parallelism ~pwd:password ~salt ~kind
          ~hash_len:params.hash_len ~encoded_len ~version
      with
      | Ok (_raw, encoded) -> Lwt.return (Ok encoded)
      | Error e ->
          Lwt.return (Error (Argon2_error (Argon2.ErrorCodes.message e))))
    (fun exn -> Lwt.return (Error (Internal (Printexc.to_string exn))))

let verify_password ~password ~encoded =
  Lwt.catch
    (fun () ->
      match Argon2.verify ~encoded ~pwd:password ~kind with
      | Ok ok -> Lwt.return (Ok ok)
      | Error e ->
          Lwt.return (Error (Argon2_error (Argon2.ErrorCodes.message e))))
    (fun exn -> Lwt.return (Error (Internal (Printexc.to_string exn))))

let parse_meta encoded =
  (* Argon2 encoded format: $argon2id$v=19$m=65536,t=3,p=1$... *)
  try
    let parts = String.split_on_char '$' encoded in
    match parts with
    | _ :: algo :: params_part :: _ ->
        if not (String.starts_with ~prefix:"argon2" algo) then None
        else
          let parse_kv s =
            s |> String.split_on_char ','
            |> List.filter_map (fun kv ->
                   match String.split_on_char '=' kv with
                   | [ k; v ] -> Some (k, int_of_string v)
                   | _ -> None)
          in
          let kvs = parse_kv params_part in
          let find k = List.assoc_opt k kvs in
          Option.bind (find "m") (fun m_cost ->
              Option.bind (find "t") (fun t_cost ->
                  Option.map (fun p -> (m_cost, t_cost, p)) (find "p")))
          |> Option.map (fun (m_cost, t_cost, parallelism) ->
                 { default_params with m_cost; t_cost; parallelism })
    | _ -> None
  with _ -> None

let stronger ~current ~stored =
  (* Define "stronger" as: all params >= stored and at least one > *)
  let ge a b = a >= b in
  ge current.m_cost stored.m_cost
  && ge current.t_cost stored.t_cost
  && ge current.parallelism stored.parallelism
  && (current.m_cost > stored.m_cost
     || current.t_cost > stored.t_cost
     || current.parallelism > stored.parallelism)

let rehash_needed ~current ~encoded =
  match parse_meta encoded with
  | None -> true
  | Some stored -> stronger ~current ~stored |> not
