(lang dune 3.19)

(name chaufr)

(generate_opam_files true)

(source
 (github username/chaufr))

(authors "aguluman <chukwumaakunyili@gmail.com>")

(maintainers "aguluman <chukwumaakunyili@gmail.com>")

(license Proprietary)

(documentation ../chaufr/docs)

(package
 (name chaufr)
 (synopsis "Peer-to-peer luxury ride-hailing platform")
 (description "MVP for connecting car owners with vetted drivers")
 (depends 
  ocaml 
  dune
  dream
  caqti-lwt
  caqti-driver-postgresql
  tyxml
  uuidm
  lwt
  lwt_ppx
  simple_dotenv
  yojson
  ppx_deriving
  ppx_deriving_yojson
  opentelemetry
  opentelemetry-client-ocurl
  opentelemetry-lwt
  alcotest
  alcotest-lwt)
 (tags
  ("driver-hailing" "personal-driver" "luxury-transportation" "ocaml-web" "azure-deployment" "chauffeur" "peer-to-peer")))

; See the complete stanza docs at https://dune.readthedocs.io/en/stable/reference/dune-project/index.html