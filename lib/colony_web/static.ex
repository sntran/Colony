defmodule ColonyWeb.Static do
  @moduledoc """
  Sends the files of the page.

  There is no build step. This plug reads a file, compresses it with gzip, and keeps the
  result in memory. If the file changes, the plug reads it again.

  The server also makes some files: the icons (from `priv/static/icon.svg`, see
  `Colony.Icon`), the web manifest (with the name of the game), and the service worker
  (with the version and the list of the files of the page).
  """

  @behaviour Plug

  import Plug.Conn

  @types %{
    ".html" => "text/html; charset=utf-8",
    ".js" => "text/javascript; charset=utf-8",
    ".mjs" => "text/javascript; charset=utf-8",
    ".svg" => "image/svg+xml",
    ".png" => "image/png",
    ".webmanifest" => "application/manifest+json"
  }

  @impl true
  def init(opts), do: opts

  @impl true
  def call(%Plug.Conn{method: method} = conn, _opts) when method in ["GET", "HEAD"] do
    case conn.path_info do
      ["icons", name] -> send_made(conn, name, fn -> Colony.Icon.png(name) end)
      ["manifest.webmanifest"] -> send_made(conn, "manifest.webmanifest", &manifest/0)
      ["sw.js"] -> send_made(conn, "sw.js", &service_worker/0)
      path_info -> send_path(conn, file(path_info))
    end
  end

  def call(conn, _opts), do: conn

  defp send_path(conn, nil), do: conn
  defp send_path(conn, path), do: send_file(conn, path)

  # Only these paths give a file.
  defp file([]), do: Application.app_dir(:colony, "priv/static/index.html")
  defp file(["privacy"]), do: Application.app_dir(:colony, "priv/static/privacy.html")
  defp file(["privacy.html"]), do: Application.app_dir(:colony, "priv/static/privacy.html")
  defp file(["icon.svg"]), do: Application.app_dir(:colony, "priv/static/icon.svg")

  defp file(["js", name]) do
    if name =~ ~r/^[a-z_]+\.js$/, do: Application.app_dir(:colony, "priv/static/js/#{name}")
  end

  defp file(["vendor", "phoenix.mjs"]), do: Application.app_dir(:phoenix, "priv/static/phoenix.mjs")
  defp file(_), do: nil

  # A file that the server makes. It stays in memory.
  defp send_made(conn, name, make) do
    key = {__MODULE__, :made, name}

    entry =
      case :persistent_term.get(key, nil) do
        nil ->
          case make.() do
            nil ->
              nil

            plain ->
              etag = ~s("#{Base.encode16(:crypto.hash(:md5, plain), case: :lower)}")
              entry = %{plain: plain, gzip: :zlib.gzip(plain), etag: etag}
              :persistent_term.put(key, entry)
              entry
          end

        entry ->
          entry
      end

    if entry, do: send_entry(conn, name, entry), else: conn
  end

  # The web manifest: the name, the icons, the colors and both orientations.
  defp manifest do
    name = Colony.Version.name()

    JSON.encode!(%{
      name: name,
      short_name: name,
      start_url: "/",
      scope: "/",
      display: "fullscreen",
      orientation: "any",
      background_color: "#a8ccc8",
      theme_color: "#2c6a70",
      icons: [
        %{src: "/icons/icon-192.png", sizes: "192x192", type: "image/png"},
        %{src: "/icons/icon-512.png", sizes: "512x512", type: "image/png"},
        %{
          src: "/icons/icon-maskable-512.png",
          sizes: "512x512",
          type: "image/png",
          purpose: "maskable"
        }
      ]
    })
  end

  # The service worker, with the version and the list of the files of the page.
  defp service_worker do
    static = Application.app_dir(:colony, "priv/static")

    js =
      static |> Path.join("js/*.js") |> Path.wildcard() |> Enum.map(&("/js/" <> Path.basename(&1)))

    files =
      ["/", "/privacy.html", "/manifest.webmanifest", "/vendor/phoenix.mjs", "/icon.svg"] ++
        Enum.sort(js) ++
        for(
          name <- ~w(icon-180.png icon-192.png icon-512.png icon-maskable-512.png),
          do: "/icons/" <> name
        )

    static
    |> Path.join("sw.js")
    |> File.read!()
    |> String.replace("__VERSION__", Colony.Version.version())
    |> String.replace("__FILES__", JSON.encode!(files))
  end

  defp send_file(conn, path) do
    case load(path) do
      nil ->
        conn

      entry ->
        send_entry(conn, path, entry)
    end
  end

  defp send_entry(conn, path, %{etag: etag, plain: plain, gzip: gzip}) do
    conn =
      conn
      |> put_resp_content_type(Map.fetch!(@types, Path.extname(path)), nil)
      |> put_resp_header("etag", etag)
      |> put_resp_header("cache-control", "no-cache")
      |> put_resp_header("vary", "accept-encoding")

    cond do
      etag in get_req_header(conn, "if-none-match") ->
        conn |> send_resp(304, "") |> halt()

      accepts_gzip?(conn) ->
        conn |> put_resp_header("content-encoding", "gzip") |> send_resp(200, gzip) |> halt()

      true ->
        conn |> send_resp(200, plain) |> halt()
    end
  end

  defp accepts_gzip?(conn) do
    conn |> get_req_header("accept-encoding") |> Enum.any?(&String.contains?(&1, "gzip"))
  end

  defp load(path) do
    with {:ok, %File.Stat{mtime: mtime, size: size}} <- File.stat(path) do
      key = {__MODULE__, path}

      case :persistent_term.get(key, nil) do
        %{version: {^mtime, ^size}} = entry ->
          entry

        _ ->
          plain = File.read!(path)
          etag = ~s("#{Base.encode16(:crypto.hash(:md5, plain), case: :lower)}")
          entry = %{version: {mtime, size}, plain: plain, gzip: :zlib.gzip(plain), etag: etag}
          :persistent_term.put(key, entry)
          entry
      end
    else
      _ -> nil
    end
  end
end
