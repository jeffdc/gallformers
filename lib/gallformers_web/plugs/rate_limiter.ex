defmodule GallformersWeb.Plugs.RateLimiter do
  @moduledoc """
  Rate limiting plug for API routes.

  Limits requests to 100 per minute per IP address (`:limit` in the
  plug's config, which the test suite, all from one address, raises; a
  `:limit` option overrides both). Returns 429 Too Many Requests with
  Retry-After header when exceeded.

  The counts live in `Buckets`, an ETS table started by the application.
  """

  import Plug.Conn

  defmodule Buckets do
    @moduledoc "Hammer's ETS store of the per-IP request counts."
    use Hammer, backend: :ets
  end

  @rate_limit Application.compile_env(:gallformers, [__MODULE__, :limit], 100)
  @scale_ms :timer.minutes(1)

  def init(opts), do: Keyword.get(opts, :limit, @rate_limit)

  def call(conn, limit) do
    client_ip = get_client_ip(conn)

    case Buckets.hit("api:#{client_ip}", @scale_ms, limit) do
      {:allow, _count} ->
        conn

      {:deny, _retry_after_ms} ->
        conn
        |> put_resp_header("retry-after", "60")
        |> put_resp_content_type("application/json")
        |> send_resp(429, Jason.encode!(%{error: "Rate limit exceeded. Try again later."}))
        |> halt()
    end
  end

  defp get_client_ip(conn) do
    # Check for forwarded headers first (for reverse proxy setups)
    forwarded_for =
      conn
      |> get_req_header("x-forwarded-for")
      |> List.first()

    case forwarded_for do
      nil ->
        conn.remote_ip |> :inet.ntoa() |> to_string()

      forwarded ->
        forwarded
        |> String.split(",")
        |> List.first()
        |> String.trim()
    end
  end
end
