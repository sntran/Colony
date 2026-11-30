defmodule ColonyWeb.Health do
  @moduledoc """
  `GET /health`: 200 and JSON with the tick of the world, the number of persons, the time
  of the last copy of the world (or null), and the version. A watcher from outside reads
  it (see docs/deploy.md). With no world process, the answer is 503.
  """

  @behaviour Plug

  import Plug.Conn

  @impl true
  def init(opts), do: opts

  @impl true
  def call(%Plug.Conn{method: "GET", path_info: ["health"]} = conn, _opts) do
    {status, body} =
      case Process.whereis(Colony.Server) && Colony.Server.health() do
        %{} = health -> {200, Map.put(health, :version, Colony.Version.version())}
        _ -> {503, %{error: "no world", version: Colony.Version.version()}}
      end

    conn
    |> put_resp_content_type("application/json")
    |> put_resp_header("cache-control", "no-store")
    |> send_resp(status, JSON.encode!(body))
    |> halt()
  end

  def call(conn, _opts), do: conn
end
