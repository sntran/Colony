defmodule Colony.HeldTest do
  @moduledoc """
  A body that pushes at the mark of the guide always gets to it: plan 0006, section 4.1,
  automatic tests 1 to 3. The rules are in the page (`priv/static/js/player.js` and
  `guide.js`): `test/js/held.mjs` runs them in Node.js on small worlds.
  """

  use ExUnit.Case, async: true

  setup_all do
    node = System.find_executable("node")
    if node == nil, do: %{results: nil}, else: run(node)
  end

  defp run(node) do
    {out, 0} = System.cmd(node, ["test/js/held.mjs"])
    %{results: JSON.decode!(out)}
  end

  defp check(nil, _), do: IO.puts("\n  no Node.js: the test of a held body does not run")

  defp check(results, key) do
    cases = results[key]
    assert length(cases) >= 20
    for result <- cases, do: refute(Map.has_key?(result, "error"), inspect(result))
    late = for %{"seconds" => seconds} = result <- cases, seconds == nil or seconds > 10, do: result
    assert late == []
    # In some places a slide moved the body to and fro: then the rule of a held body moved it.
    assert Enum.any?(cases, &(&1["helds"] > 0))
    seconds = Enum.map(cases, & &1["seconds"])

    IO.puts(
      "\n  #{key}: #{length(cases)} places, all at the open cell in #{Enum.max(seconds)} s or less, " <>
        "#{Enum.count(cases, &(&1["helds"] > 0))} with a held body"
    )
  end

  test "1. a body on a locked cell with water on three sides gets to the open cell across the water",
       %{results: results} do
    check(results, "side")
  end

  test "2. a body in a pocket of the bank gets to the open cell", %{results: results} do
    check(results, "pocket")
  end

  test "3. the aim of the route is not in a straight line from the body: around() goes to the center of the next cell or of its own cell",
       %{results: results} do
    if results do
      aim = results["aim"]
      # The line from the body to the aim goes across water.
      assert aim["wet"] >= 3
      assert aim["moved"]
      assert aim["next"] or aim["own"]
      assert aim["cell"]
    end
  end
end
