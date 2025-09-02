type t = {
  id : string option;
  first_name : string;
  last_name : string;
  drivers_license_number : string;
  experience_years : int option;
  location : string option;
  is_available : bool;
  verified : bool;
}
[@@deriving show, yojson]
