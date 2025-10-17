(** Internationalization and localization support *)

type language =
  | En
  | Fr
  | Es
  | De

type translation_key = string
type translations = (language * (translation_key * string) list) list

let string_of_language = function
  | En -> "en"
  | Fr -> "fr"
  | Es -> "es"
  | De -> "de"

let language_of_string = function
  | "en" -> Some En
  | "fr" -> Some Fr
  | "es" -> Some Es
  | "de" -> Some De
  | _ -> None

(** Default language *)
let default_language = En

(** Get language from environment or request *)
let get_language ?from_request () =
  match from_request with
  | Some lang -> (
      match language_of_string lang with
      | Some l -> l
      | None -> En)
  | None -> (
      match Sys.getenv_opt "DEFAULT_LANGUAGE" with
      | Some lang -> (
          match language_of_string lang with
          | Some l -> l
          | None -> En)
      | None -> default_language)

(** Translation database *)
let translations : translations =
  [
    ( En,
      [
        (* Validation errors *)
        ("error.required", "{field} is required");
        ("error.invalid_email", "Invalid email format");
        ("error.invalid_phone", "Invalid phone number format");
        ("error.min_length", "{field} must be at least {min} characters");
        ("error.max_length", "{field} must be at most {max} characters");
        ("error.invalid_uuid", "Invalid identifier format");
        ("error.sql_injection", "Invalid input detected");
        ("error.xss_detected", "Invalid content detected");
        (* Auth messages *)
        ("auth.registration_success", "Registration successful");
        ("auth.registration_failed", "Registration failed");
        ("auth.login_success", "Login successful");
        ("auth.login_failed", "Invalid credentials");
        ("auth.logout_success", "Logout successful");
        ("auth.password_reset_sent", "Password reset email sent");
        ("auth.unauthorized", "Unauthorized access");
        (* Ride messages *)
        ("ride.request_success", "Ride requested successfully");
        ("ride.request_failed", "Failed to request ride");
        ("ride.cancelled", "Ride cancelled");
        ("ride.completed", "Ride completed");
        ("ride.no_drivers", "No drivers available");
        (* Driver messages *)
        ("driver.registered", "Driver registered successfully");
        ("driver.verified", "Driver verified");
        ("driver.unavailable", "Driver is unavailable");
        (* General messages *)
        ("general.success", "Operation successful");
        ("general.error", "An error occurred");
        ("general.not_found", "Not found");
        ("general.internal_error", "Internal server error");
      ] );
    ( Fr,
      [
        (* Validation errors *)
        ("error.required", "{field} est requis");
        ("error.invalid_email", "Format d'email invalide");
        ("error.invalid_phone", "Format de téléphone invalide");
        ("error.min_length", "{field} doit contenir au moins {min} caractères");
        ("error.max_length", "{field} doit contenir au plus {max} caractères");
        ("error.invalid_uuid", "Format d'identifiant invalide");
        ("error.sql_injection", "Entrée invalide détectée");
        ("error.xss_detected", "Contenu invalide détecté");
        (* Auth messages *)
        ("auth.registration_success", "Inscription réussie");
        ("auth.registration_failed", "Échec de l'inscription");
        ("auth.login_success", "Connexion réussie");
        ("auth.login_failed", "Identifiants invalides");
        ("auth.logout_success", "Déconnexion réussie");
        ("auth.password_reset_sent", "Email de réinitialisation envoyé");
        ("auth.unauthorized", "Accès non autorisé");
        (* Ride messages *)
        ("ride.request_success", "Course demandée avec succès");
        ("ride.request_failed", "Échec de la demande de course");
        ("ride.cancelled", "Course annulée");
        ("ride.completed", "Course terminée");
        ("ride.no_drivers", "Aucun chauffeur disponible");
        (* Driver messages *)
        ("driver.registered", "Chauffeur enregistré avec succès");
        ("driver.verified", "Chauffeur vérifié");
        ("driver.unavailable", "Chauffeur non disponible");
        (* General messages *)
        ("general.success", "Opération réussie");
        ("general.error", "Une erreur s'est produite");
        ("general.not_found", "Non trouvé");
        ("general.internal_error", "Erreur interne du serveur");
      ] );
  ]

(** Get translation for a key *)
let get_translation ?(lang = default_language) ?(placeholders = []) key =
  let lang_translations =
    match List.assoc_opt lang translations with
    | Some t -> t
    | None -> (
        (* Fallback to default language *)
        match List.assoc_opt default_language translations with
        | Some t -> t
        | None -> [])
  in
  match List.assoc_opt key lang_translations with
  | Some msg ->
      (* Replace placeholders *)
      List.fold_left
        (fun acc (placeholder, value) ->
          Str.global_replace
            (Str.regexp_string ("{" ^ placeholder ^ "}"))
            value acc)
        msg placeholders
  | None -> key

(* Fallback to key itself *)

(** Shorthand function *)
let t = get_translation

(** Format validation error *)
let validation_error ?(lang = default_language) field =
  t ~lang ~placeholders:[ ("field", field) ] "error.required"

(** Format error with placeholders *)
let format_error ?(lang = default_language) key placeholders =
  t ~lang ~placeholders key

(** Get all supported languages *)
let supported_languages = [ En; Fr; Es; De ]

(** Check if language is supported *)
let is_supported lang = List.mem lang supported_languages
