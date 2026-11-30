defmodule Colony.Server do
  @moduledoc """
  The process that holds the world.

  It moves the world one tick at a time, sends the changes to the clients, and saves the
  world to the file.
  """

  use GenServer

  require Logger

  alias Colony.{Protocol, Store, World}

  @topic "world"
  # The number of tick times that the process keeps for the statistics.
  @keep_times 20_000

  def start_link(opts), do: GenServer.start_link(__MODULE__, opts, name: __MODULE__)

  @doc """
  A client joins. Returns `{:ok, id, snapshot}`. A client that only looks gets no body.
  `secret` is the secret number of the page, or nil.
  """
  def join(pid, look?, secret \\ nil),
    do: GenServer.call(__MODULE__, {:join, pid, look?, secret})

  @doc "A player tells where the body is."
  def move(id, binary), do: GenServer.cast(__MODULE__, {:move, id, binary})

  @doc """
  A player locks the body into a cell.

  Returns `{:ok, body}` or `:error`. `body` is the new body of the player: `%{x, z, worker}`.
  """
  def lock(id, cell, position), do: GenServer.call(__MODULE__, {:lock, id, cell, position})

  @doc """
  The person of a player gets a new random name. Returns `{:ok, name}`, or `:error` if the
  last new name of the person was less than `rename_seconds` before.
  """
  def rename(id), do: GenServer.call(__MODULE__, {:rename, id})

  @doc "The numbers of the person of a player: bodies, food and walks."
  def numbers(id), do: GenServer.call(__MODULE__, {:numbers, id})

  @doc "The data of a locked body: name, time, and the number of bodies that went on it. Or nil."
  def body(cell), do: GenServer.call(__MODULE__, {:body, cell})

  @doc "The records of the bridges, the newest first."
  def records, do: GenServer.call(__MODULE__, :records)

  @doc "The story of the world: see `Colony.World.story/1`."
  def story, do: GenServer.call(__MODULE__, :story)

  @doc "The tick times in microseconds, sorted, and the size of the world. `reset: true` then removes the times."
  def stats(opts \\ []), do: GenServer.call(__MODULE__, {:stats, opts})

  @doc "Saves the world now."
  def save, do: GenServer.call(__MODULE__, :save)

  @doc "The number of the persons in the world: the players that are not helpers."
  def persons, do: GenServer.call(__MODULE__, :persons)

  @doc "The numbers of `GET /health`: the tick, the persons and the time of the last copy."
  def health, do: GenServer.call(__MODULE__, :health, 2000)

  @doc """
  "Forget me": the person of the secret number gets a new random name, and the world
  forgets the secret number. Then the server saves the world at once. Returns `:ok` or
  `:error`.
  """
  def forget(secret), do: GenServer.call(__MODULE__, {:forget, secret})

  # ---------------------------------------------------------------------------

  @impl true
  def init(_opts) do
    Process.flag(:trap_exit, true)
    cfg = Application.fetch_env!(:colony, :game)
    path = Store.path(cfg)

    world =
      case Store.load(path, World.save_version()) do
        {:ok, saved} ->
          world = World.new(cfg, saved)
          Logger.info("World loaded from #{path}: #{map_size(world.locked)} locked bodies.")
          world

        {:old, kept} ->
          Logger.info("The save file is from an older game. It is now #{kept}. New world.")
          World.new(cfg)

        :none ->
          Logger.info("New world. The save file is #{path}.")
          World.new(cfg)
      end

    # The start of the world is the time of its first tick. The world ticks only with a
    # person in it, and the first person gets the hello before that tick: the server thus
    # gives a new world its start now (else the page shows the date 0, 1970).
    world = %{world | start: world.start || System.os_time(:second)}

    rate = world.p.rate

    state = %{
      world: world,
      path: path,
      interval: div(1000, rate),
      save_ticks: Keyword.fetch!(cfg, :save_seconds) * rate,
      next_at: System.monotonic_time(:millisecond),
      # pid => {monitor reference, player id or :look}
      clients: %{},
      # player id => pid
      pids: %{},
      times: [],
      time_count: 0,
      cfg: cfg,
      # The copies of the world: the folder (or nil), the time of the last copy, and the
      # time of the next copy.
      copy_dir: Keyword.get(cfg, :copy_dir),
      last_copy: Colony.Copies.latest(Keyword.get(cfg, :copy_dir)),
      # The stage at the last log of a crossing. A lock between two ticks can cross.
      logged_stage: world.stage
    }

    {:ok, schedule(state)}
  end

  @impl true
  def handle_call({:join, pid, look?, secret}, _from, state) do
    reference = Process.monitor(pid)

    if look? do
      state = put_in(state.clients[pid], {reference, :look})
      {:reply, {:ok, 0xFFFF, Protocol.snapshot(state.world, 0xFFFF)}, state}
    else
      {world, id} = World.join(state.world, secret)

      state = %{
        state
        | world: world,
          clients: Map.put(state.clients, pid, {reference, id}),
          pids: Map.put(state.pids, id, pid)
      }

      {:reply, {:ok, id, Protocol.snapshot(world, id)}, state}
    end
  end

  def handle_call({:lock, id, cell, position}, _from, state) do
    world = apply_move(state.world, id, position)

    case World.lock(world, id, cell) do
      {:ok, world} ->
        player = Map.fetch!(world.players, id)
        {:reply, {:ok, %{x: player.x, z: player.z, worker: player.took}}, %{state | world: world}}

      {_error, world} ->
        {:reply, :error, %{state | world: world}}
    end
  end

  def handle_call({:body, cell}, _from, state) do
    reply =
      case World.body(state.world, cell) do
        nil -> nil
        body -> Map.take(body, [:name, :helper, :time, :crossings])
      end

    {:reply, reply, state}
  end

  def handle_call(:records, _from, state) do
    {:reply, Enum.map(state.world.records, &Protocol.record/1), state}
  end

  def handle_call({:numbers, id}, _from, state) do
    reply =
      case state.world.players do
        %{^id => %{person: person}} when person != nil -> World.person_numbers(state.world, person)
        _ -> nil
      end

    {:reply, reply, state}
  end

  def handle_call(:story, _from, state) do
    {:reply, World.story(state.world), state}
  end

  def handle_call({:stats, opts}, _from, state) do
    stats = %{
      tick_times: Enum.sort(state.times),
      tick: state.world.tick,
      spare: World.spare(state.world),
      carriers: World.carriers(state.world),
      locked: map_size(state.world.locked),
      players: Enum.count(state.world.players, fn {_id, player} -> player.helper == nil end),
      helpers: Enum.count(state.world.players, fn {_id, player} -> player.helper != nil end),
      piles: state.world.piles,
      stage: state.world.stage,
      rivers: World.rivers(state.world),
      records: length(state.world.records),
      food_nest: state.world.food_nest,
      scent_cells: map_size(state.world.scent),
      process_memory: Process.info(self(), :memory) |> elem(1)
    }

    state = if opts[:reset], do: %{state | times: [], time_count: 0}, else: state
    {:reply, stats, state}
  end

  def handle_call({:rename, id}, _from, state) do
    case World.new_name(state.world, id) do
      {:ok, world, name} -> {:reply, {:ok, name}, %{state | world: world}}
      {:error, world} -> {:reply, :error, %{state | world: world}}
    end
  end

  def handle_call(:persons, _from, state), do: {:reply, World.persons(state.world), state}

  def handle_call(:health, _from, state) do
    last = state.last_copy && DateTime.to_iso8601(state.last_copy)
    {:reply, %{tick: state.world.tick, persons: World.persons(state.world), last_copy: last}, state}
  end

  def handle_call({:forget, secret}, _from, state) do
    case World.forget(state.world, secret) do
      {:ok, world} ->
        Store.save(state.path, World.to_save(world))
        {:reply, :ok, %{state | world: world}}

      :error ->
        {:reply, :error, state}
    end
  end

  def handle_call(:save, _from, state) do
    {:reply, Store.save(state.path, World.to_save(state.world)), state}
  end

  @impl true
  def handle_cast({:move, id, binary}, state) do
    {:noreply, %{state | world: apply_move(state.world, id, binary)}}
  end

  @impl true
  def handle_info(:tick, state) do
    state = copy(state)

    # With no person in the world, the world does not change: no tick.
    if World.persons(state.world) == 0 do
      {:noreply, schedule(state)}
    else
      {:noreply, schedule(run_tick(state))}
    end
  end

  def handle_info({:DOWN, _reference, :process, pid, _reason}, state) do
    case Map.pop(state.clients, pid) do
      {nil, _} ->
        {:noreply, state}

      {{_reference, :look}, clients} ->
        {:noreply, %{state | clients: clients}}

      {{_reference, id}, clients} ->
        state = %{
          state
          | clients: clients,
            pids: Map.delete(state.pids, id),
            world: World.leave(state.world, id)
        }

        # The world stops when the last person goes. It is saved now.
        if World.persons(state.world) == 0, do: save_later(state.path, state.world)
        {:noreply, state}
    end
  end

  def handle_info(_message, state), do: {:noreply, state}

  defp run_tick(state) do
    start = System.monotonic_time(:microsecond)
    {world, events} = World.tick(state.world, System.os_time(:second))

    for {id, message} <- Enum.reverse(events.you), pid = state.pids[id] do
      send(pid, {:you, message})
    end

    # One line for each crossing: the play tests compare the ticks of the food takes with it.
    # `crossed_at` is the tick of the lock that crossed.
    state =
      if world.stage != state.logged_stage do
        Logger.info("crossing: tick #{world.crossed_at || world.tick}, river #{world.stage - 1}")
        %{state | logged_stage: world.stage}
      else
        state
      end

    # One line for each food take of a player: the play tests count the reasons.
    for {id, reason, spare} <- Enum.reverse(events.food_takes) do
      Logger.info("food take: tick #{world.tick}, player #{id}, reason #{reason}, spare #{spare}")
    end

    if state.clients != %{} do
      ColonyWeb.Endpoint.broadcast(@topic, "t", {:binary, Protocol.tick(world, events)})

      for record <- Enum.reverse(events.records) do
        ColonyWeb.Endpoint.broadcast(@topic, "record", Protocol.record(record))
      end
    end

    if rem(world.tick, state.save_ticks) == 0, do: save_later(state.path, world)
    world = if rem(world.tick, 10 * world.p.rate) == 0, do: log_flock(world), else: world

    time = System.monotonic_time(:microsecond) - start
    keep_time(%{state | world: world}, time)
  end

  @impl true
  def terminate(_reason, state) do
    Store.save(state.path, World.to_save(state.world))
    Logger.info("World saved to #{state.path}.")
    World.stop(state.world)
  end

  # Each `copy_seconds`, the world file and the records go to the folder of the copies.
  # The server writes the world file first. A copy that fails does not stop the world.
  defp copy(%{copy_dir: nil} = state), do: state

  defp copy(state) do
    now = Colony.Clock.now()
    every = Keyword.fetch!(state.cfg, :copy_seconds)

    if state.last_copy == nil or DateTime.diff(now, state.last_copy) >= every do
      try do
        Store.save(state.path, World.to_save(state.world))
        json = JSON.encode!(Protocol.export(state.world))
        :ok = Colony.Copies.make(state.copy_dir, state.path, json, now, state.cfg)
        Logger.info("World copied to #{state.copy_dir} at #{DateTime.to_iso8601(now)}.")
        %{state | last_copy: now}
      rescue
        error ->
          Logger.error("Cannot copy the world: #{inspect(error)}")
          # The next try is in one minute.
          %{state | last_copy: DateTime.add(now, 60 - every, :second)}
      end
    else
      state
    end
  end

  # Each 10 seconds, a line with the numbers of the flock: the play tests read it.
  defp log_flock(world) do
    case Colony.Flock.take_stats(world) do
      {nil, world} ->
        world

      {stats, world} ->
        Logger.info(
          "flock: tick #{world.tick}, #{stats.steps} steps, #{stats.wet} positions in water, " <>
            "the longest time that a carrier with a goal stood still #{stats.longest_still / world.p.rate} s, " <>
            "moves on a bridge of one body: #{stats.north} north, #{stats.south} south, " <>
            "food at the nest #{world.food_nest}"
        )

        world
    end
  end

  # ---------------------------------------------------------------------------

  defp apply_move(world, id, binary) when is_binary(binary) do
    case Protocol.decode_move(binary) do
      {:ok, x, z, heading} -> World.move(world, id, x, z, heading)
      :error -> world
    end
  end

  defp apply_move(world, _id, _other), do: world

  # The ticks keep to the clock: a slow tick does not make all the later ticks late.
  defp schedule(state) do
    now = System.monotonic_time(:millisecond)
    next_at = state.next_at + state.interval
    # If the server is far behind, do not try to get the lost ticks back.
    next_at = if next_at < now - 5 * state.interval, do: now, else: next_at
    Process.send_after(self(), :tick, max(0, next_at - now))
    %{state | next_at: next_at}
  end

  defp keep_time(state, time) do
    if state.time_count >= @keep_times do
      %{
        state
        | times: [time | Enum.take(state.times, div(@keep_times, 2))],
          time_count: div(@keep_times, 2) + 1
      }
    else
      %{state | times: [time | state.times], time_count: state.time_count + 1}
    end
  end

  # The write is in a different process. Thus a slow disk does not make a tick late.
  defp save_later(path, world) do
    saved = World.to_save(world)

    spawn(fn ->
      try do
        Store.save(path, saved)
      rescue
        error -> Logger.warning("Cannot save the world: #{inspect(error)}")
      end
    end)
  end
end
