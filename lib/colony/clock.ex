defmodule Colony.Clock do
  @moduledoc """
  The time of the day for the copies of the world. A test moves it forward with
  `forward/1`: then one hour goes by in a moment.
  """

  @key {__MODULE__, :offset}

  @doc "The time now, in UTC, with the offset of the tests."
  def now, do: DateTime.add(DateTime.utc_now(), :persistent_term.get(@key, 0), :second)

  @doc "Moves the clock forward by some seconds. For the tests only."
  def forward(seconds), do: :persistent_term.put(@key, :persistent_term.get(@key, 0) + seconds)

  @doc "Sets the clock back to the real time. For the tests only."
  def reset, do: :persistent_term.put(@key, 0)
end
