# --- Build stage ---
FROM ocaml/opam:debian-12-ocaml-5.3 AS builder
WORKDIR /app

# System dependencies - Build tools for Azure Container Registry
RUN sudo apt-get update && sudo apt-get install -y --no-install-recommends \
    libpq-dev \
    pkg-config \
    ca-certificates \
    git \
    libcurl4-openssl-dev \
    libffi-dev \
    libgmp-dev \
    libev-dev && sudo rm -rf /var/lib/apt/lists/*

# Copy opam metadata early for caching
COPY dune-project chaufr.opam ./

# Ensure opam environment is active before pin/install
RUN eval $(opam env) && \
    opam update && \
    opam pin add -y simple_dotenv.1.0.0 git+https://github.com/Lomig/simple_dotenv.git#05ef4a35eff29784abc3f454ee36163f3ae48747

# Install the transition package explicitly
RUN eval $(opam env) && opam install -y curl ocurl.transition

# Install dependencies (cached when dune-project unchanged)
# Ensure system libs required by some OPAM packages are present
RUN sudo apt-get update && \
    sudo apt-get install -y --no-install-recommends libargon2-dev && \
    sudo rm -rf /var/lib/apt/lists/* && \
    eval $(opam env) && opam install -y --deps-only .

# Copy source
COPY . .

# Build (release profile) - Fixed: Activate opam environment first
RUN eval $(opam env) && dune build --profile=release ./bin/main.exe

# --- Runtime stage ---
FROM debian:bookworm-slim

# Runtime dependencies - Include libev for runtime
RUN apt-get update && apt-get install -y --no-install-recommends \
    libpq5 \
    ca-certificates \
    libcurl4 \
    libgmp10 \
    libev4 && rm -rf /var/lib/apt/lists/*

# Non-root user for security
RUN useradd -m -d /home/appuser appuser
WORKDIR /home/appuser

# Copy binary from builder stage
COPY --from=builder /app/_build/default/bin/main.exe ./chaufr

# Azure App Service configuration
ENV PORT=8080
EXPOSE 8080
USER appuser
CMD ["./chaufr"]