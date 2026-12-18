defmodule GallformersWeb.CspReportController do
  @moduledoc """
  Logs what the Content-Security-Policy blocked, one warning per violation,
  so a blocked script shows up in the logs; nothing is stored. Browsers
  send the policy's `report-uri` reports as an `application/csp-report`
  object, which no body parser reads, so it is read here; one sent as
  `application/json` arrives parsed.
  """
  use GallformersWeb, :controller

  require Logger

  @max_body 64_000
  @max_field 500

  def create(conn, %{"csp-report" => %{} = report}) do
    log(report)
    send_resp(conn, 204, "")
  end

  def create(conn, _params) do
    case read_body(conn, length: @max_body) do
      {:ok, body, conn} ->
        with {:ok, %{"csp-report" => %{} = report}} <- Jason.decode(body) do
          log(report)
        end

        send_resp(conn, 204, "")

      {:more, _partial, conn} ->
        send_resp(conn, 413, "")

      {:error, _reason} ->
        send_resp(conn, 400, "")
    end
  end

  defp log(report) do
    directive = report["effective-directive"] || report["violated-directive"]

    where =
      if report["source-file"],
        do: " (#{field(report["source-file"])}:#{field(report["line-number"])})"

    Logger.warning(
      "CSP violation: #{field(directive)} blocked #{field(report["blocked-uri"])} " <>
        "on #{field(report["document-uri"])}#{where}"
    )
  end

  # A report is whatever the client sent: cut it short, on one line.
  defp field(value) when is_binary(value),
    do: value |> String.slice(0, @max_field) |> String.replace(~r/[[:cntrl:]]/u, " ")

  defp field(value) when is_integer(value), do: Integer.to_string(value)
  defp field(_value), do: "?"
end
