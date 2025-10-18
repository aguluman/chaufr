(** Input validation and sanitization utilities *)

(** Configuration-specific validations *)
module Config = struct
  (** Validate port number is in valid range (1-65535) *)
  let validate_port port =
    if port < 1 || port > 65535 then
      Error (`Invalid_port (Printf.sprintf "Port %d out of range (1-65535)" port))
    else
      Ok port

  (** Validate port from string *)
  let validate_port_string port_str =
    try
      let port = int_of_string port_str in
      validate_port port
    with _ ->
      Error (`Invalid_port (Printf.sprintf "Invalid port value: %s" port_str))

  (** Validate network interface is not empty *)
  let validate_interface iface =
    if Stdlib.String.trim iface = "" then
      Error (`Invalid_interface "Interface cannot be empty")
    else
      Ok iface

  (** Validate timeout is positive *)
  let validate_timeout timeout =
    if timeout <= 0.0 then
      Error (`Invalid_timeout "Timeout must be positive")
    else
      Ok timeout

  (** Validate pool size configuration *)
  let validate_pool_size ~min_size ~max_size =
    if min_size > max_size then
      Error (`Invalid_pool_size "min_size cannot be greater than max_size")
    else if max_size <= 0 then
      Error (`Invalid_pool_size "max_size must be positive")
    else if min_size < 0 then
      Error (`Invalid_pool_size "min_size cannot be negative")
    else
      Ok ()

  (** Validate positive integer *)
  let validate_positive_int value =
    if value <= 0 then
      Error (`Invalid_limit "Value must be positive")
    else
      Ok value

  (** Validate non-negative integer *)
  let validate_non_negative_int value =
    if value < 0 then
      Error (`Invalid_limit "Value must be non-negative")
    else
      Ok value

  (** Validate non-negative float *)
  let validate_non_negative_float value =
    if value < 0.0 then
      Error (`Invalid_limit "Value must be non-negative")
    else
      Ok value

  (** Validate hostname/host is not empty *)
  let validate_host host =
    if Stdlib.String.trim host = "" then
      Error (`Invalid_field "Host cannot be empty")
    else
      Ok host

  (** Validate database name is not empty *)
  let validate_database_name db_name =
    if Stdlib.String.trim db_name = "" then
      Error (`Invalid_field "Database name cannot be empty")
    else
      Ok db_name

  (** Validate username is not empty *)
  let validate_username username =
    if Stdlib.String.trim username = "" then
      Error (`Invalid_field "Username cannot be empty")
    else
      Ok username

  (** Validate sampling rate is between 0.0 and 1.0 *)
  let validate_sampling_rate rate =
    if rate < 0.0 || rate > 1.0 then
      Error (`Invalid_sampling_rate (Printf.sprintf "Sampling rate %.2f out of range (0.0-1.0)" rate))
    else
      Ok rate

  (** Validate percentage is between 0.0 and 100.0 *)
  let validate_percentage pct =
    if pct < 0.0 || pct > 100.0 then
      Error (`Invalid_percentage (Printf.sprintf "Percentage %.2f out of range (0.0-100.0)" pct))
    else
      Ok pct

  (** Validate TLS configuration - certificate and key paths must exist if TLS is enabled *)
  let validate_tls_config ~enabled ~certificate_path ~private_key_path =
    if enabled then
      match (certificate_path, private_key_path) with
      | (Some _, Some _) -> Ok ()
      | (None, _) -> Error (`Invalid_tls_config "TLS enabled but certificate path not set")
      | (_, None) -> Error (`Invalid_tls_config "TLS enabled but private key path not set")
    else
      Ok ()

  (** Validate CORS origins - warn about wildcards in production *)
  let validate_cors_origins ~environment ~origins =
    let open Environment in
    if environment = Production && List.mem "*" origins then
      Error (`Invalid_cors_config "Production CORS cannot use wildcard '*' origin")
    else
      Ok ()
end

(** Security utilities *)
module Security = struct
  (** Mask sensitive information in database URLs *)
  let mask_database_url url =
    try
      let protocol_end = Stdlib.String.index url '@' in
      let colon_pos = Stdlib.String.rindex_from url protocol_end ':' in
      let masked_part = Stdlib.String.sub url 0 (colon_pos + 1) ^ "***@" in
      let remaining =
        Stdlib.String.sub url (protocol_end + 1) 
          (Stdlib.String.length url - protocol_end - 1)
      in
      masked_part ^ remaining
    with
    | Not_found -> "postgresql://***:***@***"
    | Invalid_argument _ -> "postgresql://***:***@***"
end
