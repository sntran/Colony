defmodule Colony.Joins do
  @moduledoc """
  The limit of the joins: at most `joins_per_minute` joins in each 60 seconds from one
  address (plan 0007, 4.5). The process owns a table with the times of the last joins of
  each address. A join that the server refuses for another reason does not count.
  """

  use GenServer

  @table :colony_joins
  @window 60_000

  def start_link(_opts), do: GenServer.start_link(__MODULE__, nil, name: __MODULE__)

  @doc """
  True, and the join counts, if the address made fewer than `limit` joins in the last 60
  seconds. `now` is the time in milliseconds.
  """
  def allow?(address, limit, now \\ System.monotonic_time(:millisecond)) do
    GenServer.call(__MODULE__, {:allow, address, limit, now})
  end

  @impl true
  def init(nil) do
    :ets.new(@table, [:named_table, :set, :protected])
    :timer.send_interval(@window, :clean)
    {:ok, nil}
  end

  @impl true
  def handle_call({:allow, address, limit, now}, _from, state) do
    times =
      case :ets.lookup(@table, address) do
        [{^address, times}] -> Enum.filter(times, &(now - &1 < @window))
        [] -> []
      end

    if length(times) < limit do
      :ets.insert(@table, {address, [now | times]})
      {:reply, true, state}
    else
      :ets.insert(@table, {address, times})
      {:reply, false, state}
    end
  end

  # The addresses with no join in the last 60 seconds go from the table.
  @impl true
  def handle_info(:clean, state) do
    now = System.monotonic_time(:millisecond)

    for {address, times} <- :ets.tab2list(@table),
        Enum.all?(times, &(now - &1 >= @window)),
        do: :ets.delete(@table, address)

    {:noreply, state}
  end
end
