type t = {
  id : string option;
  first_name : string;
  second_name : string;
  email : string;
  phone : string option;
  vehicle_description : string option;
}
[@@deriving show, yojson]
