defmodule GallformersWeb.ContentSecurityPolicyTest do
  # The policy is the router's literal, enforced with a report endpoint; the
  # plug adds a nonce only on the third-party pages that need one.
  use GallformersWeb.ConnCase, async: false

  import ExUnit.CaptureLog
  import GallformersWeb.AdminLiveHelpers

  defp policy(conn) do
    [header] = get_resp_header(conn, "content-security-policy")

    for directive <- String.split(header, ";", trim: true), into: %{} do
      [name | sources] = String.split(directive)
      {name, sources}
    end
  end

  defp nonce(conn) do
    [nonce] =
      for "'nonce-" <> rest <- policy(conn)["script-src"], do: String.trim_trailing(rest, "'")

    nonce
  end

  describe "the policy on the site's pages" do
    setup %{conn: conn}, do: %{conn: get(conn, ~p"/")}

    test "is enforced, not report-only", %{conn: conn} do
      assert [_] = get_resp_header(conn, "content-security-policy")
      assert get_resp_header(conn, "content-security-policy-report-only") == []
    end

    test "allows scripts only from the site and the theme-init script, by its hash", %{conn: conn} do
      [_, theme_init] =
        Regex.run(~r{<script id="theme-init"[^>]*>(.*?)</script>}s, html_response(conn, 200))

      hash = :sha256 |> :crypto.hash(theme_init) |> Base.encode64()

      assert policy(conn)["script-src"] == ["'self'", "'sha256-#{hash}'"]
      assert policy(conn)["default-src"] == ["'none'"]
      assert policy(conn)["object-src"] == ["'none'"]
      assert policy(conn)["frame-ancestors"] == ["'none'"]
    end

    test "allows images from the images CDN, iNaturalist and upload previews", %{conn: conn} do
      img_src = policy(conn)["img-src"]

      assert Application.fetch_env!(:gallformers, :images)[:cdn_url] in img_src
      assert "https://inaturalist-open-data.s3.amazonaws.com" in img_src
      assert "https://static.inaturalist.org" in img_src
      assert "blob:" in img_src
    end

    test "sends violations to the report endpoint", %{conn: conn} do
      assert policy(conn)["report-uri"] == ["/csp-reports"]
    end
  end

  # Oban Web's page isn't rendered here: it needs Oban.Met, which the test
  # environment doesn't run.
  describe "the third-party pages" do
    setup %{conn: conn} do
      {conn, _user} = log_in_admin(conn, "Sam Super", ["superadmin"])
      %{conn: conn}
    end

    test "LiveDashboard's scripts carry the request's nonce", %{conn: conn} do
      conn = get(conn, "/admin/dashboard/home")
      html = html_response(conn, 200)

      assert html =~ ~s(<script nonce="#{nonce(conn)}">)
    end

    test "Swagger UI's script carries the nonce and its bundle loads from cdnjs", %{conn: conn} do
      conn = get(conn, "/api/docs")
      html = html_response(conn, 200)

      assert html =~ ~s(<script nonce="#{nonce(conn)}">)
      assert "https://cdnjs.cloudflare.com" in policy(conn)["script-src"]
      assert "https://cdnjs.cloudflare.com" in policy(conn)["style-src"]
    end

    test "the site's own pages carry no nonce", %{conn: conn} do
      conn = get(conn, ~p"/")

      refute Enum.any?(policy(conn)["script-src"], &String.starts_with?(&1, "'nonce-"))
    end
  end

  describe "the report endpoint" do
    test "logs a violation", %{conn: conn} do
      report = %{
        "csp-report" => %{
          "document-uri" => "https://gallformers.org/gall/1",
          "violated-directive" => "img-src",
          "blocked-uri" => "https://example.com/x.jpg"
        }
      }

      log =
        capture_log(fn ->
          conn =
            conn
            |> put_req_header("content-type", "application/csp-report")
            |> post("/csp-reports", Jason.encode!(report))

          assert response(conn, 204)
        end)

      assert log =~ "CSP violation"
      assert log =~ "img-src"
      assert log =~ "https://example.com/x.jpg"
      assert log =~ "https://gallformers.org/gall/1"
    end

    test "logs a report sent as JSON", %{conn: conn} do
      report = %{"csp-report" => %{"violated-directive" => "font-src", "blocked-uri" => "data"}}

      log =
        capture_log(fn ->
          conn =
            conn
            |> put_req_header("content-type", "application/json")
            |> post("/csp-reports", Jason.encode!(report))

          assert response(conn, 204)
        end)

      assert log =~ "font-src blocked data"
    end

    test "refuses a body over 64 KB", %{conn: conn} do
      conn =
        conn
        |> put_req_header("content-type", "application/csp-report")
        |> post("/csp-reports", String.duplicate("x", 70_000))

      assert response(conn, 413)
    end
  end

  test "no template has an inline event handler, which the policy blocks" do
    offenders =
      for path <- Path.wildcard("{lib,dev}/**/*.{ex,heex}"),
          {line, number} <- path |> File.read!() |> String.split("\n") |> Enum.with_index(1),
          line =~ ~r/\son[a-z]+=["{]/,
          do: "#{path}:#{number}"

    assert offenders == []
  end
end
