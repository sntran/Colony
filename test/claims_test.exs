defmodule Colony.ClaimsTest do
  @moduledoc """
  A fair open cell: plan 0007, section 4.1, and automatic test 1 of section 5.1. In each
  tick, the server gives each open cell to one player at most: the nearest player, by
  steps on foot, whose guide shows the cell. The guide of an other player does not show
  that cell while an open cell with no claim is there.
  """

  use ExUnit.Case, async: true

  alias Colony.{Grid, Guide, Mirror, Protocol, Sim, World}

  defp world(changes \\ []) do
    World.new(Sim.cfg(Keyword.merge([spare: 30, carriers_per_crossing: 0], changes)))
  end

  # Two players at the nest; Ann walks to the cell where she stands to lock into the open
  # cell that her guide shows. Bob stays at the nest: he is farther from that cell.
  defp near_and_far do
    {world, ann} = World.join(world())
    {world, bob} = World.join(world)
    {:open, cell, stand, _path} = Guide.target(world, world.players[ann], ann)
    world = Sim.walk(world, ann, stand)
    {world, _events} = World.tick(world)
    {world, ann, bob, cell}
  end

  defp guide_cell(world, id) do
    case Guide.target(world, world.players[id], id) do
      {:open, cell, _stand, _path} -> cell
      other -> other
    end
  end

  test "two players and one open cell: the guide of the player that is farther shows another cell" do
    {world, ann, bob, cell} = near_and_far()
    # With no claim, the two guides show the same cell: it is the nearest to the two.
    assert Guide.target(world, world.players[bob]) |> elem(1) == cell
    assert world.claims[cell] |> elem(0) == ann
    assert guide_cell(world, ann) == cell
    other = guide_cell(world, bob)
    assert is_integer(other) and other != cell
    assert World.open?(world, other)
    # Bob claims the other cell in the next tick.
    {world, _events} = World.tick(world)
    assert world.claims[other] |> elem(0) == bob
  end

  test "a claim ends when the player locks" do
    {world, ann, bob, cell} = near_and_far()
    {:ok, world} = World.lock(world, ann, cell)
    {world, _events} = World.tick(world)

    refute Enum.any?(world.claims, fn {claimed, {id, _}} ->
             claimed == cell or (id == bob and claimed == cell)
           end)

    # Ann claims a new cell, or none while her body rests; no claim is on the locked cell.
    refute is_map_key(world.claims, cell)
  end

  test "a claim ends when the guide of the player shows something else" do
    {world, ann, _bob, cell} = near_and_far()
    # Ann carries food: her guide shows the nest.
    world = World.put_player(world, ann, %{world.players[ann] | carry: %{pile: 1, units: 10}})
    {world, _events} = World.tick(world)
    refute match?({^ann, _}, world.claims[cell])
  end

  test "a claim ends after 8 seconds, and the player cannot claim that cell again while its guide shows it" do
    {world, ann, bob, cell} = near_and_far()
    assert world.p.claim_ticks == 80
    {since_ann, _} = {elem(world.claims[cell], 1), nil}

    # Ann does not move. 79 ticks after the start of her claim, she still has it.
    world = Sim.run(world, 79 - (world.tick - since_ann))
    assert world.claims[cell] |> elem(0) == ann

    # At 80 ticks the claim ends. Then the guide of Bob shows the cell, and Bob claims it.
    world = Sim.run(world, 1)
    refute match?({^ann, _}, world.claims[cell])
    assert guide_cell(world, ann) == cell
    world = Sim.run(world, 2)
    assert world.claims[cell] |> elem(0) == bob

    # A lock stays open to all: Ann can lock the cell that Bob claims.
    assert {:ok, _world} = World.lock(world, ann, cell)
  end

  test "of two players at the same number of steps, the lower player number gets the cell" do
    {world, ann} = World.join(world())
    {world, bob} = World.join(world)
    # The two bodies are at the nest: the same steps and the same straight distance.
    {world, _events} = World.tick(world)
    cell = guide_cell(world, ann)
    assert world.claims[cell] |> elem(0) == min(ann, bob)
    assert guide_cell(world, max(ann, bob)) != cell
  end

  test "when each open cell has a claim of another player, the guide works as before" do
    {world, ann, bob, _cell} = near_and_far()
    claims = Map.new(world.open, fn {open, _gain} -> {open, {ann, world.tick}} end)
    world = %{world | claims: claims}
    assert guide_cell(world, bob) == guide_cell(%{world | claims: %{}}, bob)
  end

  test "the claims go to the page in the message of the tick" do
    {world, ann, bob, cell} = near_and_far()
    mirror = Mirror.new(world.grid, Protocol.snapshot(world, bob))
    assert mirror.claims[cell] == ann

    {world, events} =
      World.tick(World.put_player(world, ann, %{world.players[ann] | carry: %{pile: 1, units: 10}}))

    assert events.claims
    mirror = Mirror.apply_tick(mirror, Protocol.tick(world, events))
    assert mirror.claims == Map.new(world.claims, fn {c, {id, _}} -> {c, id} end)
    refute mirror.claims[cell] == ann
    _ = Grid
  end
end
