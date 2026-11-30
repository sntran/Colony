defmodule ColonyWeb.UserSocket do
  use Phoenix.Socket

  channel("world", ColonyWeb.WorldChannel)

  # The address of the connection, for the limit of the joins and for the log. Behind the
  # tunnel, the connection comes from this machine: then the address is the first address
  # of the header "x-forwarded-for".
  @impl true
  def connect(_params, socket, connect_info) do
    {:ok, assign(socket, :address, address(connect_info))}
  end

  defp address(%{peer_data: %{address: ip}} = info) do
    forwarded =
      for {"x-forwarded-for", value} <- Map.get(info, :x_headers) || [],
          do: value |> String.split(",") |> hd() |> String.trim()

    case {ip, forwarded} do
      {{127, 0, 0, 1}, [first | _]} -> first
      {{0, 0, 0, 0, 0, 0, 0, 1}, [first | _]} -> first
      _ -> ip |> :inet.ntoa() |> to_string()
    end
  end

  defp address(_info), do: "unknown"

  @impl true
  def id(_socket), do: nil
end
