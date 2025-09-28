#!/usr/bin/env bash
set -euo pipefail
# Generate an OCaml migration module from SQL files.

if [ "$#" -lt 4 ]; then
  echo "Usage: $0 <id> <name> <up.sql> <out.ml-or-dir> [down.sql]" >&2
  exit 2
fi

id="$1"
name="$2"
up_sql="$3"
out_arg="$4"
down_sql="${5:-}"

# strip leading zeros and prefix from id: "001_initial_schema" -> "1_initial_schema"
module_suffix=$(printf "%s" "$id" | sed -E 's/^0*([0-9]+)_/\1_/')

# Create the simple filename format: "generated_1_initial_schema"
file_basename="generated_${module_suffix}"
module_name="Generated_${module_suffix}"

# Determine final out_ml path:
if [[ "$out_arg" == *.ml ]]; then
  out_ml="$out_arg"
else
  # Default to new utils directory if out_arg is a directory or unspecified
  out_dir="${out_arg:-lib/server/util/generated}"
  mkdir -p "$out_dir"
  out_ml="${out_dir%/}/${file_basename}.ml"
fi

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
escape_for_ocaml_literal() {
  printf "%s" "$1" | sed 's/|}/|}\\}/g'
}

up_esc=$(escape_for_ocaml_literal "$up_contents")
down_esc=$(escape_for_ocaml_literal "$down_contents")

# Write module (module name keeps uppercase, file name is lowercase)
cat > "$out_ml" <<EOF
(* Generated migration module: $id *)

(* WARNING: This file is generated. Do not edit by hand. *)

open Database
module $module_name = struct
  let up_sql = {|$up_esc|}

  let down_sql = {|$down_esc|}

  let migration_$id =
    Migrations.create_migration ~id:"$id"
      ~name:"$name"
      ~up_sql ~down_sql

  let get_initial_migrations () = [ migration_$id ]
end
EOF

echo "Wrote $out_ml"

# Automatically add the new module to the Dune file's modules list (before generated_list), but only if not already present
dune_file="$(dirname "$out_ml")/dune"
if [ -f "$dune_file" ]; then
  if ! grep -q "^  $file_basename$" "$dune_file"; then
    # Insert the new module with proper indentation (2 spaces) before generated_list
    sed -i "/generated_list/i\\  $file_basename" "$dune_file"
    echo "Updated $dune_file with new module $file_basename"
  else
    echo "Module $file_basename already in $dune_file, skipping"
  fi
fi

# Update generated_list.ml in same directory (append open, but update_generated_list.sh will clean it up)
list_file="$(dirname "$out_ml")/generated_list.ml"
if [ ! -f "$list_file" ]; then
  cat > "$list_file" <<EOF
(* Auto-generated list of migration modules. Do not edit by hand. *)

EOF
fi

# Append an open for the new module (idempotency not enforced here, as update_generated_list.sh handles it)
cat >> "$list_file" <<EOF
open $module_name
EOF

echo "Updated $list_file"