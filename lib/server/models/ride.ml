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
}
[@@deriving show, yojson]
