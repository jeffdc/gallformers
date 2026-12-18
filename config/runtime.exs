import Config

# config/runtime.exs is executed for all environments, including
# during releases. It is executed after compilation and before the
# system starts, so it is typically used to load production configuration
# and secrets from environment variables or elsewhere. Do not define
# any compile-time configuration in here, as it won't be applied.
# The block below contains prod specific runtime configuration.

# ## Using releases
#
# If you use `mix release`, you need to explicitly enable the server
# by passing the PHX_SERVER=true when you start it:
#
#     PHX_SERVER=true bin/gallformers start
#
# Alternatively, you can use `mix phx.gen.release` to generate a `bin/server`
# script that automatically sets the env var above.
if System.get_env("PREVIEW_DEPLOY") do
  config :gallformers, :preview_deploy, true
end

if System.get_env("PHX_SERVER") do
  config :gallformers, GallformersWeb.Endpoint, server: true
end

# Enable server for E2E tests (evaluated at runtime, not compile-time)
if System.get_env("GALLFORMERS_E2E") == "1" do
  config :gallformers, GallformersWeb.Endpoint, server: true
end

# Only override port/bind if env vars are explicitly set (don't interfere with test config)
if port = System.get_env("PORT") do
  config :gallformers, GallformersWeb.Endpoint, http: [port: String.to_integer(port)]
end

if System.get_env("PHX_BIND") == "0.0.0.0" do
  config :gallformers, GallformersWeb.Endpoint, http: [ip: {0, 0, 0, 0}]
end

# Auth0 configuration
# Development needs none: admin login uses the dev auth bypass (config/dev.exs).
# In production, these are set as Fly secrets
# Note: callback_url is set in prod.exs (compile-time) because Ueberauth.init runs at compile time
if auth0_domain = System.get_env("AUTH0_DOMAIN") do
  config :ueberauth, Ueberauth.Strategy.Auth0.OAuth,
    domain: auth0_domain,
    client_id: System.get_env("AUTH0_CLIENT_ID"),
    client_secret: System.get_env("AUTH0_CLIENT_SECRET")
end

# AWS S3 configuration for image uploads
# Uses separate PUT-only credentials for upload security
if s3_access_key = System.get_env("S3_PUT_AWS_ACCESS_KEY_ID") do
  config :ex_aws,
    access_key_id: s3_access_key,
    secret_access_key: System.get_env("S3_PUT_AWS_SECRET_ACCESS_KEY")
end

# S3 image prefix for preview deploys
# When set, new uploads go to "preview/gall/..." instead of "gall/..."
# Existing images in the DB still resolve from their original paths
if s3_image_prefix = System.get_env("S3_IMAGE_PREFIX") do
  config :gallformers, :s3_image_prefix, s3_image_prefix
end

