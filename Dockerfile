# --- Build stage ---
FROM ocaml/opam:debian-12-ocaml-5.3 AS builder
WORKDIR /app

# System dependencies
RUN sudo apt-get update && sudo apt-get install -y --no-install-recommends \
    libpq-dev pkg-config ca-certificates git && sudo rm -rf /var/lib/apt/lists/*

# Copy opam metadata early for caching
COPY dune-project chaufr.opam ./

# Install dependencies (use opam file)
RUN opam update && opam install -y --deps-only .

# (Optional) explicit ppx helpers if you add them later
RUN opam install -y lwt_ppx || true

# Copy source
COPY . .

# Build (release profile)
RUN dune build --profile=release ./bin/main.exe

# --- Runtime stage ---
FROM debian:bookworm-slim
RUN apt-get update && apt-get install -y --no-install-recommends \
    libpq5 ca-certificates && rm -rf /var/lib/apt/lists/*

# Non-root user
RUN useradd -m -d /home/appuser appuser
WORKDIR /home/appuser

COPY --from=builder /app/_build/default/bin/main.exe ./chaufr

ENV PORT=8080
EXPOSE 8080
USER appuser
CMD ["./chaufr"]