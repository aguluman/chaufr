(lang dune 3.20)

(name chaufr)

(generate_opam_files true)

(source
 (github aguluman/chaufr))

(authors "Chukwuma Akunyili")

(maintainers "Chukwuma Akunyili")

(license Proprietary)

(documentation https://aguluman.github.io/chaufr/)

(package
 (name chaufr)
 (synopsis "Peer-to-peer ride-hailing platform")
 (description "MVP for connecting car owners with vetted drivers")
 (depends
  ocaml
 ;bisect_ppx
  dune
  dream
  dream-html
  dream_middleware_ext
  redis-lwt
  uri
  mirage-crypto-rng
  argon2
  logs
  caqti-lwt
  ptime
  caqti-driver-postgresql
  tyxml
  uuidm
  lwt
  lwt_ppx
  simple_dotenv
  yojson
  ppx_deriving
  ppx_deriving_yojson
  webauthn
  opentelemetry
  opentelemetry-client-ocurl
  opentelemetry-lwt
  opentelemetry-cohttp-lwt
  alcotest
  alcotest-lwt)
 (tags
  ("driver-hailing"
   "personal-driver"
   "transportation"
   "ocaml-web"
   "azure-deployment"
   "chauffeur"
   "peer-to-peer")))

; See the complete stanza docs at https://dune.readthedocs.io/en/stable/reference/dune-project/index.html
