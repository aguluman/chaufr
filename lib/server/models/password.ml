type t = {
  id : string option;
  owner_id : string;
  owner_type : string; (* "user" or "driver" *)
  password_hash : string;
  salt : string option;
  last_used : string option;
}
[@@deriving show, yojson]
