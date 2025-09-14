let session_user_id = "user.id"
let challenge_field = "webauthn.challenge"
let user_id_field = "webauthn.user_id"
let flash_key = "info"
let header_no_store = ("Cache-Control", "no-store")
let header_json = ("Content-Type", "application/json")
let json_headers () = [ header_no_store; header_json ]
