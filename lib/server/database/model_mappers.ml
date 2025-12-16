(* Basic database query helpers *)
let db_conn_file = "lib/server/database/connection.ml"

(* Basic domain row types (lightweight) *)
type user_row = {
  id : Uuidm.t;
  first_name : string;
  last_name : string;
  email : string;
  phone : string option;
  vehicle_description : string option;
  created_at : string;
}

type driver_row = {
  id : Uuidm.t;
  first_name : string;
  last_name : string;
  user_id : Uuidm.t option;
  license_number : string;
  experience_years : int option;
  location : string option;
  is_available : bool;
  verified : bool;
  created_at : string;
}

type ride_row = {
  id : Uuidm.t;
  user_id : Uuidm.t;
  driver_id : Uuidm.t option;
  pickup_location : string;
  dropoff_location : string;
  requested_time : string;
  status : string;
  reason : string option;
  vehicle_notes : string option;
  created_at : string;
}

type password_row = {
  id : Uuidm.t;
  owner_id : Uuidm.t;
  owner_type : string;
  password_hash : string;
  salt : string option;
  last_used : string option;
  created_at : string;
}

type passkey_row = {
  id : Uuidm.t;
  owner_id : Uuidm.t;
  owner_type : string;
  credential_id : string; (* bytea from DB, decoded to base64 string *)
  public_key : string; (* bytea from DB, decoded to base64 string *)
  sign_count : int32;
  transports : string option;
  display_name : string option;
  last_used : string option;
  created_at : string;
}

(* ------------------------
   Model mapping utilities
   ------------------------ *)
open Models
open Util

(* module-level helpers for v7 generation *)
let rand_state = Stdlib.Random.State.make_self_init ()
let v7_monotonic = Uuidm.v7_monotonic_gen ~now_ms:Time.posix_now_ms rand_state

(* generate a UUID (prefer monotonic v7, fallback to non-monotonic v7) *)
let gen_uuid () =
  match v7_monotonic () with
  | Some u -> u
  | None -> Uuidm.v7_non_monotonic_gen ~now_ms:Time.posix_now_ms rand_state ()

let status_of_string s =
  match String.lowercase_ascii s with
  | "not_started" -> Ride.Not_Started
  | "requested" -> Ride.Requested
  | "accepted" -> Ride.Accepted
  | "cancelled" -> Ride.Cancelled
  | "in_progress" -> Ride.In_Progress
  | "completed" -> Ride.Completed
  | _ -> Ride.Requested

let string_of_status = function
  | Ride.Not_Started -> "not_started"
  | Requested -> "requested"
  | Accepted -> "accepted"
  | Cancelled -> "cancelled"
  | In_Progress -> "in_progress"
  | Completed -> "completed"

let user_row_to_model
    { id; first_name; last_name; email; phone; vehicle_description; _ } : User.t
    =
  {
    id = Some (Uuidm.to_string id);
    first_name;
    last_name;
    email;
    phone;
    vehicle_description;
  }

let driver_row_to_model
    {
      id;
      user_id;
      first_name;
      last_name;
      license_number;
      experience_years;
      location;
      is_available;
      verified;
      created_at = _created_at;
    } : Driver.t =
  {
    id = Some (Uuidm.to_string id);
    user_id = Option.map Uuidm.to_string user_id;
    first_name;
    last_name;
    drivers_license_number = license_number;
    experience_years;
    location;
    is_available;
    verified;
  }

let ride_row_to_model (r : ride_row) : Ride.t =
  {
    id = Some (Uuidm.to_string r.id);
    user_id = Uuidm.to_string r.user_id;
    driver_id = Option.map Uuidm.to_string r.driver_id;
    pickup_location = r.pickup_location;
    dropoff_location = r.dropoff_location;
    requested_time = r.requested_time;
    status = status_of_string r.status;
    reason = r.reason;
    vehicle_notes = r.vehicle_notes;
  }

let password_row_to_model
    { id; owner_id; owner_type; password_hash; salt; last_used; _ } : Password.t
    =
  {
    id = Some (Uuidm.to_string id);
    owner_id = Uuidm.to_string owner_id;
    owner_type;
    password_hash;
    salt;
    last_used;
  }

