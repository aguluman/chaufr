#!/usr/bin/env bash
set -euo pipefail
# Generate an OCaml migration module from SQL files.
# Usage: gen_migration.sh <id> <name> <up.sql> <out.ml> [down.sql]

if [ "$#" -lt 4 ]; then
  echo "Usage: $0 <id> <name> <up.sql> <out.ml> [down.sql]" >&2
  exit 2
fi

id="$1"
name="$2"
up_sql="$3"
out_ml="$4"
down_sql="${5:-}"

mkdir -p "$(dirname "$out_ml")"

# Read files safely, fall back to empty string if missing
read_file() {
  local f="$1"
  if [ -f "$f" ]; then
    sed 's/|}/|}\}/g' "$f" || true
  else
    echo ""
  fi
}

up_contents=$(read_file "$up_sql")
down_contents=""
if [ -n "$down_sql" ]; then
  down_contents=$(read_file "$down_sql")
fi

# Escape any sequence that would prematurely close the {| |} literal by replacing "|}" with "|}\}" inside the SQL.
# (sed above tries to handle but keep replacement defensive)
escape_for_ocaml_literal() {
  printf "%s" "$1" | sed 's/|}/|}\\}/g'
}

up_esc=$(escape_for_ocaml_literal "$up_contents")
down_esc=$(escape_for_ocaml_literal "$down_contents")

cat > "$out_ml" <<EOF
(* Generated migration module: $id *)

(* WARNING: This file is generated. Do not edit by hand. *)

let up_sql = {|$up_esc|}

let down_sql = {|$down_esc|}

let migration_$id =
  Migrations.create_migration ~id:"$id"
    ~name:"$name"
    ~up_sql ~down_sql

let get_initial_migrations () = [ migration_$id ]

EOF

echo "Wrote $out_ml"
