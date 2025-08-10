type status =
  | Requested
  | Accepted
  | Completed
[@@deriving show, yojson]

type t = {
  id : int option;
  user_id : int;
  driver_id : int option;
  pickup_location : string;
  dropoff_location : string;
  requested_time : string;
  status : status;
  reason : string option;
  vehicle_notes : string option;
}
[@@deriving show, yojson]
