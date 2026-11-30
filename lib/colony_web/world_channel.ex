defmodule ColonyWeb.WorldChannel do
  @moduledoc """
  The channel between one browser and the world.

  Events to the client: "s" (all the state, binary), "t" (the changes of a tick, binary),
  "you" (a message for this player only), "records" (all the records of the bridges) and
  "record" (one record that is new or that changed).
  Events from the client: "m" (move, binary), "lock", "body", "name", "me", "story" and
  "ping".

  The join has the secret number of the page as text: the server knows the person by it.
  The join has no name: the server gives each person a name from its lists. A name in the
  join is not used.

  The join has the version of the protocol. The server refuses a join with the reason
  "update" (another version), "full" (the world has `max_players` persons) or "limit"
  (the address made `joins_per_minute` joins in the last minute).

  A message with wrong data gets the reply "error" or no reply. It does not stop the channel.
  """

  use Phoenix.Channel

  require Logger

  alias Colony.{Joins, Server, Version}

  @impl true
  def join("world", params, socket) when is_map(params) do
    game = Application.fetch_env!(:colony, :game)
    look? = params["look"] == true
    address = socket.assigns[:address] || "unknown"

    cond do
      params["version"] != Version.protocol() ->
        {:error, %{reason: "update"}}

      not look? and Server.persons() >= Keyword.fetch!(game, :max_players) ->
        {:error, %{reason: "full"}}

      not Joins.allow?(address, Keyword.fetch!(game, :joins_per_minute)) ->
        {:error, %{reason: "limit"}}

      true ->
        # The snapshot goes out after the join. At that time the channel gets the ticks,
        # thus the client loses no tick between the snapshot and the first tick.
        Logger.info("join: address #{address}, #{if look?, do: "look", else: "play"}")
        send(self(), {:after_join, params})
        {:ok, assign(socket, :id, nil)}
    end
  end

  def join("world", _params, _socket), do: {:error, %{reason: "update"}}

  @impl true
  def handle_info({:after_join, params}, socket) do
    # A client that only looks gets no body: the demo mode and the story.
    look? = params["look"] == true
    # If the world process stops, this channel stops also. The page then joins again and
    # gets the new world.
    Process.monitor(Server)

    {:ok, id, snapshot} =
      Server.join(self(), look?, clean_secret(params["secret"]))

    push(socket, "s", {:binary, snapshot})
    push(socket, "records", %{records: Server.records()})
    {:noreply, assign(socket, :id, if(look?, do: nil, else: id))}
  end

  def handle_info({:you, message}, socket) do
    push(socket, "you", message)
    {:noreply, socket}
  end

  def handle_info({:DOWN, _reference, :process, _pid, _reason}, socket) do
    {:stop, :shutdown, socket}
  end

  def handle_info(_message, socket), do: {:noreply, socket}

  @impl true
  def handle_in("m", {:binary, binary}, %{assigns: %{id: id}} = socket) when id != nil do
    Server.move(id, binary)
    {:noreply, socket}
  end

  def handle_in("lock", %{"cell" => cell} = params, %{assigns: %{id: id}} = socket)
      when id != nil and is_integer(cell) do
    # `at` is the position of the body, as text. A value that is not correct text is not used.
    position =
      with at when is_binary(at) <- params["at"],
           {:ok, binary} <- Base.decode64(at) do
        binary
      else
        _ -> nil
      end

    case Server.lock(id, cell, position) do
      {:ok, body} -> {:reply, {:ok, body}, socket}
      :error -> {:reply, :error, socket}
    end
  end

  def handle_in("lock", _params, socket), do: {:reply, :error, socket}

  # The name, the time and the count of a locked body, for a player who taps it.
  def handle_in("body", %{"cell" => cell}, socket) when is_integer(cell) do
    case Server.body(cell) do
      nil -> {:reply, :error, socket}
      body -> {:reply, {:ok, body}, socket}
    end
  end

  def handle_in("body", _params, socket), do: {:reply, :error, socket}

  # The person asks for a new random name. The message has no text: the server makes the
  # name. A message with text gets "error", and the name does not change. `wait` is the
  # time in seconds until the person can get a new name again.
  def handle_in("name", params, %{assigns: %{id: id}} = socket)
      when id != nil and params == %{} do
    case Server.rename(id) do
      {:ok, name} ->
        wait = Keyword.fetch!(Application.fetch_env!(:colony, :game), :rename_seconds)
        {:reply, {:ok, %{name: name, wait: wait}}, socket}

      :error ->
        {:reply, :error, socket}
    end
  end

  def handle_in("name", _params, socket), do: {:reply, :error, socket}

  # "Forget me": the person of the secret number gets a new random name, and the server
  # forgets the secret number. A page that only looks can send it too.
  def handle_in("forget", %{"secret" => secret}, socket) do
    case clean_secret(secret) && Server.forget(secret) do
      :ok -> {:reply, {:ok, %{}}, socket}
      _ -> {:reply, :error, socket}
    end
  end

  def handle_in("forget", _params, socket), do: {:reply, :error, socket}

  # The numbers of the person of this player, for the panel of the name.
  def handle_in("me", _params, %{assigns: %{id: id}} = socket) when id != nil do
    case Server.numbers(id) do
      nil -> {:reply, :error, socket}
      numbers -> {:reply, {:ok, numbers}, socket}
    end
  end

  def handle_in("me", _params, socket), do: {:reply, :error, socket}

  # The players with their bodies and their food, for the story.
  def handle_in("story", _params, socket) do
    story = Server.story()
    {:reply, {:ok, Map.take(story, [:start, :time, :crossings, :food, :names])}, socket}
  end

  def handle_in("ping", _params, socket), do: {:reply, :ok, socket}

  def handle_in(_event, _params, socket), do: {:noreply, socket}

  # A secret number is text of 16 to 64 letters and digits. Other values are not used.
  defp clean_secret(secret) when is_binary(secret) do
    if secret =~ ~r/^[A-Za-z0-9]{16,64}$/, do: secret
  end

  defp clean_secret(_), do: nil
end
