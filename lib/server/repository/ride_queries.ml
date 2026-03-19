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

(* List pending ride requests with user contact info *)
(* Using nested tuple: (t10, (option string, option string)) since Caqti doesn't have t12 *)
let list_pending_rides_q =
  Caqti_type.(
    t2 int int
    ->* t2
          (t10 uuid uuid (option uuid) string string string string
             (option string) (option string) string)
          (t2 (option string) (option string)))
  @@ "SELECT r.id, r.user_id, r.driver_id, r.pickup_location, \
      r.dropoff_location, r.requested_time, r.status, r.reason, \
      r.vehicle_notes, to_char(r.created_at,'YYYY-MM-DD HH24:MI:SS'), \
      r.user_phone, r.driver_phone FROM rides r WHERE r.status = 'Not_Started' \
      AND r.driver_id IS NULL ORDER BY r.requested_time ASC LIMIT $1 OFFSET $2"

(* Count total pending rides for pagination *)
let count_pending_rides_q =
  Caqti_type.(unit ->! int)
  @@ "SELECT COUNT(*) FROM rides WHERE status = 'Not_Started' AND driver_id IS \
      NULL"

(* Accept a ride - assign driver and change status to Accepted *)
let accept_ride_q =
  Caqti_type.(t2 uuid uuid ->! uuid)
  @@ "UPDATE rides SET driver_id = $2, status = 'Accepted' WHERE id = $1 AND \
      driver_id IS NULL AND status = 'Not_Started' RETURNING id"

(* List accepted rides by driver *)
let list_accepted_rides_by_driver_q =
  Caqti_type.(
    t3 uuid int int
    ->* t2
          (t10 uuid uuid (option uuid) string string string string
             (option string) (option string) string)
          (t2 (option string) (option string)))
  @@ "SELECT r.id, r.user_id, r.driver_id, r.pickup_location, \
      r.dropoff_location, r.requested_time, r.status, r.reason, \
      r.vehicle_notes, to_char(r.created_at,'YYYY-MM-DD HH24:MI:SS'), \
      r.user_phone, r.driver_phone FROM rides r WHERE r.driver_id = $1 AND \
      r.status = 'Accepted' ORDER BY r.requested_time DESC LIMIT $2 OFFSET $3"

(* Count accepted rides by driver *)
let count_accepted_rides_by_driver_q =
  Caqti_type.(uuid ->! int)
  @@ "SELECT COUNT(*) FROM rides WHERE driver_id = $1 AND status = 'Accepted'"
