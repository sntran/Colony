defmodule Mix.Tasks.Colony.Join do
  @shortdoc "Joins a world at an address as one player, and counts the ticks"

  @moduledoc """
  Joins the world of a server at an address as one player, stays some seconds, and prints
  what it got. The play session uses it to make sure that a player can join through the
  address of the tunnel (plan 0006, section 4.4).

      mix colony.join URL [SECONDS]

  For example `mix colony.join https://name.trycloudflare.com/ 60`. The address can be
  `http://` or `https://`. The default time is 60 seconds.

  The client is a WebSocket connection that uses the channel as a page does. It does not
  move the body. It prints the name that the server gave, the ticks that it got, and the
  ticks of the world at the start and at the end. With no tick, the task fails.
  """

  use Mix.Task

  @impl true
  def run(args) do
    {url, seconds} =
      case args do
        [url] -> {url, 60}
        [url, seconds] -> {url, String.to_integer(seconds)}
        _ -> Mix.raise("Usage: mix colony.join URL [SECONDS]")
      end

    {:ok, _} = Application.ensure_all_started(:ssl)
    uri = URI.parse(url)
    host = uri.host

    {transport, port} =
      if uri.scheme == "https", do: {:ssl, uri.port || 443}, else: {:gen_tcp, uri.port || 80}

    socket = connect(transport, host, port)
    key = Base.encode64(:crypto.strong_rand_bytes(16))

    :ok =
      transport.send(socket, [
        "GET /socket/websocket?vsn=2.0.0 HTTP/1.1\r\n",
        "Host: #{host}\r\nUpgrade: websocket\r\nConnection: Upgrade\r\n",
        "Sec-WebSocket-Key: #{key}\r\nSec-WebSocket-Version: 13\r\n\r\n"
      ])

    rest = handshake(transport, socket, "")
    secret = Base.encode16(:crypto.strong_rand_bytes(12), case: :lower)

    send_frame(
      transport,
      socket,
      1,
      JSON.encode!([
        "1",
        "1",
        "world",
        "phx_join",
        %{secret: secret, version: Colony.Version.protocol()}
      ])
    )

    # The numbers of the person: the name that the server gave.
    send_frame(transport, socket, 1, JSON.encode!(["1", "2", "world", "me", %{}]))
    set_active(transport, socket)

    state = %{
      transport: transport,
      socket: socket,
      buffer: rest,
      ticks: 0,
      first: nil,
      last: nil,
      joined: nil,
      name: nil
    }

    until = System.monotonic_time(:millisecond) + seconds * 1000
    state = loop(count(state), until)
    close(transport, socket)

    Mix.shell().info(
      "join: #{url}: the join #{inspect(state.joined)}, the name \"#{state.name}\", " <>
        "#{state.ticks} ticks in #{seconds} s, the tick of the world #{inspect(state.first)} " <>
        "to #{inspect(state.last)}"
    )

    if state.joined != "ok" or state.ticks == 0, do: Mix.raise("The player got no tick.")
  end

  defp connect(:ssl, host, port) do
    options = [
      :binary,
      active: false,
      verify: :verify_peer,
      cacerts: :public_key.cacerts_get(),
      server_name_indication: String.to_charlist(host),
      customize_hostname_check: [match_fun: :public_key.pkix_verify_hostname_match_fun(:https)]
    ]

    {:ok, socket} = :ssl.connect(String.to_charlist(host), port, options, 15_000)
    socket
  end

  defp connect(:gen_tcp, host, port) do
    {:ok, socket} =
      :gen_tcp.connect(String.to_charlist(host), port, [:binary, active: false], 15_000)

    socket
  end

  defp set_active(:ssl, socket), do: :ssl.setopts(socket, active: true)
  defp set_active(:gen_tcp, socket), do: :inet.setopts(socket, active: true)

  defp close(:ssl, socket), do: :ssl.close(socket)
  defp close(:gen_tcp, socket), do: :gen_tcp.close(socket)

  defp handshake(transport, socket, data) do
    {:ok, more} = transport.recv(socket, 0, 15_000)
    data = data <> more

    case :binary.split(data, "\r\n\r\n") do
      [head, rest] ->
        if not String.starts_with?(head, "HTTP/1.1 101"),
          do: Mix.raise("No WebSocket: #{head |> String.split("\r\n") |> hd()}")

        rest

      [_] ->
        handshake(transport, socket, data)
    end
  end

  defp loop(state, until) do
    left = until - System.monotonic_time(:millisecond)

    if left <= 0 do
      state
    else
      receive do
        {kind, _socket, data} when kind in [:ssl, :tcp] ->
          loop(count(%{state | buffer: state.buffer <> data}), until)

        {kind, _socket} when kind in [:ssl_closed, :tcp_closed] ->
          state
      after
        left -> state
      end
    end
  end

  # Reads the frames in the buffer: the replies (text) and the ticks (binary).
  defp count(%{buffer: buffer} = state) do
    case frame(buffer) do
      {:ok, payload, rest} -> count(read(%{state | buffer: rest}, payload))
      :more -> state
    end
  end

  # A tick is a broadcast of the channel protocol (kind 2) with the event "t". Its data
  # starts with the tick of the world.
  defp read(state, <<2, 5, 1, "world", "t", tick::32-little, _::binary>>) do
    %{state | ticks: state.ticks + 1, first: state.first || tick, last: tick}
  end

  defp read(state, payload) do
    case JSON.decode(payload) do
      {:ok, [_, "1", "world", "phx_reply", %{"status" => status}]} ->
        %{state | joined: status}

      {:ok, [_, "2", "world", "phx_reply", %{"response" => %{"name" => name}}]} ->
        %{state | name: name}

      _ ->
        state
    end
  end

  defp frame(<<_fin_opcode::8, 0::1, 127::7, size::64, payload::binary-size(size), rest::binary>>),
    do: {:ok, payload, rest}

  defp frame(<<_fin_opcode::8, 0::1, 126::7, size::16, payload::binary-size(size), rest::binary>>),
    do: {:ok, payload, rest}

  defp frame(<<_fin_opcode::8, 0::1, size::7, payload::binary-size(size), rest::binary>>)
       when size < 126,
       do: {:ok, payload, rest}

  defp frame(_), do: :more

  # A frame from a client has a mask. The mask here is 0, thus the data does not change.
  defp send_frame(transport, socket, opcode, payload) do
    size = byte_size(payload)

    header =
      cond do
        size < 126 -> <<1::1, 0::3, opcode::4, 1::1, size::7>>
        size < 65_536 -> <<1::1, 0::3, opcode::4, 1::1, 126::7, size::16>>
        true -> <<1::1, 0::3, opcode::4, 1::1, 127::7, size::64>>
      end

    :ok = transport.send(socket, [header, <<0::32>>, payload])
  end
end
