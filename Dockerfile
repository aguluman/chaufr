# --- Build stage ---
FROM ocaml/opam:debian-13-ocaml-5.4 AS builder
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
    libev-dev && \
    sudo rm -rf /var/lib/apt/lists/*

# Copy opam metadata early for caching
COPY dune-project chaufr.opam ./

# Ensure opam environment is active before pin/install
RUN eval $(opam env) && \
    opam update && opam upgrade -y\
    opam pin add -y simple_dotenv.1.0.0 git+https://github.com/Lomig/simple_dotenv.git#05ef4a35eff29784abc3f454ee36163f3ae48747

# Install the transition package explicitly
RUN eval $(opam env) && opam install -y curl ocurl.transition

# Install dependencies (cached when dune-project unchanged)
RUN sudo apt-get update && \
    sudo apt-get install -y --no-install-recommends libargon2-dev && \
    sudo rm -rf /var/lib/apt/lists/* && \
    eval $(opam env) && opam install -y --deps-only .

# Copy source
COPY . .

# Build (release profile) with optimizations
RUN eval $(opam env) && dune build --profile=release ./bin/main.exe ./bin/migrate.exe


# --- Runtime stage ---
FROM debian:trixie-slim

# Runtime dependencies - Includes OpenSSH for Azure Portal SSH
RUN apt-get update && apt-get install -y --no-install-recommends \
    libpq5 \
    ca-certificates \
    libcurl4 \
    libgmp10 \
    libev4 \
    libargon2-1 \
    openssh-server \
    dialog \
    binutils && \
    rm -rf /var/lib/apt/lists/*

# Create SSH directory and set root password for Azure Portal SSH
# Password must be exactly "Docker!" per Azure requirements
RUN mkdir -p /run/sshd && \
    echo "root:Docker!" | chpasswd

# Create profile.d directory for environment variable scripts
RUN mkdir -p /etc/profile.d && chmod 755 /etc/profile.d

# Non-root user for security
RUN useradd -m -d /home/appuser appuser
WORKDIR /home/appuser

# Copy binaries from builder stage with proper ownership
COPY --from=builder --chown=appuser:appuser /app/_build/default/bin/main.exe ./chaufr
COPY --from=builder --chown=appuser:appuser /app/_build/default/bin/migrate.exe ./migrate

# Copy compiled static assets from builder into runtime image so Dream can serve them
COPY --from=builder --chown=appuser:appuser /app/static ./static

# Strip debug symbols and set executable permissions
RUN strip ./chaufr ./migrate && \
    chmod +x ./chaufr ./migrate

# Copy SSH configuration and entrypoint script
COPY sshd_config /etc/ssh/
COPY --chown=appuser:appuser entrypoint.sh ./
RUN chmod +x ./entrypoint.sh

# Azure App Service configuration
ENV PORT=8080
# Use an absolute path to avoid depending on the working directory
ENV STATIC_DIR=/home/appuser/static
EXPOSE 8080 2222

# Use entrypoint script to start SSH and application
ENTRYPOINT ["./entrypoint.sh"]