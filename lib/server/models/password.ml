type t = {
  id : string option;
  owner_id : string;
  owner_type : string; (* "user" or "driver" *)
  password_hash : string;
  salt : string option;
  last_used : string option;
  created_at : string option;
  updated_at : string option;
  deleted_at : string option;
}
[@@deriving show, yojson]
