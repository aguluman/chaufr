# Chaufr - AI Coding Agent Instructions

## Project Overview
**Chaufr** is a peer-to-peer chauffeur marketplace built with **OCaml 5.3**, **Dream web framework**, and **PostgreSQL**. It connects car owners with vetted drivers for flexible, cost-effective transportation using modern WebAuthn/Passkey authentication.

## Architecture Principles

### Functional-First OCaml Style
- **Pure functions & immutability**: Prefer `let` bindings, pattern matching, and immutable records
- **Type-driven development**: Design types first using `@@deriving` annotations (`show`, `yojson`)
- **Result/Option types**: Never use exceptions in business logic—use explicit error handling
- **Lwt for async**: All I/O operations use `Lwt.Syntax` with `let*` bindings (not callbacks)

### Three-Layer Architecture
```
Handlers (lib/server/handlers/) → Services (lib/server/services/) → Repository (lib/server/repository/)
                                                                    ↓
                                                            Database (Caqti queries)
```
- **Handlers**: Dream route handlers, request/response transformation, session management
- **Services**: Business logic, UUIDv7 generation, validation, orchestration
- **Repository**: Caqti prepared statements, database queries with `Caqti_request.Infix`

### Database Patterns

#### Caqti Prepared Statements (see `repository/user_queries.ml`)
```ocaml
let insert_user_q =
  Caqti_type.(t6 uuid string string string (option string) (option string) ->! uuid)
  @@ "INSERT INTO users (...) VALUES ($1,$2,$3,$4,$5,$6) RETURNING id"
```
- Use `->!` for single-row results, `->*` for multi-row, `->.` for no results
- Always use parameterized queries (`$1`, `$2`) to prevent SQL injection
- Prefix queries with `let query_name_q` convention

#### UUIDv7 Generation (see `services/user_service.ml`)
```ocaml
let rand_state = Stdlib.Random.State.make_self_init ()
let v7_monotonic = Uuidm.v7_monotonic_gen ~now_ms:Time.posix_now_ms rand_state
```
- Use monotonic UUIDv7 for primary keys (time-ordered, efficient indexing)
- Convert with `Uuidm.to_string` / `Uuidm.of_string`

#### Migration System (see `lib/server/database/migrations.ml`)
```bash
make new-sql                 # Create numbered migration pair
make gen-all-migrations      # Generate OCaml modules from SQL
make migrate-up              # Apply migrations
```
- Migrations are tracked in `schema_migrations` table with checksums
- SQL files in `sql/NNN_name_{up,down}.sql` format
- Auto-generates `lib/server/util/generated/generated_NNN_name.ml` modules

### Session Management & WebAuthn

#### Session Utilities (`lib/server/util/session.ml`)
- **Session timeout**: 24h max age, 1h idle timeout (see `session_max_age`, `session_idle_timeout`)
- **Device fingerprinting**: Generated from User-Agent + Accept headers
- **IP tracking**: Extracts from `X-Forwarded-For` or `X-Real-IP` headers
- **WebAuthn state**: Challenge/user_id stored in session during registration/auth flows

```ocaml
let* result = Util.Session.create_session request user_id  (* Creates session *)
let info = Util.Session.get_session_info request           (* Gets session data *)
```

#### WebAuthn Authentication Flow
1. **Registration Start**: Generate challenge → store in session → return to client
2. **Registration Finish**: Validate attestation → verify challenge → store public key in `passkeys` table
3. **Auth Start**: Generate challenge → fetch passkeys by owner_id → return credential_ids
4. **Auth Finish**: Validate signature → update sign_count → create session

- Lazy-initialized WebAuthn instance: `let get_webauthn () = Lazy.force webauthn_instance`
- Origin from `APP_ORIGIN` env or default to `http://localhost:8080`

### OpenTelemetry Integration

#### Configuration (`lib/server/config/telemetry.ml`)
- **Development**: Uses local collector at `http://localhost:4318/v1/traces`
- **Production/Staging**: Uses Azure Monitor OTLP endpoint from `APPLICATIONINSIGHTS_CONNECTION_STRING`
- **Middleware**: `Config.Telemetry_middleware.telemetry_middleware` wraps Dream handlers

```ocaml
let* result = Config.Telemetry.with_span ~name:"operation_name" 
  ~attrs:[("key", `String "value")] (fun () -> 
    (* traced operation *)
  )
```

#### Running Telemetry Stack (Local Dev)
```bash
docker-compose up postgres otel-collector  # Start dependencies
make telemetry-ports                       # Show service URLs
make telemetry-test                        # Generate test data
```
- Jaeger UI: `http://localhost:16686`
- Prometheus: `http://localhost:9090`

## Development Workflows

### Daily Development
```bash
make build              # Build project (development profile)
make run                # Run with watch mode (auto-rebuilds)
make test               # Run Alcotest suite
make fmt                # Format OCaml + CSS/JS with Prettier
```

### Building for Production
```bash
dune build --profile=release ./bin/main.exe  # Production optimized build
dune clean                                    # Clean build artifacts
```
- Development builds are unoptimized for faster iteration
- Release profile enables optimizations and produces smaller binaries
- Docker build uses `--profile=release` automatically

