defmodule Colony.Names do
  @moduledoc """
  The names of the persons. The server makes all of them: a word of the first list, a word
  of the second list, and a number from 10 to 99, for example "Brisk Fern 12". No person
  can put words of their own into the world.

  The helpers have names of their own: "Helper 1", "Helper 2" and so on.
  """

  @first ~w(Amber Brisk Calm Clever Dusty Eager Fleet Gentle Happy Jolly Keen Little Lucky
            Merry Nimble Quick Quiet Red Sandy Steady Sunny Swift Tiny Wise)

  @second ~w(Acorn Bark Berry Clover Dew Fern Leaf Moss Nettle Oak Pebble Petal Pine Reed
             Root Seed Sprout Stem Thorn Twig)

  @numbers 10..99

  @doc "The words of the first list."
  def first, do: @first

  @doc "The words of the second list."
  def second, do: @second

  @doc "The number of different names."
  def count, do: length(@first) * length(@second) * Enum.count(@numbers)

  @doc "True if the lists can make the name."
  def valid?(name) when is_binary(name) do
    case String.split(name, " ") do
      [a, b, n] ->
        a in @first and b in @second and
          match?({number, ""} when number in @numbers, Integer.parse(n)) and
          String.length(n) == 2

      _ ->
        false
    end
  end

  def valid?(_name), do: false

  @doc """
  A random name that is not in `taken` (a MapSet of names). `rng` is a state of `:rand`.
  Returns `{name, rng}`.
  """
  def random(taken, rng) do
    try_random(taken, rng, 200)
  end

  defp try_random(taken, rng, 0), do: {first_free(taken), rng}

  defp try_random(taken, rng, tries) do
    {a, rng} = :rand.uniform_s(length(@first), rng)
    {b, rng} = :rand.uniform_s(length(@second), rng)
    {n, rng} = :rand.uniform_s(Enum.count(@numbers), rng)
    name = "#{Enum.at(@first, a - 1)} #{Enum.at(@second, b - 1)} #{Enum.at(@numbers, n - 1)}"

    if MapSet.member?(taken, name), do: try_random(taken, rng, tries - 1), else: {name, rng}
  end

  # When the random names are taken, the first free name in the order of the lists. If all
  # the names are taken, a name that two persons have.
  defp first_free(taken) do
    names = for a <- @first, b <- @second, n <- @numbers, do: "#{a} #{b} #{n}"
    Enum.find(names, &(not MapSet.member?(taken, &1))) || hd(names)
  end
end
