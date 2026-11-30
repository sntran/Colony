defmodule Colony.FoodTest do
  @moduledoc """
  Food only on purpose: plan 0005, section 3.1. Automatic tests 1, 2 and 3 of section 4.1.
  """

  use ExUnit.Case, async: true

  alias Colony.{Grid, Guide, Sim, World}

  # A world where the colony crossed river 1: pile 1 is a pile that a body can walk to.
  defp crossed(changes) do
    cfg = Sim.cfg(Keyword.merge([rivers: [{5, 5}, {9, 9}], carriers: 0], changes))
    {world, id} = World.join(World.new(cfg))
    world = Sim.cross!(world, id, 1)
    {world, id}
  end

  # Puts the body of a player on a point, as if it walked there.
  defp place(world, id, {x, z}) do
    player = world.players[id]
    cell = Grid.cell_at(world.grid, x, z)
    World.put_player(world, id, %{player | x: x, z: z, cell: cell})
  end

  # A cell on the other side of the pile, in a straight line from `from` across the pile.
  defp across(world, from, pile) do
    grid = world.grid
    {fx, fz} = Grid.center(grid, from)
    {px, pz} = Grid.center(grid, pile)
    Grid.cell_at(grid, 2 * px - fx, 2 * pz - fz)
  end

  test "1. a body whose guide shows an open cell walks across a pile: it takes no food" do
    {world, id} = crossed(spare: 30, carriers_per_crossing: 0)
    pile = world.piles[1]
    units = pile.units
    assert {:open, _, _, _} = Guide.target(world, world.players[id])

    # The body walks to a cell beside the pile, then across the pile to the other side.
    [before | _] =
      world.grid
      |> Grid.neighbors(pile.cell)
      |> Enum.filter(&World.walkable?(world, &1))
      |> Enum.filter(&World.walkable?(world, across(world, &1, pile.cell)))

    world = Sim.walk(world, id, before)
    after_pile = across(world, before, pile.cell)

    {world, touched} =
      Enum.reduce([pile.cell, after_pile], {world, 0}, fn cell, {world, touched} ->
        world = Sim.walk(world, id, cell)
        player = world.players[id]
        assert player.carry == nil
        assert {:open, _, _, _} = Guide.target(world, player)
        {world, touched + if(player.stand, do: 1, else: 0)}
      end)

    assert world.players[id].carry == nil
    assert world.piles[1].units == units
    # The body was on the pile, and the pile did not stop it.
    assert touched >= 1
    assert world.players[id].cell == after_pile
  end

  test "2. a body stands on a pile for 1 second: it takes food; for 0.9 seconds: no food" do
    {world, id} = crossed(spare: 30, carriers_per_crossing: 0)
    # After the 3 seconds of the camera at the crossing (plan 0007).
    world = Sim.run(world, world.p.crossing_ticks)
    pile = world.piles[1]
    assert world.p.stand_ticks == 10
    assert {:open, _, _, _} = Guide.target(world, world.players[id])
    center = Grid.center(world.grid, pile.cell)

    # The first tick on the pile starts the time. 10 ticks: 0.9 seconds after the start.
    world = place(world, id, center)
    stood = Sim.run(world, 10)
    assert stood.players[id].carry == nil
    assert stood.piles[1].units == pile.units
    assert {1, _since} = stood.players[id].stand

    # One tick more: 1 second. The body takes food. The server writes the reason: stand.
    spare = World.spare(stood)
    {stood, events} = World.tick(stood)
    assert stood.players[id].carry == %{pile: 1, units: 10}
    assert events.food_takes == [{id, :stand, spare}]
    assert stood.piles[1].units == pile.units - 10

    # 0.9 seconds, a step away from the pile, and back: the time starts again.
    world = Sim.run(world, 10)
    {x, z} = center
    world = place(world, id, {x + 1.0, z})
    world = Sim.run(world, 1)
    assert world.players[id].stand == nil
    world = world |> place(id, center) |> Sim.run(5)
    assert world.players[id].carry == nil
  end

  test "plan 0007: no stand take in the 3 seconds after a crossing; the count starts after them" do
    {world, id} = crossed(spare: 30, carriers_per_crossing: 0)
    assert world.p.crossing_ticks == 30
    start = world.crossed_at
    assert is_integer(start) and world.tick - start < 10
    center = Grid.center(world.grid, world.piles[1].cell)
    assert {:open, _, _, _} = Guide.target(world, world.players[id], id)

    # The body stands on the pile from now. No take until 3 seconds after the crossing and
    # 1 second more.
    world = place(world, id, center)

    {world, takes} =
      Enum.reduce(1..(start + 39 - world.tick)//1, {world, []}, fn _, {world, takes} ->
        world = place(world, id, center)
        {world, events} = World.tick(world)
        {world, takes ++ events.food_takes}
      end)

    assert world.tick == start + 39
    assert takes == []
    assert world.players[id].carry == nil

    {world, events} = World.tick(place(world, id, center))
    assert [{^id, :stand, _spare}] = events.food_takes
    assert world.players[id].carry != nil
  end

  test "3. a body whose guide shows the pile touches the pile: it takes food" do
    # 5 spare bodies make the bridge of river 1: then the colony has none, and the guide
    # shows pile 1.
    {world, id} = crossed(spare: 5, carriers_per_crossing: 0, spare_low: 0)
    assert World.spare(world) == 0
    assert {:pile, 1, cell} = Guide.target(world, world.players[id])

    # The body walks to a cell beside the pile, then to the pile, one small step each tick.
    # It takes food in the tick when it touches the pile. The server writes the reason: guide.
    path = Sim.path(world, world.players[id].cell, cell)
    world = Sim.walk(world, id, Enum.at(path, -2))
    {px, pz} = Grid.center(world.grid, cell)

    {world, takes} =
      Enum.reduce_while(1..20, {world, []}, fn _, {world, takes} ->
        player = world.players[id]
        dx = px - player.x
        dz = pz - player.z
        part = min(1.0, world.p.step / max(:math.sqrt(dx * dx + dz * dz), 0.001))
        world = World.move(world, id, player.x + dx * part, player.z + dz * part, 0.0)
        {world, events} = World.tick(world)
        takes = takes ++ events.food_takes
        if world.players[id].carry, do: {:halt, {world, takes}}, else: {:cont, {world, takes}}
      end)

    assert world.players[id].carry == %{pile: 1, units: 10}
    assert world.players[id].stand == nil
    assert [{^id, :guide, 0}] = takes
    # The body touched the pile: it is not at the center yet.
    {x, z} = {world.players[id].x, world.players[id].z}
    assert (x - px) ** 2 + (z - pz) ** 2 > 0.01
  end

  test "a helper whose guide shows an open cell takes no food, also when it stands on a pile" do
    {world, _id} = crossed(spare: 30, carriers_per_crossing: 0)
    world = World.set_helpers(world, 1)
    [{helper, _}] = Enum.filter(world.players, fn {_id, p} -> p.helper != nil end)
    pile = world.piles[1]
    center = Grid.center(world.grid, pile.cell)

    world =
      Enum.reduce(1..25, world, fn _, world ->
        world = place(world, helper, center)
        assert {:open, _, _, _} = Guide.target(world, world.players[helper])
        Sim.run(world, 1)
      end)

    assert world.players[helper].carry == nil
    assert world.piles[1].units == pile.units
  end
end