let passkey_row_to_model (p : passkey_row) : Passkey.t =
  {
    id = Some (Uuidm.to_string p.id);
    owner_id = Uuidm.to_string p.owner_id;
    owner_type = p.owner_type;
    credential_id = p.credential_id;
    public_key = p.public_key;
    sign_count = p.sign_count;
    transports = p.transports;
    display_name = p.display_name;
    last_used = p.last_used;
    created_at = Some p.created_at;
  }

type conversion_error = string list

(* Base64 encoding/decoding helpers for binary data (bytea <-> base64 string) *)
let base64_decode_binary (encoded : string) : (string, string) result =
  match Base64.decode ~pad:true encoded with
  | Ok decoded -> Ok decoded
  | Error (`Msg msg) -> Error msg

let base64_encode_binary (data : string) : (string, string) result =
  match Base64.encode ~pad:true data with
  | Ok encoded -> Ok encoded
  | Error (`Msg msg) -> Error msg

let user_model_to_insert_params (u : User.t) :
    ( Uuidm.t * string * string * string * string option * string option,
      conversion_error )
    result =
  match User.validate u with
  | Ok () ->
      let id =
        match u.id with
        | Some s -> Option.get (Uuidm.of_string s)
        | None -> gen_uuid ()
      in
      Ok (id, u.first_name, u.last_name, u.email, u.phone, u.vehicle_description)
  | Error errs -> Error errs

let driver_model_to_insert_params (d : Driver.t) :
    ( Uuidm.t
      * Uuidm.t option
      * string
      * string
      * string
      * int option
      * string option
      * bool,
      conversion_error )
    result =
  match Driver.validate d with
  | Ok () ->
      let id =
        match d.id with
        | Some s -> Option.get (Uuidm.of_string s)
        | None -> gen_uuid ()
      in
      Ok
        ( id,
          (match d.user_id with
          | None -> None
          | Some s -> Uuidm.of_string s),
          d.first_name,
          d.last_name,
          d.drivers_license_number,
          d.experience_years,
          d.location,
          d.verified )
  | Error errs -> Error errs

let ride_model_to_insert_params (r : Ride.t) :
    ( Uuidm.t
      * Uuidm.t
      * Uuidm.t option
      * string
      * string
      * string
      * string option
      * string option,
      conversion_error )
    result =
  match Ride.validate r with
  | Ok () ->
      let id =
        match r.id with
        | Some s -> Option.get (Uuidm.of_string s)
        | None -> gen_uuid ()
      in
      let user_id = Option.get (Uuidm.of_string r.user_id) in
      let driver_id = Option.bind r.driver_id (fun s -> Uuidm.of_string s) in
      Ok
        ( id,
          user_id,
          driver_id,
          r.pickup_location,
          r.dropoff_location,
          r.requested_time,
          r.reason,
          r.vehicle_notes )
  | Error errs -> Error errs

let password_model_to_insert_params (p : Password.t) :
    ( Uuidm.t * Uuidm.t * string * string * string option,
      conversion_error )
    result =
  match Password.validate p with
  | Ok () ->
      let id =
        match p.id with
        | Some s -> Option.get (Uuidm.of_string s)
        | None -> gen_uuid ()
      in
      let owner_id = Option.get (Uuidm.of_string p.owner_id) in
      Ok (id, owner_id, p.owner_type, p.password_hash, p.salt)
  | Error errs -> Error errs

let user_model_to_update_params (u : User.t) :
    ( Uuidm.t * string * string * string * string option * string option,
      conversion_error )
    result =
  match u.id with
  | Some id_str -> (
      match User.validate u with
      | Ok () ->
          let id = Option.get (Uuidm.of_string id_str) in
          Ok
            ( id,
              u.first_name,
              u.last_name,
              u.email,
              u.phone,
              u.vehicle_description )
      | Error errs -> Error errs)
  | None -> Error [ "ID required for update" ]

let driver_model_to_update_params (d : Driver.t) :
    ( Uuidm.t
      * Uuidm.t option
      * string
      * string
      * string
      * int option
      * string option
      * bool
      * bool,
      conversion_error )
    result =
  match d.id with
  | Some id_str -> (
      match Driver.validate d with
      | Ok () ->
          let id = Option.get (Uuidm.of_string id_str) in
          Ok
            ( id,
              (match d.user_id with
              | None -> None
              | Some s -> Uuidm.of_string s),
              d.first_name,
              d.last_name,
              d.drivers_license_number,
              d.experience_years,
              d.location,
              d.is_available,
              d.verified )
      | Error errs -> Error errs)
  | None -> Error [ "ID required for update" ]

