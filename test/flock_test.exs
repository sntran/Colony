defmodule Colony.FlockTest do
  @moduledoc """
  The workers that flock (`worker_move: :boids`): plan 0006, section 4.5, and automatic
  test 4 of section 5.1. In these tests, 5 helpers are the fast players: the server
  moves them with the rules of a player.
  """

  use ExUnit.Case, async: true

  alias Colony.{Flock, Grid, Mirror, Protocol, Sim, Store, World}

  defp boids(changes) do
    Sim.cfg(Keyword.merge([worker_move: :boids, carriers: 12, spare: 10], changes))
  end

  # A world with a flock. The test stops its boids at the end.
  defp start(cfg) do
    world = World.new(cfg)
    on_exit(fn -> World.stop(world) end)
    world
  end

  defp positions(world), do: Map.new(world.workers, fn {id, w} -> {id, {w.x, w.z}} end)

  # Each position of a worker is on a cell where a body can be.
  defp dry?(world) do
    Enum.all?(world.workers, fn {_id, w} ->
      cell = Grid.cell_at(world.grid, w.x, w.z)
      cell == w.cell and World.walkable?(world, cell)
    end)
  end

  test "the cell {C, R - R0} of the grid of the boids has the center of the cell in column C and row R" do
    world = start(boids([]))
    {r0, r1} = world.flock.window
    assert rem(r0, 2) == 0
    grid = world.flock.grid

    for row <- r0..(r1 - 1), col <- 0..(world.grid.width - 1) do
      {x, z} = Grid.center(world.grid, Grid.cell(world.grid, row, col))
      {bx, bz} = :boids_grid.center(grid, {col, row - r0})
      assert_in_delta x, bx, 1.0e-9
      assert_in_delta z, bz, 1.0e-9
      open? = World.walkable?(world, Grid.cell(world.grid, row, col))
      assert :boids_grid.walkable(grid, {x, z}) == open?
    end

    # 8 rows or more below the nest (the world starts at row 0), and 6 rows above the north
    # bank of river 1.
    assert r0 == 0 or Grid.row(world.grid, world.nest) - r0 >= 8
    assert r1 - 1 - (Grid.river_start(world.grid, 1) + Grid.river_max(world.grid, 1)) >= 6
  end

  @tag timeout: 300_000
  test "4a. no worker is in water in 10 minutes of a world with 5 fast players" do
    cfg = boids(seed: 5, helpers: 5, helper_lock_seconds: 8)
    world = start(cfg)

    {world, wet, dry} =
      Enum.reduce(1..6000, {world, 0, true}, fn _, {world, wet, dry} ->
        {world, _events} = World.tick(world)
        {stats, world} = Flock.take_stats(world)
        {world, wet + stats.wet, dry and dry?(world)}
      end)

    IO.puts(
      "\n  10 minutes with 5 helpers: #{world.stage - 1} crossings, #{map_size(world.locked)} locked bodies, " <>
        "#{World.carriers(world)} carriers, #{World.spare(world)} spare bodies, #{world.food_nest} food, " <>
        "#{wet} positions in water"
    )

    assert world.stage >= 3
    assert wet == 0
    assert dry
  end

  test "4b. the same seed gives the same positions after 1 minute" do
    cfg = boids(seed: 9, helpers: 3, helper_lock_seconds: 6)
    one = start(cfg) |> Sim.run(600)
    two = start(cfg) |> Sim.run(600)
    assert map_size(one.locked) > 0
    assert positions(one) == positions(two)
    assert one.food_nest == two.food_nest
    # The workers moved.
    assert positions(one) != positions(start(cfg))
  end

  @tag :tmp_dir
  test "4c. a save and a load keep each worker at its position", %{tmp_dir: dir} do
    cfg = boids(seed: 3, helpers: 3, helper_lock_seconds: 6)
    world = start(cfg) |> Sim.run(400)
    path = Path.join(dir, "world.bin")
    :ok = Store.save(path, World.to_save(world))
    {:ok, saved} = Store.load(path, World.save_version())

    # The store knows each atom of the save: the kinds, the loads and the modes.
    assert MapSet.subset?(atoms(saved, MapSet.new()), MapSet.new(Store.atoms()))
    assert Enum.any?(saved.positions, fn {_id, kind, _carry, _mode, _x, _z} -> kind == :carrier end)

    again = World.new(Keyword.merge(cfg, helpers: 0), saved)
    on_exit(fn -> World.stop(again) end)
    assert positions(again) == positions(world)

    assert Map.new(again.workers, fn {id, w} -> {id, {w.kind, w.carry}} end) ==
             Map.new(world.workers, fn {id, w} -> {id, {w.kind, w.carry}} end)

    # The boids start at the positions of the save.
    for %{id: id, pos: {x, z}} <- :boids.snapshot(again.flock.pid) do
      assert {x, z} == {again.workers[id].x, again.workers[id].z}
    end

    # The world goes on from there.
    again = Sim.run(again, 20)
    assert dry?(again)
  end

  defp atoms(term, found) when is_atom(term), do: MapSet.put(found, term)
  defp atoms(term, found) when is_list(term), do: Enum.reduce(term, found, &atoms/2)
  defp atoms(term, found) when is_tuple(term), do: atoms(Tuple.to_list(term), found)
  defp atoms(term, found) when is_map(term), do: atoms(Map.to_list(term), found)
  defp atoms(_term, found), do: found

  test "a save of workers that move one cell at a time loads into a flock, and back" do
    cells = World.new(Sim.cfg(carriers: 12, spare: 10, seed: 4)) |> Sim.run(50)
    flock = World.new(boids(seed: 4), World.to_save(cells))
    on_exit(fn -> World.stop(flock) end)
    assert World.carriers(flock) == 12 and World.spare(flock) == 10
    assert dry?(flock)

    back = World.new(Sim.cfg(carriers: 12, spare: 10, seed: 4), World.to_save(flock))
    assert World.carriers(back) == 12 and World.spare(back) == 10
    assert back.flock == nil
  end

  test "the carriers carry food to the nest, and a lock uses the spare body nearest to the open cell" do
    cfg = boids(seed: 2, spare: 6, helper_lock_seconds: 6)
    {world, id} = World.join(start(cfg))
    world = Sim.run(world, 300)

    # The spare bodies wait at the crossing place.
    front = world.flock.fields[:front]
    waiting = Enum.count(world.workers, fn {_id, w} -> w.kind == :spare and w.mode == :wait end)
    assert waiting == World.spare(world)

    near =
      Enum.count(Sim.workers(world, :spare), fn {_id, w} ->
        Enum.any?(front, &(Grid.distance(world.grid, &1, w.cell) <= 3))
      end)

    assert near >= 4

    # The lock: the spare body nearest to the open cell by its position, at the moment of
    # the lock.
    cell = Sim.river_cell(world, 1, world.piles[1].col)
    stand = Enum.find(Grid.neighbors(world.grid, cell), &World.walkable?(world, &1))
    world = Sim.walk(world, id, stand)
    {cx, cz} = Grid.center(world.grid, cell)

    {nearest, worker} =
      Sim.workers(world, :spare)
      |> Enum.min_by(fn {wid, w} -> {(w.x - cx) ** 2 + (w.z - cz) ** 2, wid} end)

    spare = World.spare(world)
    {:ok, world} = World.lock(world, id, cell)
    assert World.spare(world) == spare - 1
    assert world.players[id].took == nearest
    refute is_map_key(world.workers, nearest)
    # The player gets the body at the position of the spare body.
    assert_in_delta world.players[id].x, worker.x, 0.002
    assert_in_delta world.players[id].z, worker.z, 0.002

    # After the crossing, the carriers carry the food of pile 1 to the nest.
    world = World.set_helpers(world, 3) |> Sim.run_until(3000, &(&1.stage > 1)) |> elem(0)
    world = Sim.run(world, 300)
    assert world.food_nest > 0
  end

  test "a client that reads each tick has the positions of the workers" do
    cfg = boids(seed: 6, helpers: 0)
    {world, _id} = World.join(start(cfg))
    world = World.set_helpers(world, 3)
    world = Sim.run(world, 20)
    mirror = Mirror.new(world.grid, Protocol.snapshot(world, 0xFFFF))

    {world, mirror} =
      Enum.reduce(1..600, {world, mirror}, fn _, {world, mirror} ->
        {world, events} = World.tick(world)
        mirror = Mirror.apply_tick(mirror, Protocol.tick(world, events))
        assert Map.keys(mirror.workers) == Map.keys(world.workers)

        for {id, w} <- world.workers do
          assert_in_delta mirror.workers[id].x, w.x, 0.0011
          assert_in_delta mirror.workers[id].z, w.z, 0.0011
          assert mirror.workers[id].kind == w.kind
        end

        {world, mirror}
      end)

    assert mirror.window == Flock.first_row(world)
    assert world.food_nest > 0
  end

  test "the carriers go in the two directions, and no carrier with a goal stands still for 3 seconds" do
    cfg = boids(seed: 8, helpers: 3, helper_lock_seconds: 6, carriers: 30)
    world = start(cfg)

    {world, longest, north, south} =
      Enum.reduce(1..3000, {world, 0, 0, 0}, fn n, {world, longest, north, south} ->
        world = Sim.run(world, 1)

        if rem(n, 100) == 0 do
          {stats, world} = Flock.take_stats(world)
          {world, max(longest, stats.longest_still), north + stats.north, south + stats.south}
        else
          {world, longest, north, south}
        end
      end)

    IO.puts(
      "\n  5 minutes, 30 carriers: #{world.stage - 1} crossings, #{world.food_nest} food, the longest " <>
        "time that a carrier with a goal stood still #{longest / world.p.rate} s, moves on a bridge " <>
        "of one body: #{north} north, #{south} south"
    )

    assert longest < 3 * world.p.rate
    assert north > 0 and south > 0
  end
end
