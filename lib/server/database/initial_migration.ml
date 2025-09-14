(* Initial schema migration based on sql/init.sql *)

(* helper: load a file into a string, return empty on error *)
let read_file path =
  try
    let ic = open_in_bin path in
    let len = in_channel_length ic in
    let s = really_input_string ic len in
    close_in ic;
    s
  with _ ->
    "" (* fall back to empty string; you can log or raise if preferred *)

let up_sql = read_file "sql/init.sql"

(* optionally provide a separate down file: sql/init_down.sql *)
let down_sql =
  if Sys.file_exists "sql/init_down.sql" then read_file "sql/init_down.sql"
  else ""

let migration_001_initial_schema =
  Migrations.create_migration ~id:"001_initial_schema"
    ~name:"Create initial database schema with users, drivers, and rides tables"
    ~up_sql ~down_sql

let get_initial_migrations () = [ migration_001_initial_schema ]
