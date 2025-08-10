# --- Build stage ---
FROM ocaml/opam:debian-12-ocaml-5.3 AS builder
WORKDIR /app

# System dependencies - Added missing libcurl and libgmp
RUN sudo apt-get update && sudo apt-get install -y --no-install-recommends \
    libpq-dev \
    pkg-config \
    ca-certificates \
    git \
    libcurl4-gnutls-dev \
    libgmp-dev && sudo rm -rf /var/lib/apt/lists/*

# Copy opam metadata early for caching
COPY dune-project chaufr.opam ./

# Pin to SPECIFIC commit hash (this will be cached!)
RUN opam update && \
    opam pin add -y simple_dotenv.1.0.0 git+https://github.com/Lomig/simple_dotenv.git#05ef4a35eff29784abc3f454ee36163f3ae48747

# Install dependencies (cached when dune-project unchanged)
RUN opam install -y --deps-only .

#Copy Source
COPY . .

# Build (release profile)
RUN dune build --profile=release ./bin/main.exe

# --- Runtime stage ---
FROM debian:bookworm-slim
RUN apt-get update && apt-get install -y --no-install-recommends \
    libpq5 \
    ca-certificates \
    libcurl4-gnutls \
    libgmp10 && rm -rf /var/lib/apt/lists/*

# Non-root user
RUN useradd -m -d /home/appuser appuser
WORKDIR /home/appuser

COPY --from=builder /app/_build/default/bin/main.exe ./chaufr

ENV PORT=8080
EXPOSE 8080
USER appuser
CMD ["./chaufr"]