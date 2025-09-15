open Migrations

let read_file path =
  try
    let ic = open_in_bin path in
    let len = in_channel_length ic in
    let s = really_input_string ic len in
    close_in ic;
    s
  with _ -> ""

let ends_with s suf =
  let ls = String.length s and lq = String.length suf in
  ls >= lq && String.sub s (ls - lq) lq = suf

let sql_dir = "sql"

let make_migration_from_files up_fname =
  let base = Filename.chop_suffix up_fname ".sql" in
  let id =
    if ends_with base "_up" then String.sub base 0 (String.length base - 3)
    else base
  in
  let up_path = Filename.concat sql_dir up_fname in
  let down_path = Filename.concat sql_dir (id ^ "_down.sql") in
  let up_sql = read_file up_path in
  let down_sql =
    if Sys.file_exists down_path then read_file down_path else ""
  in
  create_migration ~id ~name:id ~up_sql ~down_sql

let get_initial_migrations () =
  let files = try Array.to_list (Sys.readdir sql_dir) with _ -> [] in
  files
  |> List.filter (fun f -> ends_with f "_up.sql")
  |> List.sort String.compare
  |> List.map make_migration_from_files
