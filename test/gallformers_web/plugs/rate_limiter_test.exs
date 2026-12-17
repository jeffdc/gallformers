defmodule GallformersWeb.Plugs.RateLimiterTest do
  @moduledoc """
  Tests for the API rate limiting plug. Each test uses its own client
  address, so its bucket starts empty whatever else has run.
  """
  use GallformersWeb.ConnCase, async: true

  alias GallformersWeb.Plugs.RateLimiter

  defp call(conn, opts), do: RateLimiter.call(conn, RateLimiter.init(opts))

  test "lets requests through up to the limit, then answers 429", %{conn: conn} do
    conn = %{conn | remote_ip: {10, 0, 0, 1}}

    for _ <- 1..3 do
      refute call(conn, limit: 3).halted
    end

    denied = call(conn, limit: 3)

    assert %{halted: true, status: 429} = denied
    assert get_resp_header(denied, "retry-after") == ["60"]

    assert Jason.decode!(denied.resp_body) == %{
             "error" => "Rate limit exceeded. Try again later."
           }
  end

  test "counts each client address separately", %{conn: conn} do
    first = %{conn | remote_ip: {10, 0, 0, 2}}
    second = %{conn | remote_ip: {10, 0, 0, 3}}

    refute call(first, limit: 1).halted
    assert call(first, limit: 1).halted == true
    refute call(second, limit: 1).halted
  end

  test "counts by the first X-Forwarded-For address", %{conn: conn} do
    forwarded =
      conn
      |> Map.put(:remote_ip, {10, 0, 0, 4})
      |> put_req_header("x-forwarded-for", "203.0.113.9, 10.0.0.4")

    refute call(forwarded, limit: 1).halted
    assert call(%{conn | remote_ip: {203, 0, 113, 9}}, limit: 1).halted == true
  end
end
