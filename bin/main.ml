
let () = Dotenv.load ()

let simple_routes = [
  Dream.get "/" (fun _ -> Dream.html "Welcome to Chaufr");
  Dream.get "/health" (fun _ -> Dream.respond ~status:`OK "ok");
]

let () =
  Dream.run
  @@ Dream.logger
  @@ Dream.sql_pool (Sys.getenv "DATABASE_URL")
  @@ Dream.router simple_routes