if config_env() == :prod do
  # Structured JSON logging for all Logger output in production.
  # Must be in runtime.exs (not prod.exs) because LoggerJSON needs to be
  # compiled before its formatter function can be called.
  config :logger, :default_handler, formatter: LoggerJSON.Formatters.Basic.new(metadata: :all)

  database_url =
    System.get_env("DATABASE_URL") ||
      raise """
      environment variable DATABASE_URL is missing.
      For example: ecto://USER:PASS@HOST/gallformers
      """

  maybe_ipv6 = if System.get_env("ECTO_IPV6") in ~w(true 1), do: [:inet6], else: []

  config :gallformers, Gallformers.Repo,
    url: database_url,
    pool_size: String.to_integer(System.get_env("POOL_SIZE") || "10"),
    socket_options: maybe_ipv6

  # WCVP database: same Postgres cluster, different database name
  wcvp_url = String.replace(database_url, ~r"/[^/?]+(\?|$)", "/wcvp\\1")

  config :gallformers, Gallformers.Repo.WCVP,
    url: wcvp_url,
    pool_size: 2,
    socket_options: maybe_ipv6

  # The secret key base is used to sign/encrypt cookies and other secrets.
  # A default value is used in config/dev.exs and config/test.exs but you
  # want to use a different value for prod and you most likely don't want
  # to check this value into version control, so we use an environment
  # variable instead.
  secret_key_base =
    System.get_env("SECRET_KEY_BASE") ||
      raise """
      environment variable SECRET_KEY_BASE is missing.
      You can generate one by calling: mix phx.gen.secret
      """

  host = System.get_env("PHX_HOST") || "example.com"

  config :gallformers, :dns_cluster_query, System.get_env("DNS_CLUSTER_QUERY")

  # Boundary tiles URL. Production serves via CloudFront at /tiles/*.
  # Preview must use the full production URL (cross-origin, CORS enabled).
  # Override with TILES_URL env var if needed.
  config :gallformers,
    tiles_url: System.get_env("TILES_URL", "/tiles/boundaries.pmtiles")

  config :gallformers, GallformersWeb.Endpoint,
    url: [host: host, port: 443, scheme: "https"],
    http: [
      # Enable IPv6 and bind on all interfaces.
      # Set it to  {0, 0, 0, 0, 0, 0, 0, 1} for local network only access.
      # See the documentation on https://hexdocs.pm/bandit/Bandit.html#t:options/0
      # for details about using IPv6 vs IPv4 and loopback vs public addresses.
      ip: {0, 0, 0, 0, 0, 0, 0, 0},
      port: String.to_integer(System.get_env("PORT") || "4000")
    ],
    secret_key_base: secret_key_base,
    # Allow WebSocket connections from CloudFront and production domains.
    # CloudFront proxies requests with Origin header set to the viewer's domain,
    # which differs from PHX_HOST (gallformers.fly.dev).
    check_origin: [
      "//gallformers.org",
      "//www.gallformers.org",
      "//gallformers.com",
      "//www.gallformers.com",
      "//gallformers.fly.dev",
      "//gallformers-preview.fly.dev",
      "//*.cloudfront.net"
    ]

  # ## SSL Support
  #
  # To get SSL working, you will need to add the `https` key
  # to your endpoint configuration:
  #
  #     config :gallformers, GallformersWeb.Endpoint,
  #       https: [
  #         ...,
  #         port: 443,
  #         cipher_suite: :strong,
  #         keyfile: System.get_env("SOME_APP_SSL_KEY_PATH"),
  #         certfile: System.get_env("SOME_APP_SSL_CERT_PATH")
  #       ]
  #
  # The `cipher_suite` is set to `:strong` to support only the
  # latest and more secure SSL ciphers. This means old browsers
  # and clients may not be supported. You can set it to
  # `:compatible` for wider support.
  #
  # `:keyfile` and `:certfile` expect an absolute path to the key
  # and cert in disk or a relative path inside priv, for example
  # "priv/ssl/server.key". For all supported SSL configuration
  # options, see https://hexdocs.pm/plug/Plug.SSL.html#configure/1
  #
  # We also recommend setting `force_ssl` in your config/prod.exs,
  # ensuring no data is ever sent via http, always redirecting to https:
  #
  #     config :gallformers, GallformersWeb.Endpoint,
  #       force_ssl: [hsts: true]
  #
  # Check `Plug.SSL` for all available options in `force_ssl`.

  # Persist all logs to disk on the persistent volume.
  # Size-based rotation: 50 MB per file × 20 files = 1 GB max.
  # Includes request logs (via LoggerJSON.Plug), errors, Postgrex events, etc.
  unless System.get_env("PREVIEW_DEPLOY") do
    config :gallformers, :logger, [
      {:handler, :file_log, :logger_std_h,
       %{
         config: %{
           file: ~c"/data/logs/app.log",
           max_no_bytes: 52_428_800,
           max_no_files: 20,
           compress_on_rotate: true
         },
         formatter: LoggerJSON.Formatters.Basic.new(metadata: :all)
       }}
    ]
  end
end
