#!/usr/bin/env bash
set -euo pipefail

generated_dir="lib/server/util/generated"
list_file="$generated_dir/generated_list.ml"

# Remove old list
rm -f "$list_file"

# Generate new list
cat > "$list_file" <<EOF
(* Auto-generated list of migration modules. Do not edit by hand. *)

EOF

# Sort files by their numeric prefix
files=()
for file in "$generated_dir"/*.ml; do
  if [ -f "$file" ] && [[ "$file" != *generated_list.ml ]]; then
    files+=("$file")
  fi
done

# Sort files by numeric prefix
IFS=$'\n' sorted_files=($(sort -V <<<"${files[*]}"))
unset IFS

migration_calls=""
for file in "${sorted_files[@]}"; do
  if [[ "$file" != *generated_list.ml ]]; then
    # Get the basename without extension but preserve capitalization
    base=$(basename "$file" .ml)
    
    # Ensure the module name is properly capitalized (Generated_ not generated_)
    if [[ "$base" =~ ^generated_ ]]; then
      base="Generated_${base#generated_}"
    fi
    
    cat >> "$list_file" <<EOF
open $base
EOF
    migration_calls="$migration_calls $base.get_initial_migrations () ;"
  fi
done

# Add the collected list with proper formatting
cat >> "$list_file" <<EOF

let all_migrations = List.concat [$migration_calls]
EOF

echo "Generated $list_file"

# Format the generated file
make fmt