let driver_model_to_update_availability_params (d : Driver.t) :
    (Uuidm.t * bool, conversion_error) result =
  match d.id with
  | Some id_str ->
      let id = Option.get (Uuidm.of_string id_str) in
      Ok (id, d.is_available)
  | None -> Error [ "ID required" ]

let ride_model_to_update_status_params (r : Ride.t) :
    (Uuidm.t * string, conversion_error) result =
  match r.id with
  | Some id_str ->
      let id = Option.get (Uuidm.of_string id_str) in
      Ok (id, string_of_status r.status)
  | None -> Error [ "ID required" ]

let ride_model_to_assign_driver_params (r : Ride.t) :
    (Uuidm.t * Uuidm.t option, conversion_error) result =
  match r.id with
  | Some id_str ->
      let id = Option.get (Uuidm.of_string id_str) in
      let driver_id = Option.bind r.driver_id (fun s -> Uuidm.of_string s) in
      Ok (id, driver_id)
  | None -> Error [ "ID required" ]

let password_model_to_update_params (p : Password.t) :
    ( Uuidm.t * Uuidm.t * string * string * string option * string option,
      conversion_error )
    result =
  match p.id with
  | Some id_str -> (
      match Password.validate p with
      | Ok () ->
          let id = Option.get (Uuidm.of_string id_str) in
          let owner_id = Option.get (Uuidm.of_string p.owner_id) in
          Ok (id, owner_id, p.owner_type, p.password_hash, p.salt, p.last_used)
      | Error errs -> Error errs)
  | None -> Error [ "ID required for update" ]

(* Passkey model conversion functions *)
let passkey_model_to_insert_params (p : Passkey.t) :
    ( Uuidm.t
      * Uuidm.t
      * string
      * string
      * string
      * int32
      * string option
      * string option,
      conversion_error )
    result =
  match Passkey.validate p with
  | Ok () -> (
      let id =
        match p.id with
        | Some s -> Option.get (Uuidm.of_string s)
        | None -> gen_uuid ()
      in
      let owner_id = Option.get (Uuidm.of_string p.owner_id) in
      (* credential_id and public_key are stored as Base64 strings in model,
         decode to binary for database bytea storage *)
      match
        (base64_decode_binary p.credential_id, base64_decode_binary p.public_key)
      with
      | Ok cred_bytes, Ok pk_bytes ->
          Ok
            ( id,
              owner_id,
              p.owner_type,
              cred_bytes,
              pk_bytes,
              p.sign_count,
              p.transports,
              p.display_name )
      | Error msg, _ -> Error [ "Invalid credential_id: " ^ msg ]
      | _, Error msg -> Error [ "Invalid public_key: " ^ msg ])
  | Error errs -> Error errs

let passkey_model_to_update_params (p : Passkey.t) :
    ( Uuidm.t
      * Uuidm.t
      * string
      * string
      * string
      * int32
      * string option
      * string option
      * string option,
      conversion_error )
    result =
  match p.id with
  | Some id_str -> (
      match Passkey.validate p with
      | Ok () -> (
          let id = Option.get (Uuidm.of_string id_str) in
          let owner_id = Option.get (Uuidm.of_string p.owner_id) in
          (* Decode Base64 strings to binary for bytea storage *)
          match
            ( base64_decode_binary p.credential_id,
              base64_decode_binary p.public_key )
          with
          | Ok cred_bytes, Ok pk_bytes ->
              Ok
                ( id,
                  owner_id,
                  p.owner_type,
                  cred_bytes,
                  pk_bytes,
                  p.sign_count,
                  p.transports,
                  p.display_name,
                  p.last_used )
          | Error msg, _ -> Error [ "Invalid credential_id: " ^ msg ]
          | _, Error msg -> Error [ "Invalid public_key: " ^ msg ])
      | Error errs -> Error errs)
  | None -> Error [ "ID required for update" ]