### Database Operations
```bash
make migrate-status     # Check applied migrations
make migrate-up         # Apply pending migrations
make migrate-down       # Rollback last migration
make new-sql            # Create new migration files (interactive)
```

### Documentation
```bash
make docs-build         # Generate odoc documentation
make copy-odoc          # Copy to _site/ for GitHub Pages
```
- Docs published to https://aguluman.github.io/chaufr/

### Docker Deployment
```dockerfile
# Multi-stage build (Dockerfile):
# 1. OCaml 5.3 builder with opam dependencies, builds with --profile=release
# 2. Debian slim runtime with only libpq5, libcurl4, libev4, libgmp10
```
- **Build command**: `eval $(opam env) && dune build --profile=release ./bin/main.exe`
- **Critical**: Always run `eval $(opam env)` before dune commands in containers
- **Azure Container Registry**: Pushed via GitHub Actions
- **Azure App Service**: Pulls from ACR, exposes on port 8080
- Environment variables: `DATABASE_URL`, `SESSION_SECRET`, `APPLICATIONINSIGHTS_CONNECTION_STRING`

## Code Conventions

### Model Definitions (see `lib/server/models/`)
```ocaml
type t = {
  id : string option;        (* UUIDv7 string, None for unsaved *)
  field : string;
  optional_field : string option;
} [@@deriving show, yojson]  (* Auto-generates to_string, to_yojson, of_yojson *)
```

### Error Handling Pattern
```ocaml
let* result = some_operation () in
match result with
| Ok value -> Lwt.return (Ok processed_value)
| Error (`Query_error msg) -> Lwt.return (Error (`Service_error msg))
```
- Polymorphic variants for errors: `` `Query_error``, `` `Not_found``, `` `Invalid_credentials``
- Use `string_of_query_error` helper to convert to strings

### Handler Response Pattern
```ocaml
let handler request =
  try%lwt
    match%lwt Dream.form ~csrf:false request with
    | `Ok fields -> (* process fields *)
        Dream.json ~status:`OK {|{"success":true,"message":"..."}|}
    | _ -> Dream.json ~status:`Bad_Request {|{"success":false,...}|}
  with exn ->
    Dream.error (fun log -> log "Error: %s" (Printexc.to_string exn));
    Dream.json ~status:`Internal_Server_Error {|{"success":false,...}|}
```

### Logging
```ocaml
Dream.info (fun log -> log "[handler] Action completed: id=%s" id)
Dream.warning (fun log -> log "[handler] Warning: %s" msg)
Dream.error (fun log -> log "[handler] Error: %s" (Printexc.to_string exn))
```

## Critical Files Reference

### Core Infrastructure
- `bin/main.ml`: Application entry point, server initialization, health checks
- `lib/server/database/connection.ml`: Caqti connection pool, health checks
- `lib/server/database/migrations.ml`: Migration engine with checksum validation

### Authentication & Security
- `lib/server/handlers/auth.ml`: Signup/login, WebAuthn registration/authentication
- `lib/server/util/session.ml`: Session lifecycle, device fingerprinting, timeout management
- `lib/server/services/password_service.ml`: Argon2 password hashing
- `lib/server/services/passkey_service.ml`: WebAuthn credential management

### Configuration
- `.env`: Local environment variables (git-ignored)
- `dune-project`: Opam dependencies, package metadata
- `Makefile`: Build/test/migration commands
- `docker-compose.yml`: Local PostgreSQL + OpenTelemetry Collector

## Common Pitfalls

1. **Don't forget `eval $(opam env)`**: Required before `dune` commands in Docker/CI
2. **Connection pool must initialize**: Call `Connection.init()` before `Dream.run`
3. **Session secret must be ≥32 chars**: Checked in `bin/main.ml:get_session_secret()`
4. **WebAuthn origin must match**: Set `APP_ORIGIN` for production (HTTPS required for WebAuthn)
5. **UUID string conversions**: Use `Uuidm.of_string` (returns `option`), not `Uuid.of_string`
6. **Caqti types must match SQL**: `option string` for NULL columns, `uuid` for UUIDs

## Azure Deployment Notes
- **App Service**: Linux container with `PORT=8080` environment variable
- **PostgreSQL**: Managed Azure Database with connection string in `DATABASE_URL`
- **Application Insights**: OTLP endpoint from `APPLICATIONINSIGHTS_CONNECTION_STRING`
- **CI/CD**: GitHub Actions builds Docker image → pushes to ACR → deploys to App Service

## Testing Strategy
- Unit tests in `test/test_database.ml` using Alcotest
- Integration tests connect to real PostgreSQL instance
- Health checks at `/health`, `/health/detailed`, `/diagnostic`

## Current Status (November 2025)
**Active PR #47**: Session management + WebAuthn integration
**Main Branch**: Basic user/driver/ride models, database connection, OpenTelemetry
**Next Steps**: Complete view rendering system (TyXML), PWA manifest, Azure integration
