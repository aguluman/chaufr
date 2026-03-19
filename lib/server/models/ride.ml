type status =
  | Not_Started
  | Requested
  | Accepted
  | Cancelled
  | In_Progress
  | Completed
[@@deriving show, yojson]

type t = {
  id : string option;
  user_id : string;
  driver_id : string option;
  pickup_location : string;
  dropoff_location : string;
  requested_time : string;
  status : status;
  reason : string option;
  vehicle_notes : string option;
  user_phone : string option;
  driver_phone : string option;
}
[@@deriving show, yojson]

(* Validation functions *)
let validate (r : t) =
  let errors = [] in
  let errors =
    if Uuidm.of_string r.user_id = None then
      "Invalid user_id: must be a valid UUID" :: errors
    else errors
  in
  let errors =
    match r.driver_id with
    | Some did when Uuidm.of_string did = None ->
        "Invalid driver_id: must be a valid UUID" :: errors
    | _ -> errors
  in
  let errors =
    if String.trim r.pickup_location = "" then
      "Pickup location cannot be empty" :: errors
    else errors
  in
  let errors =
    if String.trim r.dropoff_location = "" then
      "Dropoff location cannot be empty" :: errors
    else errors
  in
  let errors =
    if String.trim r.requested_time = "" then
      "Requested time cannot be empty" :: errors
    else errors
  in
  (* Status is an enum, so no validation needed beyond type safety *)
  if errors = [] then Ok () else Error errors
