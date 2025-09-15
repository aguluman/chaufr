let () = Dotenv.load ()

open Lwt.Syntax
open Database.Migrations
open Util_database_generated.Generated_list

let get_initial_migrations () = all_migrations
let usage_msg = "migrate <command> [<args>]"

let commands =
  [
    ("init", "Initialize migration system");
    ("status", "Show migration status");
    ("up", "Run pending migrations");
    ("down", "Rollback last migration");
    ("reset", "Reset database (run all down migrations)");
    ("version", "Show current database version");
  ]

let print_usage () =
  Printf.printf "Usage: %s\n\nCommands:\n" usage_msg;
  List.iter (fun (cmd, desc) -> Printf.printf "  %-10s  %s\n" cmd desc) commands;
  Printf.printf "\n"

let handle_error = function
  | Ok result -> result
  | Error err ->
      Printf.eprintf "Error: %s\n" (migration_error_to_string err);
      exit 1

let run_command command =
  let migrations = get_initial_migrations () in

  match command with
  | "init" ->
      let* result = init () in
      handle_error result;
      Printf.printf "Migration system initialized successfully\n";
      Lwt.return ()
  | "status" ->
      let* result = get_migration_status migrations in
      let status = handle_error result in
      Printf.printf "%s\n" status;
      Lwt.return ()
  | "up" ->
      let* result = run_migrations migrations Up in
      handle_error result;
      Printf.printf "All migrations completed successfully\n";
      Lwt.return ()
  | "down" -> (
      let* applied = get_applied_migrations () in
      match handle_error applied with
      | [] ->
          Printf.printf "No migrations to rollback\n";
          Lwt.return ()
      | records ->
          let latest_record = List.hd (List.rev records) in
          let latest_migration =
            List.find (fun m -> m.id = latest_record.migration_id) migrations
          in
          let* result = migrate_down latest_migration in
          handle_error result;
          Printf.printf "Rolled back migration: %s\n" latest_migration.name;
          Lwt.return ())
  | "reset" ->
      let* result = run_migrations migrations Down in
      handle_error result;
      Printf.printf "All migrations rolled back successfully\n";
      Lwt.return ()
  | "version" ->
      let* result = get_current_version () in
      let version = handle_error result in
      Printf.printf "Current database version: %s\n"
        (Option.value version ~default:"None");
      Lwt.return ()
  | _ ->
      Printf.eprintf "Unknown command: %s\n\n" command;
      print_usage ();
      exit 1

let main () =
  let* init_result = Database.Connection.init () in
  match init_result with
  | Error err ->
      Printf.eprintf "Failed to initialize database connection: %s\n"
        (Database.Connection.error_to_string err);
      exit 1
  | Ok () -> (
      match Sys.argv with
      | [| _; command |] -> run_command command
      | [| _ |] ->
          print_usage ();
          exit 1
      | _ ->
          Printf.eprintf "Too many arguments\n\n";
          print_usage ();
          exit 1)

let () = Lwt_main.run (main ())
