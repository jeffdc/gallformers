defmodule GallformersWeb.Plugs.ContentSecurityPolicy do
  @moduledoc """
  Adds a per-request nonce to the Content-Security-Policy, for the
  third-party pages whose inline scripts need one (LiveDashboard, Oban Web,
  Swagger UI).

  The policy itself is the router's literal, passed to
  `put_secure_browser_headers` and enforced on every page; this plug runs
  after it. It puts the nonce in `script-src` and in
  `conn.assigns.csp_nonce`, where the pages' `csp_nonce_assign_key` option
  finds it, and adds the `:sources` option's hosts to `script-src` and
  `style-src`. `style-src` gets no nonce: one would turn off its
  `'unsafe-inline'`.
  """

  import Plug.Conn

  @header "content-security-policy"

  def init(opts), do: Keyword.get(opts, :sources, [])

  def call(conn, sources) do
    nonce = 16 |> :crypto.strong_rand_bytes() |> Base.url_encode64(padding: false)

    policy =
      case get_resp_header(conn, @header) do
        [policy] -> policy
        [] -> raise "#{inspect(__MODULE__)} runs after put_secure_browser_headers sets the policy"
      end

    policy =
      policy
      |> add_sources("script-src", ["'nonce-#{nonce}'" | sources])
      |> add_sources("style-src", sources)

    conn
    |> assign(:csp_nonce, nonce)
    |> put_resp_header(@header, policy)
  end

  defp add_sources(policy, _directive, []), do: policy

  defp add_sources(policy, directive, sources) do
    policy
    |> String.split(";", trim: true)
    |> Enum.map_join(";", fn part ->
      case String.split(part) do
        [^directive | _] -> Enum.join([part | sources], " ")
        _ -> part
      end
    end)
  end
end
