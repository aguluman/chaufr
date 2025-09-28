open Caqti_request.Infix
open Database.Queries

(* Rides queries *)
let insert_ride_q =
  Caqti_type.(
    t8 uuid uuid (option uuid) string string string (option string)
      (option string)
    ->! uuid)
  @@ "INSERT INTO rides (id, user_id, driver_id, pickup_location, \
      dropoff_location, requested_time, reason, vehicle_notes, status) VALUES \
      ($1,$2,$3,$4,$5,$6,$7,$8,'Not_Started') RETURNING id"

let select_ride_by_id_q =
  Caqti_type.(
    uuid
    ->! t10 uuid uuid (option uuid) string string string string (option string)
          (option string) string)
  @@ "SELECT id, user_id, driver_id, pickup_location, dropoff_location, \
      requested_time, status, reason, vehicle_notes, \
      to_char(created_at,'YYYY-MM-DD HH24:MI:SS') FROM rides WHERE id = $1"

let list_rides_by_user_q =
  Caqti_type.(
    uuid
    ->* t10 uuid uuid (option uuid) string string string string (option string)
          (option string) string)
  @@ "SELECT id, user_id, driver_id, pickup_location, dropoff_location, \
      requested_time, status, reason, vehicle_notes, \
      to_char(created_at,'YYYY-MM-DD HH24:MI:SS') FROM rides WHERE user_id = \
      $1 ORDER BY requested_time DESC"

let update_ride_status_q =
  Caqti_type.(t2 uuid string ->! uuid)
  @@ "UPDATE rides SET status = $2 WHERE id = $1 RETURNING id"

let assign_driver_q =
  Caqti_type.(t2 uuid (option uuid) ->! uuid)
  @@ "UPDATE rides SET driver_id = $2 WHERE id = $1 RETURNING id"

let cancel_ride_q =
  (uuid ->! uuid)
  @@ "UPDATE rides SET status = 'Cancelled' WHERE id = $1 RETURNING id"
