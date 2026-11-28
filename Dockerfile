# Gallformers V2 - Phoenix Dockerfile
# Multi-stage build for Phoenix release

# Stage 0: Install JS production dependencies in isolation.
# Running npm ci here (rather than copying the npm binary into the builder stage)
# avoids breakage when node:22-alpine updates npm's internal layout.
FROM node:22-alpine AS assets
WORKDIR /assets
COPY assets/package.json assets/package-lock.json ./
RUN npm ci --omit=dev

# Stage 1: Build Elixir release
# Keep Elixir/OTP identical to CI and the dev toolchain (matter 9380).
FROM hexpm/elixir:1.19.6-erlang-28.5.0.8-alpine-3.24.3 AS builder

# Install build dependencies
# vix (image processing NIF) is compiled against Alpine's libvips instead of
# downloading precompiled binaries from GitHub: OTP >= 28.5.0.6 httpc rejects
# GitHub's release redirects (headers > 10240 bytes), and vix/elixir_make don't
# raise max_header_size. Needs vips-dev + pkgconf here and vips at runtime.
RUN apk add --no-cache build-base git pkgconf vips-dev
ENV VIX_COMPILATION_MODE=PLATFORM_PROVIDED_LIBVIPS

WORKDIR /app

# Install hex + rebar
RUN mix local.hex --force && \
    mix local.rebar --force

# Set build ENV
ENV MIX_ENV=prod

# Install mix dependencies
COPY mix.exs mix.lock ./
RUN mix deps.get --only $MIX_ENV
RUN mkdir config

# Copy compile-time config files
COPY config/config.exs config/${MIX_ENV}.exs config/
RUN mix deps.compile

# node_modules and Tailwind come before the application code, so a code change
# doesn't redo them.

# Pull the pre-built node_modules from the assets stage.
COPY --from=assets /assets/node_modules ./assets/node_modules

# Tailwind has the same httpc/GitHub download problem as vix (see above), so
# place the binary where the tailwind package looks for it (_build/tailwind-<target>);
# it then skips its own download. Keep the version in sync with `config :tailwind`
# in config/config.exs.
ADD https://github.com/tailwindlabs/tailwindcss/releases/download/v4.1.12/tailwindcss-linux-x64-musl /app/_build/tailwind-linux-x64-musl
RUN echo "a8a1926a2951a5da0684c568d612bc0a590600334d3a85d0e63ea90ac7ced2e5  /app/_build/tailwind-linux-x64-musl" | sha256sum -c - && \
    chmod +x /app/_build/tailwind-linux-x64-musl

# Copy application code
COPY lib lib
COPY priv priv
COPY assets assets
COPY API_VERSION API_VERSION

# Copy release overlays (server, migrate scripts)
COPY rel rel

# Copy runtime config
COPY config/runtime.exs config/

# Compile first (needed for colocated hooks)
RUN mix compile

# Build assets (esbuild is installed via mix from npm; tailwind is placed above)
RUN mix assets.deploy

# Build the release
RUN mix release

# Stage 2: Runtime
# Must match the builder's Alpine version: ERTS links against its musl/OpenSSL/ncurses.
FROM alpine:3.24.3 AS runtime

# Runtime dependencies
# vips is needed for image processing (resizing variants)
# curl is needed for downloading data files from S3 on first boot
RUN apk add --no-cache libstdc++ openssl ncurses-libs su-exec vips curl

# Install Typst for PDF generation of identification keys
ADD https://github.com/typst/typst/releases/download/v0.15.1/typst-x86_64-unknown-linux-musl.tar.xz /tmp/typst.tar.xz
RUN echo "a6d077d0a95eed5a2eba715b2dae06be954f624ccbf85758a03f389ded33118c  /tmp/typst.tar.xz" | sha256sum -c - && \
    tar -C /usr/local/bin -xf /tmp/typst.tar.xz --strip-components=1 typst-x86_64-unknown-linux-musl/typst && rm /tmp/typst.tar.xz

WORKDIR /app

# Create non-root user
RUN addgroup -g 1000 gallformers && \
    adduser -u 1000 -G gallformers -s /bin/sh -D gallformers

# Copy release from builder
COPY --from=builder --chown=gallformers:gallformers /app/_build/prod/rel/gallformers ./

# Create data directory
RUN mkdir -p /data && chown gallformers:gallformers /data

# Copy entrypoint script (runs as root to fix permissions, then drops to gallformers)
COPY --chmod=755 docker-entrypoint.sh /app/docker-entrypoint.sh

ENV HOME=/app

EXPOSE 4000

# Run entrypoint as root - it fixes permissions then drops to gallformers user
CMD ["/app/docker-entrypoint.sh"]
